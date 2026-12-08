# dotfiles cron

Manage scheduled tasks: crontab on macOS, Task Scheduler on Windows.

## Usage

```bash
dotfiles cron [COMMAND]
```

## Commands

| Command | Description |
|---------|-------------|
| (none) | List scheduled tasks (same as `list`) |
| `list` | List scheduled tasks |
| `setup` | Install/update all jobs from `config.yaml` |
| `remove` | Remove all dotfiles tasks (Windows) |

## Scheduled Tasks

Jobs are defined once, in `~/.config/dotfiles/config.yaml` (`cron.jobs`),
and shared by both platforms:

| Schedule | Job | Description |
|----------|-----|-------------|
| Monday 9am | `update` | Upgrade packages (Homebrew / Chocolatey) |
| Daily 8am | `outdated` | Report outdated packages |
| Sunday 10am | `cleanup` | Trim package caches, temp files and old logs |
| Sunday 2am | `backup` | Back up project folders (see [backup](backup.md)) |
| Saturday 4am | `git-maintenance` | `git gc` the chezmoi source and every repo in `backup.folders` |
| Daily 7am | `health` | Run `dotfiles doctor` and log what it finds |

Each job lives in `cron/` as `<job>.sh` (macOS/Linux) and `<job>.ps1`
(Windows). `config.yaml` names the `.sh`; Windows runs the `.ps1` sibling and
skips a job that has none.

## Adding a Job

1. Create `cron/my-task.sh` and/or `cron/my-task.ps1`. On Windows, dot-source
   `lib.ps1` and log with `Log`:
   ```powershell
   . (Join-Path $PSScriptRoot 'lib.ps1')
   Log "Running my task..."
   ```
2. Add it to `cron.jobs` in `home/dot_config/dotfiles/config.yaml.tmpl`:
   ```yaml
   - script: my-task.sh
     schedule: "0 12 * * *"
     description: Daily task (noon)
   ```
3. `dotfiles update`, then `dotfiles cron setup`.

### Schedule format

Standard cron expressions:

```
┌───────────── minute (0-59)
│ ┌───────────── hour (0-23)
│ │ ┌───────────── day of month (1-31)
│ │ │ ┌───────────── month (1-12)
│ │ │ │ ┌───────────── day of week (0-6, 0=Sunday)
│ │ │ │ │
* * * * *
```

Windows translates them to Task Scheduler triggers and supports only
`m h * * *` (daily) and `m h * * D` (weekly). Anything else is reported and
skipped rather than scheduled at the wrong time.

## Windows Details

- Tasks live in the `\dotfiles\` Task Scheduler folder.
- Every task runs `cron/run-job.ps1 -Job <name>` under
  `conhost.exe --headless`, so no console window ever opens. The runner logs
  each job's start, output and exit code to `cron.log` (see
  [logs](logs.md)).
- Because of `--headless`, Task Scheduler always shows a result of `0x0`.
  The real outcome is in `cron.log`, and `dotfiles doctor` reports it.
- Missed runs (machine off or asleep) start as soon as it is available again.
- A job script with `#Requires -RunAsAdministrator` (e.g. `update.ps1`, since
  Chocolatey needs admin) is registered with "Run with highest privileges".
  Only an elevated shell can register that, so run `dotfiles cron setup` as
  administrator. Otherwise the job is skipped with a warning.
- To try uncommitted job changes, point the tasks at a working clone:
  ```powershell
  tools\setup-cron.ps1 -CronDir C:\path\to\clone\cron
  ```
  Run `dotfiles cron setup` afterwards to point them back. `dotfiles doctor`
  warns while they point elsewhere.

## Related Commands

- [dotfiles logs](logs.md) - View job logs
- [dotfiles backup](backup.md) - Manual backup
- [dotfiles doctor](doctor.md) - Check that jobs ran and succeeded
