#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p .dub/viewer
exec 9>.dub/viewer/build.lock
flock 9
stamp=$(sha256sum package.json prepare.sh frontend/assembly.js ../model-viewer/generate-model.py | sha256sum | cut -d ' ' -f1)
if [ -s .dub/viewer/sample.glb ] && [ -s .dub/viewer/app.js ] && [ -s .dub/viewer/three-license.txt ] && [ -f .dub/viewer/stamp ] && [ "$(cat .dub/viewer/stamp)" = "$stamp" ]; then exit 0; fi
npm install --ignore-scripts --no-audit --no-fund --package-lock=false
node_modules/.bin/esbuild frontend/assembly.js --bundle --platform=browser --format=iife --target=es2020 --legal-comments=inline --outfile=.dub/viewer/app.js.tmp
cp node_modules/three/LICENSE .dub/viewer/three-license.txt
mv .dub/viewer/app.js.tmp .dub/viewer/app.js
python3 ../model-viewer/generate-model.py .dub/viewer/sample.glb
printf '%s\n' "$stamp" > .dub/viewer/stamp
