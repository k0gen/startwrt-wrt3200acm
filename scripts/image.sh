#!/bin/bash
set -euo pipefail
# shellcheck disable=SC1091
source "$(dirname "$0")/common.sh"

need docker
APK="$RESULTS/startwrt-${STARTWRT_VERSION}_${OPENWRT_PKGARCH}.apk"
[ -f "$APK" ] || {
	echo "ERROR: run make apk first" >&2
	exit 1
}
SDK_APK=$(find "$RESULTS" -maxdepth 1 -name "startwrt-${STARTWRT_VERSION}-r*.apk" | head -1)
[ -n "$SDK_APK" ] || {
	echo "ERROR: missing startwrt-${STARTWRT_VERSION}-r*.apk; run make apk first" >&2
	exit 1
}

"$ROOT/scripts/ensure-openwrt-image.sh"
download "$OPENWRT_IB_URL" "$DL/$(basename "$OPENWRT_IB_URL")" "$OPENWRT_IB_SHA256"

VOL=wrt3200acm-ib
docker volume create "$VOL" >/dev/null

FILES="$WORK/ib-files"
rm -rf "$FILES"
mkdir -p "$FILES"
/bin/cp -a "$ROOT/overlay/." "$FILES/"

echo "==> Building Image Builder firmware"
docker run --rm \
	--platform linux/amd64 \
	-v "$VOL":/ib \
	-v "$DL":/dl \
	-v "$FILES":/files \
	-v "$RESULTS":/results \
	-v "$SDK_APK":/startwrt.apk:ro \
	-w /ib \
	"$OPENWRT_BUILD_IMAGE" \
	bash -lc '
		set -euo pipefail
		archive="/dl/'"$(basename "$OPENWRT_IB_URL")"'"
		if [ ! -f /ib/.extracted ]; then
			echo "==> Extracting OpenWrt Image Builder into the case-sensitive volume"
			find /ib -mindepth 1 -delete
			tar --zstd -xf "$archive" --strip-components=1 -C /ib
			touch /ib/.extracted
		fi
		mkdir -p /ib/packages
		rm -f /ib/packages/startwrt-*.apk
		cp /startwrt.apk "/ib/packages/'"$(basename "$SDK_APK")"'"
		rm -f /ib/packages/packages.adb
		make image \
			PROFILE='"$OPENWRT_PROFILE"' \
			PACKAGES="luci luci-app-attendedsysupgrade luci-app-package-manager startwrt" \
			FILES=/files \
			EXTRA_IMAGE_NAME=startwrt-'"$STARTWRT_VERSION"'
		find /ib/bin/targets/mvebu/cortexa9 -maxdepth 1 -type f \
			\( -name "*startwrt*sysupgrade.bin" -o -name "*startwrt*factory.img" -o -name "*.manifest" \) \
			-exec cp {} /results/ \;
	'

(
	cd "$RESULTS"
	if command -v sha256sum >/dev/null 2>&1; then
		sha256sum ./*startwrt*sysupgrade.bin ./*startwrt*factory.img \
			"startwrt-${STARTWRT_VERSION}_${OPENWRT_PKGARCH}.apk" \
			> sha256sums
	else
		shasum -a 256 ./*startwrt*sysupgrade.bin ./*startwrt*factory.img \
			"startwrt-${STARTWRT_VERSION}_${OPENWRT_PKGARCH}.apk" \
			> sha256sums
	fi
)
echo "==> Images in $RESULTS"
cat "$RESULTS/sha256sums"
