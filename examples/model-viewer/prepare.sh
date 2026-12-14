#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p .dub/viewer
exec 9>.dub/viewer/build.lock
flock 9
stamp=$(sha256sum package.json prepare.sh frontend/viewer.js generate-model.py | sha256sum | cut -d ' ' -f 1)
if [ -s .dub/viewer/app.js ] && [ -s .dub/viewer/sample.glb ] && [ -s .dub/viewer/three-license.txt ] && [ -f .dub/viewer/stamp ] && [ "$(cat .dub/viewer/stamp)" = "$stamp" ]; then exit 0; fi
npm install --ignore-scripts --no-audit --no-fund --package-lock=false
# esbuild uses its platform-specific optional binary dependency.
node_modules/.bin/esbuild frontend/viewer.js --bundle --format=iife --platform=browser --target=es2020 --legal-comments=inline --outfile=.dub/viewer/app.js
cp node_modules/three/LICENSE .dub/viewer/three-license.txt
python3 generate-model.py .dub/viewer/sample.glb
printf '%s\n' "$stamp" > .dub/viewer/stamp
