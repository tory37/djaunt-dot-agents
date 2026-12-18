---
name: djaunt-work
repo: tory37/djaunt-work
platforms: darwin linux windows
kind: clone
---

# djaunt-work

Tory's private job-search repo. It holds the resume source, the resume build, and the tailored-resume drafter. This clone is for working in. [`djaunt-work-main.md`](djaunt-work-main.md) is a detached worktree of this repo that holds only the career ledger commits.

## What sync does

1. Clones `tory37/djaunt-work` to `$DJAUNT_SRC_DIR/djaunt-work`. Fast-forwards it if it exists. The repo is private, so it needs `gh auth login`.
2. Nothing else. No install step.

## What the agent reads

- `people/tory/resume/dist/` — the current built resume, `.docx` and `.pdf`.
- `people/tory/resume/drafter/PIPELINE.md` — the tailored-resume drafter. Its `ledger.md` files are run progress logs, not the career ledger.
