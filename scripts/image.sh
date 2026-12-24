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

DL_MOUNT="$DL"
FILES_MOUNT="$FILES"
RESULTS_MOUNT="$RESULTS"
APK_MOUNT="$SDK_APK"
if docker_bind_visible "$DL" "$(basename "$OPENWRT_IB_URL")" \
	&& docker_bind_visible "$FILES" "etc/uci-defaults/99-startwrt-guest" \
	&& docker_bind_visible "$RESULTS" "$(basename "$SDK_APK")"; then
	:
else
	echo "==> Docker daemon cannot see job paths; staging Image Builder inputs into volumes"
	DL_MOUNT=wrt3200acm-dl
	FILES_MOUNT=wrt3200acm-ib-files
	RESULTS_MOUNT=wrt3200acm-results
	copy_file_to_volume "$DL/$(basename "$OPENWRT_IB_URL")" "$DL_MOUNT" "$(basename "$OPENWRT_IB_URL")"
	copy_dir_to_volume "$FILES" "$FILES_MOUNT"
	docker volume create "$RESULTS_MOUNT" >/dev/null
	copy_file_to_volume "$SDK_APK" "$RESULTS_MOUNT" "$(basename "$SDK_APK")"
	APK_MOUNT=
fi

rm -f "$RESULTS"/openwrt-*-startwrt-*-sysupgrade.bin \
	"$RESULTS"/openwrt-*-startwrt-*-factory.img \
	"$RESULTS"/openwrt-*-startwrt-*.manifest \
	"$RESULTS"/sha256sums

echo "==> Building Image Builder firmware"
if [ -n "$APK_MOUNT" ]; then
	docker run --rm \
		--platform linux/amd64 \
		--ulimit nofile=65536:65536 \
		--security-opt seccomp=unconfined \
		-v "$VOL":/ib \
		-v "$DL_MOUNT":/dl \
		-v "$FILES_MOUNT":/files \
		-v "$RESULTS_MOUNT":/results \
		-v "$APK_MOUNT":/startwrt.apk:ro \
		-w /ib \
		"$OPENWRT_BUILD_IMAGE" \
		bash -lc '
			set -euo pipefail
			archive="/dl/'"$(basename "$OPENWRT_IB_URL")"'"
			want="'"$(basename "$OPENWRT_IB_URL")"'"
			if [ ! -f /ib/.extracted ] || [ "$(cat /ib/.extracted)" != "$want" ]; then
				echo "==> Extracting OpenWrt Image Builder into the case-sensitive volume"
				find /ib -mindepth 1 -delete
				tar --zstd -xf "$archive" --strip-components=1 -C /ib
				printf "%s\n" "$want" > /ib/.extracted
			fi
			mkdir -p /ib/packages
			rm -f /ib/packages/startwrt-*.apk
			cp /startwrt.apk "/ib/packages/'"$(basename "$SDK_APK")"'"
			rm -f /ib/packages/packages.adb
			echo "==> entropy_avail=$(cat /proc/sys/kernel/random/entropy_avail 2>/dev/null || echo unknown)"
			echo "==> nofile soft=$(ulimit -Sn) hard=$(ulimit -Hn)"
			export STAGING_DIR_HOST=/ib/staging_dir/host
			echo "==> fakeroot probe"
			timeout 60 /ib/staging_dir/host/bin/fakeroot true
			timeout 60 bash -c "echo fakeroot-subst=\$(/ib/staging_dir/host/bin/fakeroot echo ok)"
			make -s _check_keys
			echo "==> Indexing Image Builder packages"
			(cd /ib/packages && /ib/staging_dir/host/bin/apk mkndx \
				--keys-dir /ib/keys --sign /ib/keys/local-private-key.pem \
				--allow-untrusted --output packages.adb *.apk)
			echo "==> Checking OpenWrt package indexes"
			while read -r url; do
				[ -n "$url" ] || continue
				echo "GET $url"
				wget -O /dev/null --timeout=30 --tries=2 "$url"
			done < /ib/repositories
			mkdir -p /ib/tmp
			touch /ib/packages/packages.adb
			echo "==> Package files newer than the index"
			find /ib/packages -cnewer /ib/packages/packages.adb -print
			echo "==> Starting Image Builder make image"
			if ! make image V=s \
				PROFILE='"$OPENWRT_PROFILE"' \
				PACKAGES="luci luci-app-attendedsysupgrade luci-app-package-manager startwrt" \
				FILES=/files \
				EXTRA_IMAGE_NAME=startwrt-'"$STARTWRT_VERSION"'; then
				echo "==> Image Builder prerequisite errors"
				cat /ib/tmp/.prereq-error 2>/dev/null || true
				exit 1
			fi
			find /ib/bin/targets/mvebu/cortexa9 -maxdepth 1 -type f \
				\( -name "*startwrt*sysupgrade.bin" -o -name "*startwrt*factory.img" -o -name "*.manifest" \) \
				-exec cp {} /results/ \;
		'
