#!/bin/bash
set -euo pipefail
# shellcheck disable=SC1091
source "$(dirname "$0")/common.sh"

if [ -z "$(command -v node || true)" ] && [ -x "$HOME/.nvm/versions/node/v24.24.0/bin/node" ]; then
	export PATH="$HOME/.nvm/versions/node/v24.24.0/bin:$PATH"
fi
need npm
need node
node_major=$(node -p 'process.versions.node.split(".")[0]')
if [ "$node_major" -lt 24 ]; then
	echo "ERROR: Node.js 24 or newer is required, found $(node -v)" >&2
	exit 1
fi
[ -d "$SRC/projects/start-wrt/web" ] || {
	echo "ERROR: run make apply first" >&2
	exit 1
}

echo "==> Building production StartWRT UI"
(
	cd "$SRC"
	if [ ! -d node_modules ]; then
		npm ci
	fi
	npm run build:deps
	printf '%s\n' "$STARTWRT_COMMIT" > projects/start-wrt/build/env/GIT_HASH.txt
	./projects/start-wrt/web/update-config.sh
	npm run build:wrt
)
