---
name: djaunt-work-main
repo: tory37/djaunt-work
platforms: darwin linux windows
kind: worktree
worktree-of: djaunt-work
clone-name: djaunt-work-main
---

# djaunt-work-main

A git worktree of `$DJAUNT_SRC_DIR/djaunt-work` with a detached HEAD at `origin/main`. Only `/djt-close-out` uses it, to commit the career ledger. Never do other work in it.

Why a detached worktree:

- One repo. It shares `djaunt-work`'s objects and fetches, so there is no second clone to fall behind.
- It never holds the `main` branch. The working clone can stay on `main` with local changes, and the ledger still commits cleanly.
- Each close-out starts from the latest `origin/main` and pushes with `git push origin HEAD:main`.

## What sync does

1. Clones `djaunt-work` first if it is missing, then fetches it. The repo is private, so it needs `gh auth login`.
2. Adds the worktree if it is missing. Moves it to `origin/main` when it is clean and has nothing unpushed. Leaves it and warns when it holds unpushed or uncommitted ledger work.
3. Replaces an old separate `djaunt-work-main` clone with the worktree, but only when that clone has nothing unpushed or uncommitted.

## What the agent reads

- `people/tory/resume/career-ledger.md` — the career ledger. Only `/djt-close-out` touches it.
