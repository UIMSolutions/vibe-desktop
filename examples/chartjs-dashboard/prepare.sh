#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p .dub/chartjs
exec 9>.dub/chartjs/assets.lock
flock 9
out=.dub/chartjs
if [ -s "$out/chart.umd.js" ] && [ -s "$out/tabler.min.css" ] && [ -s "$out/licenses.txt" ] && [ -f "$out/version" ] && [ "$(cat "$out/version")" = "4.4.9/1.0.0" ]; then exit 0; fi
npm install --ignore-scripts --no-audit --no-fund --package-lock=false
cp node_modules/chart.js/dist/chart.umd.js "$out/chart.umd.js.tmp"
cp node_modules/@tabler/core/dist/css/tabler.min.css "$out/tabler.min.css.tmp"
cat node_modules/chart.js/LICENSE.md node_modules/@tabler/core/LICENSE > "$out/licenses.txt.tmp"
for f in chart.umd.js tabler.min.css licenses.txt; do test -s "$out/$f.tmp"; mv "$out/$f.tmp" "$out/$f"; done
printf '%s\n' '4.4.9/1.0.0' > "$out/version"
