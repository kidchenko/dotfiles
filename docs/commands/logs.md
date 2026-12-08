# dotfiles logs

View scheduled job logs.

## Usage

```bash
dotfiles logs [NAME]
```

## Log Location

Logs live in `~/.local/state/dotfiles/` (`$XDG_STATE_HOME/dotfiles`).

### Windows: one log for every job

All scheduled jobs write to a single `cron.log`, each line tagged with the job:

```
[2026-12-08 14:46:10] [cleanup] === Starting weekly cleanup ===
[2026-12-08 14:46:10] [cleanup] Cleared Chocolatey cache (40.3 MB)
[2026-12-08 14:46:10] [cleanup] exited 0 (1s)
[2026-12-08 14:46:45] [outdated] exited 0 (36s)
```

The last line of each run is written by `cron/run-job.ps1`: `exited N`, or
`FAILED: exited N` when the job failed. Errors a job did not log itself are
captured as well. The weekly `cleanup` job drops lines older than 30 days.

| Command | Shows |
|---------|-------|
| `dotfiles logs` | The last 30 lines of `cron.log`, plus any other logs |
| `dotfiles logs <job>` | One job's lines, e.g. `dotfiles logs backup` |
| `dotfiles logs packages` | Same as `dotfiles logs update` |

### macOS / Linux: one log per job

| Log File | Source |
|----------|--------|
| `brew-bundle.log` | Weekly package update |
| `outdated.log` | Daily outdated check |
| `cleanup.log` | Weekly cleanup |
| `backup-cron.log` / `backup.log` | Weekly backup |
| `git-maintenance.log` | Weekly git maintenance |
| `health.log` | Daily health check |

`dotfiles logs` lists them; `dotfiles logs backup` and
`dotfiles logs packages` open those logs in `less +G`.

## Troubleshooting

1. **Did the job run and succeed?** `dotfiles doctor` reports each job's last
   outcome, and warns when a job has not run on schedule.
2. **Is it scheduled?** `dotfiles cron` (`crontab -l` on macOS).
3. **Nothing in the log at all (Windows)?** The job died before PowerShell
   started. Check the Task Scheduler history:
   ```powershell
   Get-WinEvent -LogName Microsoft-Windows-TaskScheduler/Operational -MaxEvents 200 |
       Where-Object Message -like '*\dotfiles\*'
   ```
4. **Run a job by hand:**
   ```bash
   bash ~/.local/share/chezmoi/cron/backup.sh                          # macOS
   pwsh -File ~/.local/share/chezmoi/cron/run-job.ps1 -Job backup      # Windows
   ```

## Related Commands

- [dotfiles cron](cron.md) - Manage scheduled tasks
- [dotfiles doctor](doctor.md) - Check job status
