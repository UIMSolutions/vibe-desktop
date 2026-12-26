#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p .dub/vector
exec 9>.dub/vector/build.lock
flock 9
stamp=$(sha256sum package.json prepare-vector.sh | sha256sum | cut -d ' ' -f 1)
if [ -s .dub/vector/pdf-lib.mjs ] && [ -s .dub/vector/pdf-lib-license.txt ] && [ -f .dub/vector/stamp ] && [ "$(cat .dub/vector/stamp)" = "$stamp" ] && [ -f node_modules/pdf-lib/package.json ]; then exit 0; fi
npm install --ignore-scripts --no-audit --no-fund --package-lock=false
cp node_modules/pdf-lib/dist/pdf-lib.esm.min.js .dub/vector/pdf-lib.mjs
cp node_modules/pdf-lib/LICENSE.md .dub/vector/pdf-lib-license.txt
printf '%s\n' "$stamp" > .dub/vector/stamp
