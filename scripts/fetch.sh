#!/bin/bash
set -euo pipefail
# shellcheck disable=SC1091
source "$(dirname "$0")/common.sh"

need git
mkdir -p "$WORK"

if [ ! -d "$SRC/.git" ]; then
	echo "==> Cloning StartWRT sources"
	git clone --filter=blob:none "$STARTWRT_GIT_URL" "$SRC"
fi

git -C "$SRC" fetch --tags origin
git -C "$SRC" checkout --force "$STARTWRT_COMMIT"
git -C "$SRC" reset --hard "$STARTWRT_COMMIT"
git -C "$SRC" clean -fdx
echo "==> StartWRT tree at $(git -C "$SRC" rev-parse HEAD)"
