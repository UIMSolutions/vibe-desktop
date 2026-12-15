#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p .dub/charts
exec 9>.dub/charts/build.lock
flock 9
stamp=$(sha256sum package.json prepare.sh frontend/dashboard.js | sha256sum | cut -d ' ' -f 1)
if [ -s .dub/charts/app.js ] && [ -s .dub/charts/licenses.txt ] && [ -f .dub/charts/stamp ] && [ "$(cat .dub/charts/stamp)" = "$stamp" ]; then exit 0; fi
# A fresh isolated npm installation avoids incomplete or modified tracked node_modules.
work=$(mktemp -d "$PWD/.dub/charts/build.XXXXXX")
trap 'rm -rf "$work"' EXIT
cp package.json "$work/"
mkdir "$work/frontend"
cp frontend/dashboard.js "$work/frontend/"
(cd "$work" && npm install --ignore-scripts --no-audit --no-fund --package-lock=false)
(cd "$work" && node_modules/.bin/esbuild frontend/dashboard.js --bundle --platform=browser --format=iife --target=es2020 --legal-comments=inline --outfile=app.js)
# Resolve dependency locations from the actual installed ECharts package.
(cd "$work" && node --input-type=commonjs <<'JS'
const fs = require('node:fs');
const path = require('node:path');
const {createRequire} = require('node:module');
function packageRoot(req, name) {
    let dir = path.dirname(req.resolve(name));
    for (;;) {
        const manifest = path.join(dir,'package.json');
        if (fs.existsSync(manifest) && JSON.parse(fs.readFileSync(manifest,'utf8')).name === name) return dir;
        const parent = path.dirname(dir);
        if (parent === dir) throw Error('Package root missing: '+name);
        dir = parent;
    }
}
const echarts = packageRoot(require,'echarts');
const deps = createRequire(path.join(echarts,'package.json'));
const roots = [['echarts',echarts],['zrender',packageRoot(deps,'zrender')],['tslib',packageRoot(deps,'tslib')]];
let output = '';
for (const [name,root] of roots) {
    const license = ['LICENSE','LICENSE.txt','LICENSE.md','License.txt'].find(file=>fs.existsSync(path.join(root,file)));
    if (!license) throw Error('License missing: '+name);
    output += '\n--- '+name+' ---\n'+fs.readFileSync(path.join(root,license),'utf8')+'\n';
    for (const notice of ['NOTICE','NOTICE.txt','CopyrightNotice.txt']) {
        const file=path.join(root,notice);
        if(fs.existsSync(file))output += '\n'+fs.readFileSync(file,'utf8')+'\n';
    }
}
fs.writeFileSync('licenses.txt',output);
JS
)
mv "$work/app.js" .dub/charts/app.js
mv "$work/licenses.txt" .dub/charts/licenses.txt
printf '%s\n' "$stamp" > .dub/charts/stamp
