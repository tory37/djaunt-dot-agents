---
name: djt-close-out
description: "Update Tory's career ledger from a finished session: new skills, level changes, and sanitized evidence, or no change. Runs only when typed. /djt-close-out [session-id | path.jsonl | list | next N]"
trigger: /djt-close-out
disable-model-invocation: true
---

# /djt-close-out

Read what a session did and decide whether the career ledger should change. Most runs end in "no change". That is the expected outcome, not a failure.

## Usage

```
/djt-close-out                 # this session
/djt-close-out <session-id>    # a past Claude Code session (backfill)
/djt-close-out <path.jsonl>    # a past session by path
/djt-close-out list            # past sessions not yet ingested
/djt-close-out next [N]        # the N oldest sessions not yet ingested (default 5)
```

## Paths

- Ledger: `$DJAUNT_SRC_DIR/djaunt-work-main/people/tory/resume/career-ledger.md`. The repo is private. Write it as if it were public anyway.
- Scripts in this skill's `scripts/` folder: `list-sessions.sh`, `session-digest.sh`, `lint-ledger.sh`.
- Rules: `reference.md`. Read it before step 4, every run.

## Flow

1. **Preflight.** `djaunt-work-main` is a worktree with a detached HEAD. Confirm the ledger exists. If not, tell Tory to run sync and stop. If `git -C <djaunt-work-main> status --porcelain` shows the ledger modified, stop and ask. Then `git -C <djaunt-work-main> fetch origin` and `git -C <djaunt-work-main> rebase origin/main`. Rebase keeps another session's unpushed ledger commits. Never `reset --hard`. On a rebase conflict, `git rebase --abort` and stop to ask.
2. **List mode.** For `list`, run `list-sessions.sh` and show the 10 oldest rows: date, project, size, id, title. Stop.
   **Batch mode.** For `next N`, take the N oldest rows, skipping the session you are running in. Run step 3 for each, at most 2 digest subagents at a time. Then run steps 4 and 5 in date order, judging each session against the ledger as the earlier ones already changed it. Step 6 shows one line per session (date, project, outcome) and the diff table for the sessions that change anything. One yes covers the batch. Steps 7 to 9 run once: write, log every session, lint, and commit `Update career ledger from <first date> to <last date> sessions`.
3. **Get the work summary.**
   - Past session: if its id is already under `## Ingested sessions`, say so and stop. Otherwise run `session-digest.sh <id> > <scratch>/digest.md`. Never read the raw `.jsonl` in the main session. Spawn one subagent on a small, fast model (Haiku-class) to read the digest and return, in under 400 words: what was built, fixed, decided, or designed; the tech touched; what Tory directed or verified; scale; and whether the work finished. Facts only, no ledger judgment. Before step 4, check any claim that would change the ledger against the digest with `grep`.
   - This session: summarize from context. If context was compacted, digest the newest `.jsonl` in this project's `~/.claude/projects/<cwd-slug>/` folder the same way. Its file name is the session id.
4. **Judge.** Read the ledger and `reference.md`. Candidates come from what the summary says was built, fixed, decided, or designed, and the tech it touched. For each candidate, run the six gates and the caps. Drop anything that fails. Prefer `last_used` bumps over new lines.
5. **Sanitize** every proposed line against the table in `reference.md`.
6. **Show** one of:
   - `No change. Covered by: <entry>, <entry>.` Plus any `last_used` bumps.
   - `No change. Not career work: <what it was>.` For job-search admin, errands, or ledger upkeep.
   - A table: entry, change (new entry / new line / level X→Y / last_used), one-line reason. Then the exact lines to add.
   Ask for a yes. Tory may edit lines or levels first.
7. **Write** on yes. Apply the edits and append to `## Ingested sessions`: `- <today> | <session-id> | <project> | changed` or `| no change`. `<project>` is the last folder of the session's working directory, as `list` shows it. A no-change run is logged too, so `list` skips it.
8. **Lint.** Run `lint-ledger.sh`. On failure, fix and re-show the diff.
9. **Commit** in `djaunt-work-main`: `Update career ledger from <session date> <project> session` (or `Log <date> session as no change`). Then push without asking: Tory has approved every ledger push. Check `git log origin/main..HEAD` first; if it holds anything but ledger commits, stop and ask. Push every unpushed ledger commit, whichever session made it: `git push origin HEAD:main`. If the push is rejected, fetch, rebase onto `origin/main`, and retry once. On a rebase conflict, `git rebase --abort` and stop to ask. Never force-push.
10. **Report** in 2 lines: commit hash and whether it pushed, and what changed or "no change".

## Rules

- Never edit the resume, the drafter, or any file but the ledger.
- Never mention the ledger or this skill in other files, memories, or instructions. Sessions must not know about it.
- Backfill reads Claude Code transcripts only. Other tools support the no-arg mode only.
- The caps in `reference.md` apply per session, in batch mode too.
