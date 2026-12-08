# Auto-Update System

This document explains how the dotfiles repository keeps itself and your system packages automatically updated.

## Overview

The dotfiles use a **hybrid auto-update approach** with three mechanisms:

1. **Interactive Updates** - Prompted on shell login
2. **Scheduled Updates** - Cron jobs for background maintenance
3. **Manual Updates** - On-demand via CLI commands

## Architecture Diagram

```mermaid
flowchart TB
    subgraph "Update Triggers"
        LOGIN[Shell Login]
        CRON[Cron Scheduler]
        MANUAL[Manual Command]
    end

    subgraph "Update Mechanisms"
        ZLOGIN[.zlogin]
        UPDATE_SCRIPT[tools/update.sh]
        CRON_UPDATE[cron/update.sh]
        CRON_BACKUP[cron/backup.sh]
        CLI[dotfiles CLI]
    end

    subgraph "Actions"
        CHEZMOI[chezmoi update]
        BREW[brew bundle install]
        BACKUP[backup-projects.sh]
    end

    subgraph "Targets"
        DOTFILES[(Dotfiles)]
        PACKAGES[(Homebrew Packages)]
        PROJECTS[(Project Backups)]
    end

    LOGIN --> ZLOGIN
    ZLOGIN --> UPDATE_SCRIPT
    UPDATE_SCRIPT -->|User confirms| CHEZMOI
    CHEZMOI --> DOTFILES

    CRON -->|Monday 9am| CRON_UPDATE
    CRON_UPDATE --> BREW
    BREW --> PACKAGES

    CRON -->|Sunday 2am| CRON_BACKUP
    CRON_BACKUP --> BACKUP
    BACKUP --> PROJECTS

    MANUAL --> CLI
    CLI -->|dotfiles update| CHEZMOI
```

## Interactive Updates (Shell Login)

When you open a new terminal login shell, the system automatically checks for dotfiles updates.

### Flow Diagram

```mermaid
sequenceDiagram
    participant User
    participant Zsh as .zlogin
    participant Script as tools/update.sh
    participant Git as Git Repository
    participant Chezmoi

    User->>Zsh: Opens terminal (login shell)
    Zsh->>Script: Execute update check
    Script->>Git: git fetch
    Script->>Git: Compare LOCAL vs REMOTE

    alt No updates available
        Script-->>User: "Already up to date."
    else Updates available
        Script-->>User: "New version available."
        Script->>User: "Would you like to update? [y/n]"

        alt User accepts (y)
            User->>Script: y
            Script->>Chezmoi: chezmoi update
            Chezmoi->>Git: git pull
            Chezmoi->>Chezmoi: Apply templates
            Chezmoi-->>Script: Success
            Script-->>User: "Updated successfully!"
        else User declines (n)
            User->>Script: n
            Script-->>User: "Update skipped."
        end
    end
```

### How It Works

1. **Trigger**: `.zlogin` runs on every login shell
2. **Location**: `tools/update.sh`
3. **Process**:
   - Fetches remote changes (`git fetch`)
   - Compares local HEAD with remote HEAD
   - Prompts user if updates exist
   - Runs `chezmoi update` if user confirms

### Files Involved

| File | Purpose |
|------|---------|
| `home/dot_zlogin.tmpl` | Calls update script on login |
| `tools/update.sh` | Checks for updates and prompts user |

## Scheduled Updates (Cron Jobs)

Background jobs keep packages updated, backups current and repos tidy. They
are defined once in `~/.config/dotfiles/config.yaml` (`cron.jobs`) and
installed with `dotfiles cron setup`: as crontab entries on macOS, as Task
Scheduler tasks on Windows.

| When | Job | macOS (`cron/*.sh`) | Windows (`cron/*.ps1`) |
|------|-----|---------------------|------------------------|
| Monday 9am | `update` | `brew bundle install` | `choco upgrade all` (elevated) |
| Daily 8am | `outdated` | `brew outdated` | `choco outdated`, `npm outdated -g` |
| Sunday 10am | `cleanup` | Homebrew cleanup | Chocolatey cache, temp files, old logs |
| Sunday 2am | `backup` | `tools/backup-projects.sh` | `tools/backup-projects.ps1` |
| Saturday 4am | `git-maintenance` | `git gc` on chezmoi + `backup.folders` repos | same |
| Daily 7am | `health` | `tools/doctor.sh` | `tools/doctor.ps1 -Quick` |

### Cron Update Flow (Homebrew)

```mermaid
flowchart TD
    START[Cron triggers Monday 9am] --> DETECT{Detect Homebrew}

    DETECT -->|Apple Silicon| ARM[/opt/homebrew/bin/brew]
    DETECT -->|Intel Mac| INTEL[/usr/local/bin/brew]
    DETECT -->|Not found| ERROR[Exit with error]

    ARM --> UPDATE[brew update]
    INTEL --> UPDATE

    UPDATE --> BUNDLE[brew bundle install]
    BUNDLE --> LOG[Write to ~/.local/state/dotfiles/brew-bundle.log]
    LOG --> DONE[Complete]
```

### Windows Job Flow

```mermaid
flowchart TD
    TS[Task Scheduler trigger<br/>or missed run catching up] --> CONHOST[conhost.exe --headless<br/>no console window]
    CONHOST --> RUNNER[cron/run-job.ps1 -Job name]
    RUNNER --> JOB[cron/name.ps1<br/>in a child pwsh]
    JOB -->|Log| CRONLOG[(~/.local/state/dotfiles/cron.log)]
    RUNNER -->|output, errors,<br/>exited N / FAILED| CRONLOG
    CRONLOG --> DOCTOR[dotfiles doctor<br/>reports last outcome per job]
```

