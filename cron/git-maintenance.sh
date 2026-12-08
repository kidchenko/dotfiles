#!/usr/bin/env bash
#
# git-maintenance.sh - Weekly git repository maintenance
#
# Runs git gc and maintenance on important repositories to keep them fast.
# Logs output to ~/.local/state/dotfiles/git-maintenance.log

set -e

# Paths
LOG_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"
LOG_FILE="$LOG_DIR/git-maintenance.log"
CHEZMOI_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/chezmoi"

CONFIG_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/config.yaml"

# Project directories to maintain: the ones backed up (backup.folders in
# config.yaml), so a folder added there gets maintained too. These are only
# the fallback when the config or yq is missing.
PROJECT_DIRS=(
    "$HOME/kidchenko"
    "$HOME/lambda3"
    "$HOME/jetabroad"
)
if command -v yq &>/dev/null && [[ -f "$CONFIG_FILE" ]]; then
    folders=$(yq -r '.backup.folders[]' "$CONFIG_FILE" 2>/dev/null || true)
    if [[ -n "$folders" && "$folders" != "null" ]]; then
        PROJECT_DIRS=()
        while IFS= read -r folder; do
            [[ -z "$folder" ]] && continue
            if [[ "$folder" == /* ]]; then
                PROJECT_DIRS+=("$folder")
            else
                PROJECT_DIRS+=("$HOME/$folder")
            fi
        done <<< "$folders"
    fi
fi

# Ensure log directory exists
mkdir -p "$LOG_DIR"

# Log with timestamp
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> "$LOG_FILE"
}

# Run git maintenance on a single repo
maintain_repo() {
    local repo="$1"
    local name
    name=$(basename "$repo")

    if [[ ! -d "$repo/.git" ]]; then
        return
    fi

    log "Maintaining: $name"

    # Run git gc (garbage collection)
    if git -C "$repo" gc --quiet 2>/dev/null; then
        log "  gc: done"
    else
        log "  gc: failed"
    fi

    # Prune old reflog entries (older than 30 days)
    if git -C "$repo" reflog expire --expire=30.days --all 2>/dev/null; then
        log "  reflog prune: done"
    fi
}

# Find and maintain all git repos in a directory (1 level deep)
maintain_repos_in_dir() {
    local dir="$1"

    if [[ ! -d "$dir" ]]; then
        log "Directory not found: $dir"
        return
    fi

    log "Scanning: $dir"

    # Find git repos (only 1 level deep to avoid nested repos)
    for repo in "$dir"/*/; do
        if [[ -d "${repo}.git" ]]; then
            maintain_repo "${repo%/}"
        fi
    done
}

log "=== Starting weekly git maintenance ==="

# Maintain chezmoi repo first
if [[ -d "$CHEZMOI_DIR/.git" ]]; then
    maintain_repo "$CHEZMOI_DIR"
fi

# Maintain project directories
for dir in "${PROJECT_DIRS[@]}"; do
    maintain_repos_in_dir "$dir"
done

log "=== Git maintenance finished ==="
