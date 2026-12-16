---
name: djaunt-work-main
repo: tory37/djaunt-work
platforms: darwin linux windows
kind: clone
clone-name: djaunt-work-main
---

# djaunt-work-main

A second clone of `tory37/djaunt-work` that always stays on `main`. Sync uses a clone with local changes as is, so the working clone in `$DJAUNT_SRC_DIR/djaunt-work` can fall behind while a job-search run is in progress. This one can't. Never do other work in it.

## What sync does

1. Clones `tory37/djaunt-work` to `$DJAUNT_SRC_DIR/djaunt-work-main`. Fast-forwards it if it exists. The repo is private, so it needs `gh auth login`.
2. Nothing else. No install step.

## What the agent reads

- `people/tory/resume/career-ledger.md` — the career ledger. Only `/djt-close-out` touches it. Its commits land on this clone's `main`.
