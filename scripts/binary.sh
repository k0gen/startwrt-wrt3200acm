#!/bin/bash
set -euo pipefail
# shellcheck disable=SC1091
source "$(dirname "$0")/common.sh"

need docker
[ -f "$SRC/projects/start-wrt/web/dist/startwrt/browser/index.html" ] || {
	echo "ERROR: run make web first" >&2
	exit 1
}

echo "==> Generating StartWRT build metadata"
(
	cd "$SRC"
	PLATFORM=aarch64 make metadata
)

echo "==> Cross-building startwrt for armv7"
ensure_builder_swap
docker volume create wrt3200acm-cargo-registry >/dev/null
docker volume create wrt3200acm-cargo-git >/dev/null

SRC_MOUNT="$SRC"
SRC_VOL=
if docker_bind_visible "$SRC" "projects/start-wrt/backend/ctrl/Cargo.toml"; then
	:
else
	echo "==> Docker daemon cannot see $SRC; staging the tree into a volume"
	SRC_VOL=wrt3200acm-src
	copy_dir_to_volume "$SRC" "$SRC_VOL"
	SRC_MOUNT="$SRC_VOL"
fi

docker run --rm \
	--platform linux/amd64 \
	-e DISABLE_RVA23=1 \
	-e STARTWRT_GIT_HASH="$STARTWRT_COMMIT" \
	-e CARGO_BUILD_JOBS=1 \
	-e RUSTFLAGS="--cfg libc_unstable_time64" \
	-v wrt3200acm-cargo-registry:/usr/local/cargo/registry \
	-v wrt3200acm-cargo-git:/usr/local/cargo/git \
	-v "$SRC_MOUNT":/workdir \
	-w /workdir \
	"$CARGO_ZIGBUILD_IMAGE" \
	cargo zigbuild \
		--manifest-path=./projects/start-wrt/backend/ctrl/Cargo.toml \
		--release \
		--locked \
		--target=arm-unknown-linux-musleabihf \
		-j 1

mkdir -p "$RESULTS"
if [ -n "$SRC_VOL" ]; then
	copy_file_from_volume "$SRC_VOL" "target/arm-unknown-linux-musleabihf/release/startwrt" "$RESULTS/startwrt-armv7"
	chmod +x "$RESULTS/startwrt-armv7"
else
	BIN="$SRC/target/arm-unknown-linux-musleabihf/release/startwrt"
	[ -x "$BIN" ] || {
		echo "ERROR: missing $BIN" >&2
		exit 1
	}
	/bin/cp -f "$BIN" "$RESULTS/startwrt-armv7"
fi
echo "==> Binary $(wc -c < "$RESULTS/startwrt-armv7") bytes"
