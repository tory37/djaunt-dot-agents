# Background Watchers — Keep Them Visible

Overseer shows a background-task indicator only for real tasks: `Bash` with `run_in_background`, and `Monitor`. A `CronCreate` job is an in-memory scheduled prompt with no process, so Overseer never sees it.

- Any watch or poll Tory asks for ("watch for X", "tell me when Y", "set a watcher") runs as a visible task:
  - One notification ("tell me when the deploy lands"): `Bash` with `run_in_background` and an `until` loop that exits when the condition is true.
  - One notification per event ("tell me every new comment"): `Monitor`. Re-arm it when it expires.
- Use `CronCreate` only for a check a shell cannot do, such as reading Slack or Jira through MCP tools.
  - Pair it with a visible task for every part a shell can do (`gh`, `aws`, `git`).
  - If nothing in the watch fits a shell, tell Tory in one line that Overseer won't show it.
- Each poll loop handles failures (`|| true`), uses an interval of 30s or more for remote APIs, and exits on every end state (success, failure, closed), not only success.
- When the watch ends, stop all its parts: kill the loop, and `CronDelete` the cron job.

**Why:** 2026-12-14, a `CronCreate` watcher did not show in Overseer, while background-task watchers did. Tory asked for it to always show.
