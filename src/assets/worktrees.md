# Worktrees

Every feature worktree lives in `.worktrees/` inside the repo's main checkout. Never create one beside the repo. Two exceptions: a tool's own hidden folder (`.claude/worktrees/`), and a temp folder for a throwaway baseline.

## Create

Run in Git Bash, from anywhere in the repo:

```bash
main="$(git worktree list --porcelain | sed -n '1s/^worktree //p')"
mkdir -p "$main/.worktrees" && printf '*\n' > "$main/.worktrees/.gitignore"
git fetch origin
git worktree add --no-track "$main/.worktrees/<name>" -b <branch> <default-branch>
```

- `git symbolic-ref --short refs/remotes/origin/HEAD` prints the default branch, such as `origin/main`.
- The `.gitignore` keeps the folder out of `git status`. Never commit `.worktrees/`.
- If `$main/.git` does not exist (a submodule or a bare repo), stop. In a submodule, set `main` to the submodule's own main checkout. In a bare repo, ask the user where it goes.
- If a project tool scans hidden folders (a test runner, a linter), exclude `.worktrees/` in its config.
- Install dependencies in the worktree. Without them, Node finds the main checkout's `node_modules`.
- Never run `git clean -ffdx` in the main checkout while a worktree exists. It deletes them.

## Clean up

The session that creates a worktree deletes it. A feature is finished when its branch is merged or the user drops it. Clean up in the same turn.

1. Stop any process you started in the worktree.
2. Check what git does not hold: `git -C <worktree> status --short --ignored`.
3. Commit the work to keep. Copy reports, screenshots, and art to keep into the main checkout. Removal deletes ignored files with no warning.
4. From the main checkout: `git worktree remove .worktrees/<name>`. Add `--force` only after step 3, when nothing left is worth keeping.
5. Delete the branch: `git branch -d <branch>`, run in the checkout that holds the branch it merged into. Use `-D` only after a confirmed squash merge, for a branch the user dropped, or for a handoff draft you rejected.
6. Run `git worktree list`. Report any other finished worktree. Never delete one that another session may be using.

A worktree whose PR is still open stays until the merge. Name it in the final report.
