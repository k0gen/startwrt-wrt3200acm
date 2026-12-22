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
docker run --rm \
	--platform linux/amd64 \
	-e DISABLE_RVA23=1 \
	-e STARTWRT_GIT_HASH="$STARTWRT_COMMIT" \
	-e CARGO_BUILD_JOBS=1 \
	-e RUSTFLAGS="--cfg libc_unstable_time64" \
	-v "$HOME/.cargo/registry":/usr/local/cargo/registry \
	-v "$HOME/.cargo/git":/usr/local/cargo/git \
	-v "$SRC":/workdir \
	-w /workdir \
	"$CARGO_ZIGBUILD_IMAGE" \
	cargo zigbuild \
		--manifest-path=./projects/start-wrt/backend/ctrl/Cargo.toml \
		--release \
		--locked \
		--target=arm-unknown-linux-musleabihf \
		-j 1

BIN="$SRC/target/arm-unknown-linux-musleabihf/release/startwrt"
[ -x "$BIN" ] || {
	echo "ERROR: missing $BIN" >&2
	exit 1
}
mkdir -p "$RESULTS"
/bin/cp -f "$BIN" "$RESULTS/startwrt-armv7"
echo "==> Binary $(wc -c < "$BIN") bytes"
