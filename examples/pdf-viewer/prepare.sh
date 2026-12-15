#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p .dub/pdf
exec 9>.dub/pdf/build.lock
flock 9
stamp=$(sha256sum package.json prepare.sh | sha256sum | cut -d ' ' -f 1)
if [ -s .dub/pdf/pdf.mjs ] && [ -s .dub/pdf/pdf.worker.mjs ] && [ -s .dub/pdf/style.css ] && [ -s .dub/pdf/pdf-license.txt ] && [ -f .dub/pdf/stamp ] && [ "$(cat .dub/pdf/stamp)" = "$stamp" ]; then exit 0; fi
npm install --ignore-scripts --no-audit --no-fund --package-lock=false
cp node_modules/pdfjs-dist/legacy/build/pdf.mjs .dub/pdf/pdf.mjs
cp node_modules/pdfjs-dist/legacy/build/pdf.worker.mjs .dub/pdf/pdf.worker.mjs
cp node_modules/pdfjs-dist/LICENSE .dub/pdf/pdf-license.txt
cp node_modules/@tabler/core/dist/css/tabler.min.css .dub/pdf/style.css
printf '%s\n' "$stamp" > .dub/pdf/stamp
