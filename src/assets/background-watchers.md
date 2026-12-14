# Background Watchers — Keep Them Visible

Overseer shows a background-task indicator only for real tasks: `Bash` with `run_in_background`, and `Monitor`. A `CronCreate` job is an in-memory scheduled prompt with no process, so Overseer never sees it.

Every watch or poll Tory asks for ("watch for X", "tell me when Y", "set a watcher", "monitor it") shows as a task. No exceptions.

- **Shell can check it** (`gh`, `aws`, `git`, `curl`):
  - One notification ("tell me when the deploy lands"): `Bash` with `run_in_background` and an `until` loop that exits when the condition is true.
  - One notification per event ("tell me every new comment"): `Monitor`. Re-arm it when it expires.
- **Only MCP tools can check it** (Slack, Jira through MCP): `CronCreate` does the checking, plus a placeholder task so Overseer shows the watch.
  - Start the placeholder in the same turn as the cron job. It waits on a marker file in the scratchpad:
    ```bash
    M=<scratchpad>/<watch-name>.done; until [ -f "$M" ]; do sleep 60; done; echo "watch ended: $(cat "$M")"
    ```
  - When the cron check sees an end state, write the outcome to the marker (`echo approved > "$M"`). The loop exits and the indicator clears.
  - Mixed watch: shell-able parts go in a real loop; the MCP parts get the cron job. The real loop then replaces the placeholder.
- Each poll loop handles failures (`|| true`), uses an interval of 30s or more for remote APIs, and exits on every end state (success, failure, closed), not only success.
- When the watch ends, stop all its parts: write the marker or kill the loop, and `CronDelete` the cron job. Put both steps in the cron prompt so a later firing still knows them.

**Why:** 2026-12-14, `CronCreate` watchers did not show in Overseer, while background-task watchers did. Tory asked for every watch to show, MCP-only ones included.
