---
name: djaunt-work
repo: tory37/djaunt-work
platforms: darwin linux windows
kind: clone
---

# djaunt-work

Tory's private job-search repo. It holds the resume source, the resume build, the tailored-resume drafter, and the career ledger that `/djt-close-out` reads and updates.

## What sync does

1. Clones `tory37/djaunt-work` to `~/src/djaunt-work`. Fast-forwards it if it exists. The repo is private, so it needs `gh auth login`.
2. Nothing else. No install step.

## What the agent reads

- `resume/career-ledger.md` — the career ledger. Only `/djt-close-out` touches it.
- `resume/dist/` — the current built resume, `.docx` and `.pdf`.
- `resume/drafter/PIPELINE.md` — the tailored-resume drafter. Its `ledger.md` files are run progress logs, not the career ledger.
