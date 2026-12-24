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

DL_MOUNT="$DL"
STAGE_MOUNT="$STAGE"
if docker_bind_visible "$DL" "$(basename "$OPENWRT_SDK_URL")" && docker_bind_visible "$STAGE" "startwrt"; then
	:
else
	echo "==> Docker daemon cannot see job paths; staging SDK inputs into volumes"
	DL_MOUNT=wrt3200acm-dl
	STAGE_MOUNT=wrt3200acm-apk-stage
	copy_file_to_volume "$DL/$(basename "$OPENWRT_SDK_URL")" "$DL_MOUNT" "$(basename "$OPENWRT_SDK_URL")"
	copy_dir_to_volume "$STAGE" "$STAGE_MOUNT"
fi

echo "==> Packaging startwrt apk"
docker run --rm \
	--platform linux/amd64 \
	--ulimit nofile=65536:65536 \
	--security-opt seccomp=unconfined \
	-v "$VOL":/sdk \
	-v "$DL_MOUNT":/dl \
	-v "$STAGE_MOUNT":/stage \
	-w /sdk \
	"$OPENWRT_BUILD_IMAGE" \
	bash -lc '
		set -euo pipefail
		archive="/dl/'"$(basename "$OPENWRT_SDK_URL")"'"
		want="'"$(basename "$OPENWRT_SDK_URL")"'"
		if [ ! -f /sdk/.extracted ] || [ "$(cat /sdk/.extracted)" != "$want" ]; then
			echo "==> Extracting OpenWrt SDK into the case-sensitive volume"
			find /sdk -mindepth 1 -delete
			tar --zstd -xf "$archive" --strip-components=1 -C /sdk
			printf "%s\n" "$want" > /sdk/.extracted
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
if docker_bind_visible "$RESULTS" "startwrt-armv7"; then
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
else
	APK_NAME=$(docker run --rm --platform linux/amd64 -v "$VOL":/sdk "$OPENWRT_BUILD_IMAGE" \
		bash -lc 'basename "$(find /sdk/bin -name "startwrt-'"$STARTWRT_VERSION"'-r*.apk" | head -1)"')
	[ -n "$APK_NAME" ] && [ "$APK_NAME" != "." ] || {
		echo "ERROR: SDK did not produce startwrt apk" >&2
		exit 1
	}
	copy_file_from_volume "$VOL" "bin/packages/$OPENWRT_PKGARCH/base/$APK_NAME" "$RESULTS/$APK_NAME"
	/bin/cp -f "$RESULTS/$APK_NAME" "$RESULTS/startwrt-${STARTWRT_VERSION}_${OPENWRT_PKGARCH}.apk"
fi
echo "==> APK $RESULTS/startwrt-${STARTWRT_VERSION}_${OPENWRT_PKGARCH}.apk"
