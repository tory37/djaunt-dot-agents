---
name: djt-handoff
description: "Hand a routed job (UI, visual design, layout from a reference image, 3D or WebGL) to the outside model that does it best, in its own git worktree, then review what comes back. Falls back to doing the job yourself when the model is not available. Use whenever ~/.agents/assets/model-routing.md routes the job. Also use when asked to 'setup gpt' or set up Codex on a machine: follow setup.md beside this file. /djt-handoff <job> | setup"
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
2. **Run it** from Git Bash, in the background. It can take many minutes:
   `bash ~/.agents/skills/djt-handoff/handoff.sh <repo> <short-name> <brief-file> [image ...]`
3. **Read the exit code.**
   - `0`: the script prints the worktree, the branch, and the model's summary file.
   - `3` (the CLI is missing) or `4` (the model failed): say so in one line, then do the job yourself in the normal flow. Never stop to ask. On `4`, remove the worktree and its branch first.
   - `2`: a bad call. Fix the arguments and run it again.
4. **Review the draft** in the worktree. Read the whole diff. Run the lint and the tests. For visual work, render it and look at it. Fix what is wrong yourself. The outside model is not told your findings.
5. **Land it.** Commit in the worktree with the repo's conventions, merge the branch into the feature branch, then remove the worktree and the branch.

## Rules

- The model runs with the user's permissions and no approval prompts, like a Claude session. The worktree keeps its edits off the user's checkout. Never put secrets in a brief.
- One handoff per job. A second try goes only to fix a draft that missed the brief, with the new brief naming what missed.
- `HANDOFF_MODEL` and `HANDOFF_EFFORT` override the defaults for one run.
- Tell the user which model built a change, in the final report.
