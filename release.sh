#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
cd "$root"
repo=${REPO:?Set REPO=owner/name}
tag=$(git -C proton-ge-custom describe --tags --exact-match HEAD)
name=$(./build.sh name)
for f in "out/$name.tar.gz" "out/$name.sha512sum"; do
  [[ -f $f ]] || { echo "Missing $f, run build.sh first" >&2; exit 1; }
done
(cd out && sha512sum -c --quiet "$name.sha512sum")
if gh release view "$name" --repo "$repo" > /dev/null 2>&1; then
  if gh release view "$name" --repo "$repo" --json assets --jq '.assets[].name' \
      | grep -Fxq -e "$name.tar.gz" -e "$name.sha512sum"; then
    echo "$name already has a build on $repo, not uploading" >&2
    exit 1
  fi
  gh release upload "$name" "out/$name.tar.gz" "out/$name.sha512sum" --repo "$repo"
else
  gh release create "$name" "out/$name.tar.gz" "out/$name.sha512sum" --repo "$repo" \
    --target "$(git rev-parse HEAD)" --latest --title "$name" --notes "Based on $tag with $(cd patches && echo *.patch)"
fi
