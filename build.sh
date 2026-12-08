#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
cd "$root"
step=${1:-all}
if [[ -n ${SOURCE_DIR:-} ]]; then
  src=$SOURCE_DIR
elif [[ ${GITHUB_ACTIONS:-} == true ]]; then
  src=proton-ge-custom
else
  src=build/ge-source
fi
export CCACHE_DIR=${CCACHE_DIR:-$root/ccache}

if [[ ! -e proton-ge-custom/.git ]]; then
  git submodule update --init --quiet --filter=tree:0 proton-ge-custom >&2
fi
tag=$(git -C proton-ge-custom describe --tags --exact-match HEAD)
derived=proton-lumoria-${tag#GE-Proton}.$(cat REVISION)
if [[ -n ${NAME:-} && $NAME != "$derived" ]]; then
  echo "$NAME doesn't match proton-ge-custom at $tag with REVISION $(cat REVISION), expected $derived" >&2
  exit 1
fi
name=$derived
mkdir -p logs out build

prepare() {
  git -C proton-ge-custom submodule update --init --recursive --filter=tree:0 --jobs 8
  if [[ $src != proton-ge-custom ]]; then
    rm -rf -- "$src"
    git -C proton-ge-custom worktree prune
    git -C proton-ge-custom submodule foreach --quiet --recursive 'git worktree prune'
    git -C proton-ge-custom worktree add -q --detach "$root/$src" HEAD
    git -C proton-ge-custom submodule foreach --quiet --recursive \
      "git worktree add -q --detach \"$root/$src/\$displaypath\" \$sha1"
  fi
  cp patches/*.patch "$src/patches/wine-hotfixes/em-fixups/"
  local rc=0
  (cd "$src" && ./patches/protonprep-valve-staging.sh) > logs/prepare.log 2>&1 || rc=$?
  if [[ $rc -ne 0 ]] \
    || grep -Eiq 'Hunk #[0-9]+ FAILED|malformed patch|can.t find file to patch|Reversed .*patch' logs/prepare.log \
    || find "$src" -name '*.rej' -print -quit | grep -q .; then
    echo "Preparation failed (exit $rc), see logs/prepare.log" >&2
    exit 1
  fi
  for p in patches/*.patch; do
    if ! patch -d "$src/wine" -p1 -R --dry-run -s -f < "$p" > /dev/null; then
      echo "$p is not applied in $src/wine" >&2
      exit 1
    fi
  done
  if [[ ${STRIP_EARLY:-0} == 1 ]]; then
    patch -d "$src" -Np1 -i .github/patches/0001-build-strip-binaries-early.patch
  fi
  echo "Prepared $tag in $src with: $(cd patches && echo *.patch)"
}

reconfigure_synced_sources() {
  local dir pkg
  for dir in src-*/; do
    dir=${dir%/}
    pkg=${dir#src-}
    if [[ -f $dir/configure.ac && ! -f $dir/configure ]]; then
      echo "Regenerating autoconf files for $pkg"
      rm -f ".$pkg-"*-configure
    fi
  done
}

build() {
  [[ -f $src/configure.sh ]] || { echo "No prepared source in $src, run build.sh prepare" >&2; exit 1; }
  local rel
  rel=$(realpath --relative-to=build "$src")
  cd build
  if [[ ! -f Makefile ]] || ! grep -qx "BUILD_NAME := $name" Makefile || ! grep -qx "SRCDIR     := $rel" Makefile; then
    "$rel/configure.sh" --build-name="$name" --container-engine=docker
    rm -f dist/compatibilitytool.vdf
  fi
  rm -rf -- "$name" "$name.tar.gz" "$name.sha512sum"
  local status=0
  make -j"$(nproc)" redist 2>&1 | tee "$root/logs/make.log" || status=$?
  if [[ $status -ne 0 ]]; then
    grep -Eq '/src-[^/]+/build-aux/missing: No such file or directory' "$root/logs/make.log" || exit "$status"
    reconfigure_synced_sources
    rm -rf -- "$name" "$name.tar.gz" "$name.sha512sum"
    make -j"$(nproc)" redist
  fi
  echo "$(cut -d' ' -f1 "$name/version") $name" > "$name/version"
  tar -czf "$name.tar.gz" "$name"
  sha512sum "$name.tar.gz" > "$name.sha512sum"
  cp "$name.tar.gz" "$name.sha512sum" "$root/out/"
  echo "Built out/$name.tar.gz"
}

case $step in
  name) echo "$name" ;;
  prepare) prepare ;;
  build) build ;;
  all) prepare; build ;;
  *) echo "Usage: build.sh [name|prepare|build|all]" >&2; exit 2 ;;
esac