else
	docker run --rm \
		--platform linux/amd64 \
		--ulimit nofile=65536:65536 \
		--security-opt seccomp=unconfined \
		-v "$VOL":/ib \
		-v "$DL_MOUNT":/dl \
		-v "$FILES_MOUNT":/files \
		-v "$RESULTS_MOUNT":/results \
		-w /ib \
		"$OPENWRT_BUILD_IMAGE" \
		bash -lc '
			set -euo pipefail
			archive="/dl/'"$(basename "$OPENWRT_IB_URL")"'"
			want="'"$(basename "$OPENWRT_IB_URL")"'"
			if [ ! -f /ib/.extracted ] || [ "$(cat /ib/.extracted)" != "$want" ]; then
				echo "==> Extracting OpenWrt Image Builder into the case-sensitive volume"
				find /ib -mindepth 1 -delete
				tar --zstd -xf "$archive" --strip-components=1 -C /ib
				printf "%s\n" "$want" > /ib/.extracted
			fi
			mkdir -p /ib/packages
			rm -f /ib/packages/startwrt-*.apk
			cp "/results/'"$(basename "$SDK_APK")"'" "/ib/packages/'"$(basename "$SDK_APK")"'"
			rm -f /ib/packages/packages.adb
			echo "==> entropy_avail=$(cat /proc/sys/kernel/random/entropy_avail 2>/dev/null || echo unknown)"
			echo "==> nofile soft=$(ulimit -Sn) hard=$(ulimit -Hn)"
			export STAGING_DIR_HOST=/ib/staging_dir/host
			echo "==> fakeroot probe"
			timeout 60 /ib/staging_dir/host/bin/fakeroot true
			timeout 60 bash -c "echo fakeroot-subst=\$(/ib/staging_dir/host/bin/fakeroot echo ok)"
			make -s _check_keys
			echo "==> Indexing Image Builder packages"
			(cd /ib/packages && /ib/staging_dir/host/bin/apk mkndx \
				--keys-dir /ib/keys --sign /ib/keys/local-private-key.pem \
				--allow-untrusted --output packages.adb *.apk)
			echo "==> Checking OpenWrt package indexes"
			while read -r url; do
				[ -n "$url" ] || continue
				echo "GET $url"
				wget -O /dev/null --timeout=30 --tries=2 "$url"
			done < /ib/repositories
			mkdir -p /ib/tmp
			touch /ib/packages/packages.adb
			echo "==> Package files newer than the index"
			find /ib/packages -cnewer /ib/packages/packages.adb -print
			echo "==> Starting Image Builder make image"
			if ! make image V=s \
				PROFILE='"$OPENWRT_PROFILE"' \
				PACKAGES="luci luci-app-attendedsysupgrade luci-app-package-manager startwrt" \
				FILES=/files \
				EXTRA_IMAGE_NAME=startwrt-'"$STARTWRT_VERSION"'; then
				echo "==> Image Builder prerequisite errors"
				cat /ib/tmp/.prereq-error 2>/dev/null || true
				exit 1
			fi
			find /ib/bin/targets/mvebu/cortexa9 -maxdepth 1 -type f \
				\( -name "*startwrt*sysupgrade.bin" -o -name "*startwrt*factory.img" -o -name "*.manifest" \) \
				-exec cp {} /results/ \;
		'
	ensure_docker_helper
	cid=$(docker create -v "$RESULTS_MOUNT":/results "$DOCKER_HELPER_IMAGE")
	docker cp "$cid:/results/." "$RESULTS/"
	docker rm "$cid" >/dev/null
fi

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
