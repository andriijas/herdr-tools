#!/usr/bin/env bash
# Smoke tests for wth against throwaway git repos. Needs only git and bash.
#   test/run.sh
set -uo pipefail
wth="$(cd "$(dirname "$0")/.." && pwd)/bin/wth"
root=$(mktemp -d "${TMPDIR:-/tmp}/wth-test.XXXXXX"); trap 'rm -rf "$root"' EXIT
export WTH_CONFIG_DIR="$root/cfg" WTH_SCRATCH_DIR="$root/scratch" WTH_ARCHIVE_DIR="$root/archive"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t GIT_CONFIG_GLOBAL=/dev/null
unset HC_TERMINAL_ID
pass=0 fail=0
ok() { if [ "$1" = 0 ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL: $2"; fi; }
t() { local name="$1"; shift; "$@" >/dev/null 2>&1; ok $? "$name"; }
no() { local name="$1"; shift; "$@" >/dev/null 2>&1; [ $? -ne 0 ]; ok $? "$name"; }

git init -q --bare "$root/origin.git" -b main
git clone -q "$root/origin.git" "$root/app" 2>/dev/null
cd "$root/app" && echo base > a.txt && printf '.env\n' > .gitignore && printf '.env\n' > .worktreeinclude \
  && echo SECRET > .env && git add . && git commit -qm base && git push -q origin main && git remote set-head origin main
git worktree add -q -b feat/one "$root/wt" main
wt="$root/wt"

t "status busy" test "$("$wth" status "$wt")" = "busy feat/one clean"
t "adopt copies .env" "$wth" adopt "$wt"; t "env copied" test "$(cat "$wt/.env")" = SECRET
t "scratch made" test -d "$root/scratch/app/feat-one"
t "scratch cmd" test "$("$wth" scratch "$wt")" = "$root/scratch/app/feat-one"
echo notes > "$root/scratch/app/feat-one/n.txt"

# release refuses: unpushed commit
echo x > "$wt/x.txt" && git -C "$wt" add x.txt && git -C "$wt" commit -qm x
no "release refuses unmerged commits" "$wth" release "$wt"
t "branch kept after refusal" git -C "$wt" symbolic-ref -q HEAD
# merged-check hook says yes
mkdir -p "$root/cfg/hooks"; printf '#!/bin/sh\nexit 0\n' > "$root/cfg/hooks/merged-check"; chmod +x "$root/cfg/hooks/merged-check"
t "release ok when merged-check says merged" "$wth" release "$wt"
t "now detached" test "$("$wth" status "$wt")" = "free clean"
no "branch deleted" git -C "$wt" show-ref -q refs/heads/feat/one
t "scratch archived" test -f "$(ls -d "$root"/archive/app/feat-one-*)/n.txt"
t "release note" grep -q merged=yes "$root"/archive/app/feat-one-*/.wth-release
no "live scratch moved away" test -e "$root/scratch/app/feat-one"
no "scratch cmd refuses free worktree" "$wth" scratch "$wt"

# start reuses the slot
t "start" "$wth" start feat/two "$wt"; t "on branch" test "$(git -C "$wt" branch --show-current)" = feat/two
t "new branch has own scratch" test -d "$root/scratch/app/feat-two"
no "start refuses busy" "$wth" start feat/three "$wt"
post=$root/post.txt; printf '#!/bin/sh\necho "$WTH_BRANCH $1" > %s\n' "$post" > "$root/cfg/hooks/post-start"; chmod +x "$root/cfg/hooks/post-start"
"$wth" release "$wt" >/dev/null 2>&1; "$wth" start feat/four "$wt" >/dev/null 2>&1
t "post-start hook ran" grep -q "feat/four" "$post"

# dirty + force
echo y >> "$wt/a.txt"
rm "$root/cfg/hooks/merged-check"
no "release refuses dirty" "$wth" release "$wt"
t "force releases dirty" "$wth" release "$wt" --force
t "dirty change discarded" test "$(git -C "$wt" status --porcelain --untracked-files=no | wc -l | tr -d ' ')" = 0
t "release when free is a no-op" "$wth" release "$wt"
no "refuses main checkout" "$wth" status "$root/app"

# adopt --quiet
"$wth" release "$wt" >/dev/null 2>&1; "$wth" start feat/q "$wt" >/dev/null 2>&1
t "quiet adopt is silent when nothing to do" test -z "$("$wth" adopt --quiet "$wt")"
/bin/rm -f "$wt/.env"; t "quiet adopt reports a copy" grep -q "1 file" <<<"$("$wth" adopt --quiet "$wt")"
t "quiet adopt: non-repo dir" test -z "$(cd "$root" && "$wth" adopt --quiet; echo -n)"
t "quiet adopt: exit 0 in main checkout" "$wth" adopt --quiet "$root/app"
t "quiet adopt: silent in main checkout" test -z "$("$wth" adopt --quiet "$root/app")"
"$wth" release "$wt" --force >/dev/null 2>&1
t "quiet adopt: silent on free worktree" test -z "$("$wth" adopt --quiet "$wt")"

# shared and global scratch
sh=$("$wth" scratch --shared "$root/app"); t "shared path" test "$sh" = "$root/scratch/app/_shared"; t "shared made" test -d "$sh"
t "shared works from a free worktree" test "$("$wth" scratch --shared "$wt")" = "$sh"
t "global path" test "$("$wth" scratch --global)" = "$root/scratch/_shared"
no "branch named _shared gets another folder" test "$(git -C "$wt" switch -q -c _shared 2>&1; "$wth" scratch "$wt")" = "$sh"; git -C "$wt" switch -q --detach main
# prune
echo old > "$sh/old.txt"; echo new > "$sh/new.txt"; touch -t 202001010000 "$sh/old.txt"
old_arch=$(ls -d "$root"/archive/app/*); touch -t 202001010000 "$old_arch"
out=$("$wth" scratch prune); t "prune dry run lists archive" grep -q "$old_arch" <<<"$out"; t "prune dry run lists old shared file" grep -q old.txt <<<"$out"
no "prune ignores new shared file" grep -q new.txt <<<"$out"; t "dry run deletes nothing" test -e "$sh/old.txt"
"$wth" scratch prune --yes >/dev/null; no "old shared file deleted" test -e "$sh/old.txt"; t "new shared file kept" test -e "$sh/new.txt"
no "old archive deleted" test -e "$old_arch"
t "prune with nothing left" grep -q nothing <<<"$("$wth" scratch prune)"

# The fetched base tracks a path that was ignored in the detached worktree.
previous_head=$(git -C "$wt" rev-parse HEAD)
(
  set -e
  printf 'local configuration\n' > "$wt/.env"
  printf 'upstream configuration\n' > .env
  git add -f .env
  git commit -qm 'Track .env upstream'
  git push -q origin main
) || exit 1
no "start refuses to overwrite an ignored file" "$wth" start feat/ignored-collision "$wt"
t "ignored file preserved" test "$(cat "$wt/.env")" = 'local configuration'
t "checkout still detached at the previous commit" test "$(git -C "$wt" rev-parse HEAD)" = "$previous_head"
t "checkout remains free" test "$("$wth" status "$wt")" = 'free clean'
no "no branch created on collision" git -C "$wt" show-ref --verify -q refs/heads/feat/ignored-collision

# A normal release must leave the branch and scratch in place on the same collision.
git -C "$wt" switch -qc feat/release-collision "$previous_head" || exit 1
"$wth" adopt "$wt" >/dev/null || exit 1
release_scratch=$("$wth" scratch "$wt") || exit 1
printf 'handoff\n' > "$release_scratch/notes"
no "release refuses to overwrite an ignored file" "$wth" release "$wt"
t "release preserves the ignored file" test "$(cat "$wt/.env")" = 'local configuration'
t "release keeps the original branch checked out" test "$(git -C "$wt" symbolic-ref --short HEAD)" = 'feat/release-collision'
t "release keeps live scratch on collision" test -f "$release_scratch/notes"

# Retry once the owner has moved the local file out of the way, then reuse the worktree.
mv "$wt/.env" "$root/saved.env" || exit 1
t "release works after the collision is resolved" "$wth" release "$wt"
t "release archives the old branch scratch" grep -qx handoff "$root"/archive/app/feat-release-collision-*/notes
t "start reuses the released worktree" "$wth" start feat/next-issue "$wt"
t "new branch starts at the updated default branch" test "$(git -C "$wt" rev-parse HEAD)" = "$(git rev-parse main)"
t "new branch contains the upstream file" test "$(cat "$wt/.env")" = 'upstream configuration'

# A task key keeps one directory across branches and releases.
task="$root/scratch/app/TICKET-42"
mkdir -p "$task" || exit 1
printf 'ticket notes\n' > "$task/notes"
t "bind a task key to the current branch" "$wth" adopt --scratch-key TICKET-42 "$wt"
t "branch scratch resolves to the task directory" test "$("$wth" scratch "$wt")" = "$task"
t "look up the task from the main checkout" test "$("$wth" scratch path TICKET-42 "$root/app")" = "$task"
no "reject changing the task key of an adopted branch" "$wth" adopt --scratch-key TICKET-43 "$wt"
no "reject discarding task scratch through release" "$wth" release "$wt" --discard-scratch
t "release leaves task scratch in place" "$wth" release "$wt"
t "task notes survive release" grep -qx 'ticket notes' "$task/notes"
t "an unkeyed branch can share the directory name" "$wth" start TICKET-42 "$wt"
t "unkeyed release also preserves marked task scratch" "$wth" release "$wt"
t "marked task notes survive unkeyed release" grep -qx 'ticket notes' "$task/notes"
no "invalid task key cannot start a branch" "$wth" start feat/invalid-key --scratch-key ../bad "$wt"
t "task can continue on a different branch" "$wth" start feat/continue --scratch-key TICKET-42 "$wt"
t "another branch resolves the same task" test "$("$wth" scratch "$wt")" = "$task"
t "second release retains task scratch" "$wth" release "$wt"
t "task archive preview works without a branch" "$wth" scratch archive TICKET-42 "$wt" --check
t "preview leaves the task directory in place" test -d "$task"
mkdir "$task-finalized" || exit 1
no "archive refuses an existing target" "$wth" scratch archive TICKET-42 "$wt"
t "archive collision preserves the source" test -f "$task/notes"
t "archive collision does not nest source" test ! -e "$task-finalized/TICKET-42"
rmdir "$task-finalized" || exit 1
t "archive task from detached checkout" "$wth" scratch archive TICKET-42 "$wt"
t "archived notes are preserved" grep -qx 'ticket notes' "$task-finalized/notes"
t "archive is repeatable" "$wth" scratch archive TICKET-42 "$root/app"
no "archived key cannot accidentally recreate task scratch" "$wth" start feat/reopen --scratch-key TICKET-42 "$wt"
t "archived key leaves worktree free" test "$("$wth" status "$wt")" = "free clean"

echo "$pass passed, $fail failed"; [ "$fail" -eq 0 ]
