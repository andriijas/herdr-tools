# wth

Keep git worktrees reusable. You (or Herdr's New worktree dialog) create the worktree and its branch. `wth` sets it up, gives a free worktree a new branch later, and frees it again, so the worktree can be closed or reused without a removal step.

| Command | What it does |
| --- | --- |
| `wth adopt [--scratch-key <key>] [path]` | Copies the files `.worktreeinclude` lists (gitignore syntax, only files git ignores, never overwriting) and makes the scratch folder of the current branch. Safe to repeat. |
| `wth start <branch> [--scratch-key <key>] [path]` | Fetches the remote default branch, creates a branch in a free (detached) worktree, then adopts it. If fetching fails, uses the existing remote-tracking ref when available. Refuses to overwrite ignored files. |
| `wth release [path] [--force] [--discard-scratch]` | Detaches at the remote default branch, deletes the local branch and archives the scratch folder. Refuses a dirty tree, or commits found on no other branch or remote, unless the `merged-check` hook says the branch is merged. Normal release refuses to overwrite ignored files. `--force` discards changes and bypasses these checks. |
| `wth status [path]` | `free` or `busy <branch>`, then `clean` or `dirty`. |
| `wth scratch [path]` | Prints the scratch folder of the worktree's current branch, for hand-over notes and permission grants. |
| `wth scratch --shared [path]` | Prints `<scratch_dir>/<repo>/_shared`, a hand-over folder for every branch of the repo. Works in any checkout, including the main one and free worktrees. Made if missing. The consuming session picks its own file names. |
| `wth scratch --global` | Prints `<scratch_dir>/_shared`, the same across repos. Made if missing. |
| `wth scratch prune [--older-than <N>d] [--yes]` | Lists archive entries and shared files not modified for N days (default 42) with sizes. Without `--yes` nothing is deleted. Live branch scratch is never pruned. |

It never touches a remote branch or the stash. `release` never touches the shared folders. A branch called `_shared` gets the folder `branch-_shared`.

## Scratch for a task

Pass a key such as `TICKET-42` to `wth start --scratch-key` or
`wth adopt --scratch-key`. Worktrees on branches with the same key use
`<scratch_dir>/<repo>/<key>`, including directories already created there.
`wth scratch` prints the directory from an associated branch. The association
is stored in the repository's local Git config. Choose keys distinct from
ordinary branch scratch names and use the exact same key for each branch of
the task. Keys start with an alphanumeric character and may contain ASCII
letters, digits, dots, underscores and hyphens. The suffix `-finalized` is
reserved.

```sh
wth start feat/network-metrics --scratch-key TICKET-42
wth scratch
wth release
wth scratch path TICKET-42
wth scratch archive TICKET-42 --check
wth scratch archive TICKET-42
```

Release leaves task scratch in place, even when branch scratch is configured
for deletion. Archive the key explicitly when your issue tracker or workflow
says the task is done. Both `path` and `archive` work from a detached checkout
or the main checkout, accept an optional checkout path, and accept
`--root <dir>` to override the repository's scratch directory. `path` only
prints the path. Archive uses an atomic, no-overwrite rename to
`<key>-finalized` in the same directory. It can be repeated after success
and requires Python 3 on macOS or Linux. Use a new key or move the archive
before reusing a finalized key.

## Install

Copy the files into the directories you choose. Run the same command after `git pull` to update. Files removed from the repo are not removed from the target.

```sh
./install.sh --bin ~/.local/bin
```

`wth` is a command line tool, not a Herdr mod, so the installer copies no mods. The mods in this repo are installed by hand, as their own READMEs describe.

To install `start-work` and `finish-work`, pass the skills directory you want to use. The installer copies skills only when you pass `--skills`. Both skills call `wth`.

```sh
./install.sh --skills /path/to/skills
```

## Config

`${XDG_CONFIG_HOME:-~/.config}/wth/config`, one `key=value` per line:

| Key | Default | Meaning |
| --- | --- | --- |
| `scratch_dir` | `${XDG_DATA_HOME:-~/.local/share}/wth/scratch` | Live scratch folders, `<scratch_dir>/<repo>/<branch>` (slashes in the branch become dashes), so a reused worktree never inherits an earlier task's files. Grant an agent write access to `<scratch_dir>/<repo>` to cover them all. Two repos with the same folder name would share a directory. |
| `archive_dir` | `<scratch_dir>/_archive` | Where released scratch goes, as `<repo>/<branch>-<date>/` with a `.wth-release` note. |
| `on_release` | `archive` | `archive`, `keep` or `delete`. An empty scratch folder is always just removed. |

Environment overrides: `WTH_CONFIG_DIR`, `WTH_SCRATCH_DIR`, `WTH_ARCHIVE_DIR`, `WTH_ON_RELEASE`.

## Hooks

Executables in `<config dir>/hooks/<name>` or `<config dir>/hooks/<name>.d/*`. Each also gets `WTH_REPO`, `WTH_PATH`, `WTH_BRANCH`, `WTH_TIP` and `WTH_ARCHIVE`.

| Hook | Arguments | Use |
| --- | --- | --- |
| `merged-check` | branch, tip | Exit 0 merged, 1 not merged, 2 unknown. Without it a release only succeeds when the branch's commits exist elsewhere, or with `--force`. |
| `post-start` | path, branch | Install dependencies, set a label. |
| `post-release` | path, old branch, old tip, archive path | Tell a tracker. |

## Herdr

Inside Herdr (`$HC_TERMINAL_ID` set, with `herdr-app` and `jq` on the path), `start` renames the space to the branch without its first segment and `release` resets the name. Otherwise this is skipped. A `post-start` hook can set a different name.

## Tests

`test/run.sh` runs the smoke tests against throwaway repos. The suite requires Git, Bash and Python 3.
