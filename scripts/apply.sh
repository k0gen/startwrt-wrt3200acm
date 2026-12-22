#!/bin/bash
set -euo pipefail
# shellcheck disable=SC1091
source "$(dirname "$0")/common.sh"

need patch
[ -d "$SRC/.git" ] || {
	echo "ERROR: run make fetch first" >&2
	exit 1
}

git -C "$SRC" checkout --force "$STARTWRT_COMMIT"
git -C "$SRC" reset --hard "$STARTWRT_COMMIT"
git -C "$SRC" clean -fd

while IFS= read -r patchfile; do
	[ -n "$patchfile" ] || continue
	echo "==> Applying $patchfile"
	patch -d "$SRC" -p1 --forward --batch < "$ROOT/patches/$patchfile"
done < "$ROOT/patches/series"

echo "==> Patch series applied"