See [dotfiles cron](commands/cron.md) for adding jobs, the schedule format
and the Windows specifics.

## Complete System Flow

```mermaid
flowchart TB
    subgraph "Bootstrap (One-time)"
        BOOTSTRAP[tools/bootstrap.sh]
        INSTALL_BREW[Install Homebrew]
        INSTALL_CHEZMOI[Install Chezmoi]
        APPLY_DOTFILES[Apply Dotfiles]
        SETUP_CRON[Setup Cron Jobs]

        BOOTSTRAP --> INSTALL_BREW
        INSTALL_BREW --> INSTALL_CHEZMOI
        INSTALL_CHEZMOI --> APPLY_DOTFILES
        APPLY_DOTFILES --> SETUP_CRON
    end

    subgraph "Daily Operation"
        TERMINAL[Open Terminal]
        CHECK[Check for updates]
        PROMPT{Updates available?}
        USER_CHOICE{User accepts?}
        APPLY[chezmoi update]
        SKIP[Skip update]

        TERMINAL --> CHECK
        CHECK --> PROMPT
        PROMPT -->|Yes| USER_CHOICE
        PROMPT -->|No| DONE1[Continue to shell]
        USER_CHOICE -->|Yes| APPLY
        USER_CHOICE -->|No| SKIP
        APPLY --> DONE1
        SKIP --> DONE1
    end

    subgraph "Weekly Automation"
        CRON_MONDAY[Monday 9am]
        CRON_SUNDAY[Sunday 2am]
        BREW_UPDATE[Update Homebrew packages]
        BACKUP_RUN[Run backup]

        CRON_MONDAY --> BREW_UPDATE
        CRON_SUNDAY --> BACKUP_RUN
    end
```

## Log Files

Logs live in `~/.local/state/dotfiles/`. On Windows every job writes to one
tagged `cron.log`; on macOS each job has its own file. See
[dotfiles logs](commands/logs.md).

```
[2026-12-08 14:46:10] [cleanup] === Starting weekly cleanup ===
[2026-12-08 14:46:10] [cleanup] exited 0 (1s)
```

## Manual Commands

| Command | Description |
|---------|-------------|
| `dotfiles update` | Pull and apply latest dotfiles |
| `dotfiles cron` | List scheduled tasks |
| `dotfiles cron setup` | Install/reinstall scheduled jobs |
| `dotfiles logs` | Show recent job logs |
| `dotfiles logs <job>` | View one job's log, e.g. `dotfiles logs backup` |
| `dotfiles doctor` | Includes each job's last outcome |

## Data Flow Diagram

```mermaid
flowchart LR
    subgraph "Remote"
        GH[(GitHub Repository)]
        BREW_REPO[(Homebrew)]
    end

    subgraph "Local Storage"
        CHEZMOI_DIR[~/.local/share/chezmoi]
        HOME_DIR[~/ dotfiles]
        LOG_DIR[~/.local/state/dotfiles]
        BACKUP_DIR[~/Backups]
    end

    subgraph "Configuration"
        BREWFILE[Brewfile]
        TEMPLATES[home/*.tmpl]
    end

    GH -->|git pull| CHEZMOI_DIR
    CHEZMOI_DIR -->|chezmoi apply| HOME_DIR

    BREWFILE --> BREW_REPO
    BREW_REPO -->|brew bundle| HOME_DIR

    TEMPLATES -->|render| HOME_DIR

    HOME_DIR -.->|logs| LOG_DIR
    HOME_DIR -.->|backup| BACKUP_DIR
```

## State Diagram

```mermaid
stateDiagram-v2
    [*] --> Checking: Shell login

    Checking --> UpToDate: No remote changes
    Checking --> UpdateAvailable: Remote ahead

    UpToDate --> [*]: Continue to shell

    UpdateAvailable --> Prompting: Show prompt
    Prompting --> Updating: User accepts
    Prompting --> Skipped: User declines

    Updating --> Updated: Success
    Updating --> Failed: Error

    Updated --> [*]: Continue to shell
    Skipped --> [*]: Continue to shell
    Failed --> [*]: Show error, continue
```

## Adding New Scheduled Tasks

See [dotfiles cron → Adding a Job](commands/cron.md#adding-a-job).

## Troubleshooting

### Updates not running on login

Check that `.zlogin` is being executed:

```bash
# Verify the file exists
ls -la ~/.zlogin

# Check the update script is executable
ls -la ~/.local/share/chezmoi/tools/update.sh
```

### Scheduled jobs not running or failing

```bash
dotfiles doctor        # last outcome of every job, and jobs that missed their schedule
dotfiles logs <job>    # that job's log
dotfiles cron setup    # re-install (as administrator on Windows)
```

More in [dotfiles logs → Troubleshooting](commands/logs.md#troubleshooting).

## Platform Support

| Feature | macOS | Linux | Windows |
|---------|-------|-------|---------|
| Interactive updates | Yes | Yes | No |
| Scheduled jobs | Yes (cron) | No* | Yes (Task Scheduler) |
| Package updates | Homebrew | Homebrew** | Chocolatey |

\* Linux uses systemd timers (not implemented)
\** Linux Homebrew (Linuxbrew) supported

## Related Documentation

- [dotfiles update](commands/update.md) - Manual update command
- [dotfiles cron](commands/cron.md) - Cron management
- [dotfiles logs](commands/logs.md) - Log viewing
- [Bootstrap Guide](installation.md) - Initial setup
