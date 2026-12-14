#!/bin/sh
set -eu
# Called with the example package directory. Never depend on caller cwd.
cd "$1"
mkdir -p .dub/tabler
exec 9>.dub/tabler/assets.lock
flock 9
css=.dub/tabler/tabler.min.css
if [ -s "$css" ] && [ -f .dub/tabler/version ] && [ "$(cat .dub/tabler/version)" = 1.0.0 ]; then
    exit 0
fi
command -v npm >/dev/null || {
    echo "Tabler assets require npm for the first build. Install Node.js/npm and retry." >&2
    exit 1
}
# The example manifest pins @tabler/core to 1.0.0.
npm install --ignore-scripts --no-audit --no-fund --package-lock=false
source=node_modules/@tabler/core/dist/css/tabler.min.css
test -s "$source" || { echo "Tabler CSS missing after npm install: $source" >&2; exit 1; }
cp "$source" "$css.tmp"
mv "$css.tmp" "$css"
printf '%s\n' 1.0.0 > .dub/tabler/version
