#!/bin/bash
set -euo pipefail
# shellcheck disable=SC1091
source "$(dirname "$0")/common.sh"

need git
echo "==> Locked commit $STARTWRT_COMMIT"
if [ -n "${STARTWRT_TAG}" ]; then
	echo "==> Locked tag $STARTWRT_TAG"
fi

echo "==> Latest start-wrt tags on origin"
git ls-remote --tags "$STARTWRT_GIT_URL" 'start-wrt/v*' \
	| awk '{print $2}' \
	| sed 's#refs/tags/##' \
	| grep -v '\^{}' \
	| sort -V \
	| tail -10
