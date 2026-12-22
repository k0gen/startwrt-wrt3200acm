#!/bin/bash
set -euo pipefail
# shellcheck disable=SC1091
source "$(dirname "$0")/common.sh"

need docker
BIN="$RESULTS/startwrt-armv7"
[ -x "$BIN" ] || {
	echo "ERROR: run make binary first" >&2
	exit 1
}

"$ROOT/scripts/ensure-openwrt-image.sh"
download "$OPENWRT_SDK_URL" "$DL/$(basename "$OPENWRT_SDK_URL")" "$OPENWRT_SDK_SHA256"

VOL=wrt3200acm-sdk
docker volume create "$VOL" >/dev/null

STAGE="$WORK/apk-stage"
rm -rf "$STAGE"
mkdir -p "$STAGE/src"
/bin/cp -f "$BIN" "$STAGE/startwrt"
/bin/cp -a "$SRC/projects/start-wrt/package/startwrt" "$STAGE/startwrt-pkg"
/bin/cp -a "$SRC/projects/start-wrt" "$STAGE/src/start-wrt"

echo "==> Packaging startwrt apk"
docker run --rm \
	--platform linux/amd64 \
	-v "$VOL":/sdk \
	-v "$DL":/dl \
	-v "$STAGE":/stage \
	-w /sdk \
	"$OPENWRT_BUILD_IMAGE" \
	bash -lc '
		set -euo pipefail
		archive="/dl/'"$(basename "$OPENWRT_SDK_URL")"'"
		if [ ! -f /sdk/.extracted ]; then
			echo "==> Extracting OpenWrt SDK into the case-sensitive volume"
			find /sdk -mindepth 1 -delete
			tar --zstd -xf "$archive" --strip-components=1 -C /sdk
			touch /sdk/.extracted
		fi
		rm -rf /sdk/package/startwrt
		mkdir -p /sdk/package/startwrt
		cp -a /stage/startwrt-pkg/. /sdk/package/startwrt/
		make -C /sdk defconfig
		make -C /sdk/package/startwrt TOPDIR=/sdk clean \
			STARTWRT_SRC=/stage/src/start-wrt \
			STARTWRT_PREBUILT=/stage/startwrt \
			STARTWRT_VERSION='"$STARTWRT_VERSION"' \
			STARTWRT_PKGARCH='"$OPENWRT_PKGARCH"'
		make -C /sdk/package/startwrt TOPDIR=/sdk \
			STARTWRT_SRC=/stage/src/start-wrt \
			STARTWRT_PREBUILT=/stage/startwrt \
			STARTWRT_VERSION='"$STARTWRT_VERSION"' \
			STARTWRT_PKGARCH='"$OPENWRT_PKGARCH"' \
			compile
		find /sdk/bin -name "startwrt-*.apk" -print
	'

mkdir -p "$RESULTS"
docker run --rm \
	--platform linux/amd64 \
	-v "$VOL":/sdk \
	-v "$RESULTS":/results \
	"$OPENWRT_BUILD_IMAGE" \
	bash -lc '
		set -euo pipefail
		apk=$(find /sdk/bin -name "startwrt-'"$STARTWRT_VERSION"'-r*.apk" | head -1)
		test -n "$apk"
		cp "$apk" "/results/$(basename "$apk")"
		cp "$apk" "/results/startwrt-'"$STARTWRT_VERSION"_"$OPENWRT_PKGARCH"'.apk"
	'
echo "==> APK $RESULTS/startwrt-${STARTWRT_VERSION}_${OPENWRT_PKGARCH}.apk"
