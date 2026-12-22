#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "$ROOT/upstream.lock"

WORK="$ROOT/work"
SRC="$WORK/src"
DL="$ROOT/dl"
RESULTS="$ROOT/results"

need() {
	command -v "$1" >/dev/null 2>&1 || {
		echo "ERROR: missing $1" >&2
		exit 1
	}
}

sha256_check() {
	local sum="$1" file="$2"
	if command -v sha256sum >/dev/null 2>&1; then
		echo "$sum  $file" | sha256sum -c --quiet -
	else
		echo "$sum  $file" | shasum -a 256 -c --quiet -
	fi
}

extract_zst() {
	local archive="$1" dest="$2"
	mkdir -p "$dest"
	if tar --zstd -tf "$archive" >/dev/null 2>&1; then
		tar --zstd -xf "$archive" --strip-components=1 -C "$dest"
	elif tar -I zstd -tf "$archive" >/dev/null 2>&1; then
		tar -I zstd -xf "$archive" --strip-components=1 -C "$dest"
	else
		zstd -d -c "$archive" | tar -xf - --strip-components=1 -C "$dest"
	fi
}

download() {
	local url="$1" dest="$2" sum="$3"
	mkdir -p "$(dirname "$dest")"
	if [ -f "$dest" ] && sha256_check "$sum" "$dest"; then
		return 0
	fi
	echo "==> Downloading $(basename "$dest")"
	curl -fL --retry 3 -o "$dest" "$url"
	sha256_check "$sum" "$dest"
}

DOCKER_HELPER_IMAGE=alpine:3.21

ensure_docker_helper() {
	docker image inspect "$DOCKER_HELPER_IMAGE" >/dev/null 2>&1 || docker pull "$DOCKER_HELPER_IMAGE"
}

docker_bind_visible() {
	local hostpath="$1" marker="$2"
	ensure_docker_helper
	docker run --rm -v "$hostpath":/probe:ro "$DOCKER_HELPER_IMAGE" test -e "/probe/$marker"
}

copy_dir_to_volume() {
	local src="$1" vol="$2"
	ensure_docker_helper
	docker volume create "$vol" >/dev/null
	local cid
	cid=$(docker create -v "$vol":/dst "$DOCKER_HELPER_IMAGE")
	docker cp "$src/." "$cid:/dst/"
	docker rm "$cid" >/dev/null
}

copy_file_to_volume() {
	local src="$1" vol="$2" destname="$3"
	ensure_docker_helper
	docker volume create "$vol" >/dev/null
	local cid
	cid=$(docker create -v "$vol":/dst "$DOCKER_HELPER_IMAGE")
	docker cp "$src" "$cid:/dst/$destname"
	docker rm "$cid" >/dev/null
}

copy_file_from_volume() {
	local vol="$1" srcpath="$2" dest="$3"
	ensure_docker_helper
	local cid
	cid=$(docker create -v "$vol":/src "$DOCKER_HELPER_IMAGE")
	mkdir -p "$(dirname "$dest")"
	docker cp "$cid:/src/$srcpath" "$dest"
	docker rm "$cid" >/dev/null
}

docker_mem_bytes() {
	docker info --format '{{.MemTotal}}'
}

ensure_builder_swap() {
	local mem
	mem=$(docker_mem_bytes)
	echo "==> Docker daemon memory ${mem} bytes"
	if [ "${mem:-0}" -ge 12884901888 ]; then
		return 0
	fi
	echo "==> Docker daemon has less than 12 GiB RAM; enabling 8 GiB swap"
	ensure_docker_helper
	if docker run --rm --privileged -v /:/host "$DOCKER_HELPER_IMAGE" sh -c '
		set -eu
		if grep -q swapfile /host/proc/swaps; then
			echo "swapfile already active"
			cat /host/proc/swaps
			exit 0
		fi
		if [ ! -f /host/swapfile ]; then
			dd if=/dev/zero of=/host/swapfile bs=1M count=8192
			chmod 600 /host/swapfile
		fi
		mkswap /host/swapfile
		swapon /host/swapfile
		cat /host/proc/swaps
	'; then
		return 0
	fi
	echo "WARNING: could not enable swap; rustc may be killed if RAM is tight" >&2
}
