#!/bin/bash
set -euo pipefail
# shellcheck disable=SC1091
source "$(dirname "$0")/common.sh"

need docker
if docker image inspect "$OPENWRT_BUILD_IMAGE" >/dev/null 2>&1; then
	exit 0
fi

echo "==> Building $OPENWRT_BUILD_IMAGE"
docker build --platform linux/amd64 -t "$OPENWRT_BUILD_IMAGE" - <<'EOF'
FROM debian:stable-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
	build-essential clang flex bison gawk gettext git libncurses-dev \
	libssl-dev python3 python3-setuptools rsync unzip wget zlib1g-dev \
	file zstd ca-certificates xxd \
	&& rm -rf /var/lib/apt/lists/*
EOF
