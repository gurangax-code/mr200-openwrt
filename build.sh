#!/bin/sh
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
OPENWRT_DIR="$ROOT/openwrt"
TAG="v25.12.7"

if [ ! -d "$OPENWRT_DIR/.git" ]; then
  git clone --branch "$TAG" --depth 1 https://github.com/openwrt/openwrt.git "$OPENWRT_DIR"
fi

cd "$OPENWRT_DIR"
git fetch --tags --depth 1 origin "$TAG"
git checkout --detach "$TAG"

git apply --check "$ROOT/patches/100-mr200-v1-16m.patch"
git apply "$ROOT/patches/100-mr200-v1-16m.patch"

./scripts/feeds update -a
./scripts/feeds install -a

cp "$ROOT/config.seed" .config
make defconfig
make -j"$(nproc)" download
make -j"$(nproc)" V=s

echo
echo "Build complete. Review the sysupgrade image and its partition/header metadata before flashing."
find bin/targets/ramips/mt7620 -maxdepth 1 -type f -name '*mr200*' -o -name '*archer-mr200*'
