# Handling Interjectory Requests

An interjectory request is outside the scope of the current feature or story.

1. **Identify scope.** Ask: "Is this part of the current feature, or an 'oh this would be nice' addition?"
2. **Isolate changes.** Do not put out-of-scope work on the current feature branch. Do not switch branches in the current checkout.
3. **Open a worktree.** Create a new git worktree off the default branch. `git symbolic-ref --short refs/remotes/origin/HEAD` prints it, such as `origin/main`.
   ```bash
   git fetch origin
   git worktree add ../<repo>-<name> -b <branch> <default-branch>
   ```
   Do the work and commit there. The feature checkout stays as it was.
4. **Clean up.** When the work is done, remove the worktree: `git worktree remove ../<repo>-<name>`. Check `git worktree list` for strays.
