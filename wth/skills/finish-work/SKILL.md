---
name: finish-work
description: Release the current worktree after its work is done, merged or abandoned. Use for "/finish-work [--force]". Detaches the worktree at the remote default branch, deletes the local branch and archives the scratch folder, so the worktree can be closed or reused.
---

# Finish work (release the worktree)

The worktree itself stays, so the session running in it is not cut off.

1. Run `wth release [--force] [--discard-scratch]`.
2. On a refusal (exit 2), give the reason in one line and ask once: force it (experiments
   that end in the bin) or cancel. Re-run with `--force` only after a yes. Never add
   `--force` or `--discard-scratch` on your own. If the branch switch fails
   because it would overwrite an ignored file, report the path and stop.
3. Report: the commit it is now on, the deleted branch and its old tip (recover with
   `git branch <name> <sha>`), where the scratch folder went, and any untracked files left.
4. Tell the user the worktree is free: close it, or run `/start-work` for the next task.

Never touches the remote branch or the stash.
