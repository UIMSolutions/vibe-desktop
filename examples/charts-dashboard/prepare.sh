#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p .dub/charts
exec 9>.dub/charts/build.lock
flock 9
stamp=$(sha256sum package.json prepare.sh frontend/dashboard.js | sha256sum | cut -d ' ' -f1)
if [ -s .dub/charts/app.js ] && [ -s .dub/charts/licenses.txt ] && [ -f .dub/charts/stamp ] && [ "$(cat .dub/charts/stamp)" = "$stamp" ]; then exit 0; fi
npm install --ignore-scripts --no-audit --no-fund --package-lock=false
node_modules/.bin/esbuild frontend/dashboard.js --bundle --platform=browser --format=iife --target=es2020 --legal-comments=inline --outfile=.dub/charts/app.js
cat node_modules/echarts/LICENSE node_modules/zrender/LICENSE > .dub/charts/licenses.txt
if [ -f node_modules/echarts/NOTICE ]; then cat node_modules/echarts/NOTICE >> .dub/charts/licenses.txt; fi
printf '%s\n' "$stamp" > .dub/charts/stamp
