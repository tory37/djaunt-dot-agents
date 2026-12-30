---
name: djt-handoff
description: "Hand a routed job (UI, visual design, layout from a reference image, 3D or WebGL) to the outside model that does it best, through Codex or Antigravity, in its own git worktree, then review what comes back. Falls back to doing the job yourself when the model is not available. Use whenever ~/.agents/assets/model-routing.md routes the job. Also use when asked to 'setup gpt', 'setup antigravity', or set up Codex or agy on a machine: follow setup.md beside this file. /djt-handoff <job> | setup"
---

# /djt-handoff

The routing table is `~/.agents/assets/model-routing.md`. Read it first. Hand off only a job it routes.

## Steps

1. **Write the brief** to a file in the scratch folder. The outside model has no session context, so the brief carries everything:
   - The goal, for a cold reader, and what done looks like.
   - The files to change, and the files to read for patterns.
   - The repo's rules that apply: no new dependencies, its lint and test commands, naming, the project's own instruction file.
   - For design work: the design plan from `/djt-frontend-design`, and every reference image.
   - Tell it to leave the changes uncommitted, and to render or screenshot visual work and check it before it finishes.
2. **Commit first.** The worktree branches from the repo's last commit, so uncommitted work is not in it.
3. **Run it** from Git Bash, in the background. It can take many minutes. Set `HANDOFF_MODEL` to the matched row's model:
   `HANDOFF_MODEL=<model> bash ~/.agents/skills/djt-handoff/handoff.sh <repo> <short-name> <brief-file> [image ...]`
   The name is letters, digits, `.`, `_` and `-`, new for each try.
   From PowerShell, find Git Bash from `git`, because the install drive varies. Never guess `C:\Program Files\Git`. Never use `System32\bash.exe`: that is WSL.
   `$d = Split-Path (Get-Command git).Source; while ($d -and -not (Test-Path "$d\usr\bin\bash.exe")) { $d = Split-Path $d }; & "$d\usr\bin\bash.exe" -lc "..."`
   Check the task's first lines once: a missing `bash.exe` still exits 0.
   The model picks the CLI: `gemini-*` runs Antigravity (`agy`), any other model runs Codex. `HANDOFF_CLI=codex|agy` overrides that.
   Run it as a background task (`run_in_background`), so Overseer shows it. Each step the model takes prints a `handoff HH:MM:SS` line on stderr: `run:`, `edit:`, `says:`, `turn done` (only the event type when `jq` is missing). The same lines go to the `handoff-progress.log` the script names first. Read the task output to check on it. Never poll it in a loop.
4. **Read the exit code.**
   - `0`: the script prints the worktree (`.worktrees/handoff-<name>` in the main checkout), the branch, and the model's summary file.
   - `3` (the CLI is missing or not set up) or `4` (the model failed, timed out, or changed nothing): say so in one line, then do the job yourself in the normal flow. Never stop to ask. On `4`, read the summary file, then remove the worktree and its branch with `git worktree remove --force` and `git branch -D`.
   - `2`: a bad call. Fix the arguments and run it again. In a worktree of a bare repo no arguments work: do the job yourself.
5. **Review the draft** in the worktree: its uncommitted changes and any commits the model made. Read the whole diff. Run the lint and the tests. For visual work, render it and look at it. Fix what is wrong yourself. The outside model is not told your findings.
6. **Land it.** Commit in the worktree with the repo's conventions, merge the branch into the feature branch. Then clean up in the same turn, also when you reject the draft: follow "Clean up" in `~/.agents/assets/worktrees.md`.

## Rules

- The model runs with the user's permissions and no approval prompts, like a Claude session. For Codex, `~/.codex/config.toml` sets that up (setup.md step 3). agy runs with `--mode auto`. The worktree keeps its edits off the user's checkout. Never put secrets in a brief.
- agy has no image flag. The script copies the brief and the images into `.handoff/` in the worktree, points agy at it, and deletes it after the run. agy says SUCCESS even when it failed, so only a real change counts.
- One handoff per job. A second try goes only to fix a draft that missed the brief, with the new brief naming what missed.
- `HANDOFF_MODEL`, `HANDOFF_CLI`, `HANDOFF_EFFORT` and `HANDOFF_TIMEOUT_SECONDS` override the defaults for one run. `HANDOFF_EFFORT` is Codex only. An agy model name carries its effort (`gemini-4-hydrogen-low`).
- Tell the user which model built a change, in the final report.
