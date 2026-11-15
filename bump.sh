#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
cd "$root"
if [[ ! -e proton-ge-custom/.git ]]; then
  git submodule update --init --quiet --filter=tree:0 proton-ge-custom >&2
fi
git -C proton-ge-custom fetch --quiet --tags origin
latest=$(curl -fsSL https://api.github.com/repos/GloriousEggroll/proton-ge-custom/releases/latest \
  | sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' | head -1 || true)
if [[ -z $latest ]]; then
  latest=$(git -C proton-ge-custom tag -l 'GE-Proton*' | grep -E '^GE-Proton[0-9]+-[0-9]+$' | sort -V | tail -1)
  echo "Couldn't read GE's latest release from GitHub, using the newest tag $latest" >&2
fi
major=$(git symbolic-ref --short HEAD | sed -n 's/^proton-\([0-9][0-9]*\)$/\1/p')
if [[ -n $major && $latest != GE-Proton$major-* ]]; then
  latest=$(git -C proton-ge-custom tag -l "GE-Proton$major-*" | grep -E "^GE-Proton$major-[0-9]+\$" | sort -V | tail -1)
  echo "GE's latest release is outside this branch, using the newest GE-Proton$major tag $latest" >&2
fi
tag=${1:-$latest}
current=$(git -C proton-ge-custom describe --tags --exact-match HEAD 2>/dev/null || true)
git -C proton-ge-custom checkout -q "$tag"
git add proton-ge-custom
if [[ $tag != "$current" ]]; then
  echo 1 > REVISION
fi
git add REVISION
./build.sh prepare
echo "proton-ge-custom is at $tag. Commit, then tag $(./build.sh name) to release."
