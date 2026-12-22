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
