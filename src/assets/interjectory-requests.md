# Handling Interjectory Requests

An interjectory request is outside the scope of the current feature or story.

1. **Identify scope.** Ask: "Is this part of the current feature, or an 'oh this would be nice' addition?"
2. **Isolate changes.** Do not put out-of-scope work on the current feature branch. Do not switch branches in the current checkout.
3. **Open a worktree** off the default branch, per `~/.agents/assets/worktrees.md`. Do the work and commit there. The feature checkout stays as it was.
4. **Clean up** when the work is finished, per the same file.
