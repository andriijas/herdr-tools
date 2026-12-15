#!/usr/bin/env bash
# Copy wth's files into the directories you name. Run it again after `git pull` to update.
#   ./install.sh --bin <dir> [--skills <dir>]
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
bin="" skills=""
while [ $# -gt 0 ]; do
  case "$1" in
    --bin) bin="${2:-}"; shift 2;;
    --skills) skills="${2:-}"; shift 2;;
    *) echo "unknown argument: $1" >&2; exit 1;;
  esac
done
[ -n "$bin$skills" ] || { echo "usage: ./install.sh --bin <dir> [--skills <dir>]" >&2; exit 1; }
expand() { case "$1" in "~") echo "$HOME";; "~/"*) echo "$HOME/${1#\~/}";; *) echo "$1";; esac; }
if [ -n "$bin" ]; then
  bin=$(expand "$bin"); mkdir -p "$bin"
  for f in "$here"/bin/*; do cp "$f" "$bin/$(basename "$f")"; chmod +x "$bin/$(basename "$f")"; done
  echo "installed bin/ to $bin"
fi
if [ -n "$skills" ]; then
  skills=$(expand "$skills"); mkdir -p "$skills"
  for d in "$here"/skills/*/; do rm -rf "${skills:?}/$(basename "$d")"; cp -R "$d" "$skills/$(basename "$d")"; done
  echo "installed skills/ to $skills"
fi
