---
name: start-work
description: Set up a worktree for new work. Use for "/start-work [branch]", or when a session begins in a worktree that was just created or freed. Runs wth adopt for a worktree already on a branch, or wth start to branch a free (detached) one.
---

# Start work in a worktree

Check the state: `wth status`.

- **`busy <branch>`:** the worktree is already on a branch (made by Herdr's New worktree
  dialog, say). Run `wth adopt`. It copies the files `.worktreeinclude` lists and makes the
  scratch folder, and is safe to repeat. Say if there was nothing to copy.
- **`free`:** the worktree is detached. A branch name is needed: use the one given, or
  follow the naming convention in the project instructions or given by the user.
  Ask once if there is no convention. Run `wth start <branch>`. It branches from the freshly
  fetched remote default branch.

Report the branch, the worktree path and the scratch folder. Install dependencies only
when the user is about to run code.
