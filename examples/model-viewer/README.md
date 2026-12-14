# Offline Three.js model viewer

Linux example using pinned Three.js 0.170.0 and esbuild 0.24.2. Install Node.js/npm and Python 3 for the first build, then run `dub run --compiler=ldc2` in this directory. DUB prepares and embeds the bundle, Three.js MIT license, and a generated original GLB housing. The executable requires no node_modules, CDN or model files at runtime. GTK/WebKitGTK and graphics drivers remain system dependencies.

Port 18778 must be available. The viewer supports orbit, zoom, pan, reset, auto rotation, wireframe and model bounding dimensions. WebGL 2 is required; failures are displayed. GLB data is fetched via a token-protected endpoint, then parsed from memory. External model dependencies are rejected. Only the bundled sample is supported; arbitrary file import, textures, compression decoders and large models are future work. Model data is fictional, not a CAD measurement reference.

CI compiles the package, checks the JS bundle, validates the generated GLB header and checks the public bundle and unauthenticated API rejection in a temporary directory. This does not certify actual 3D rendering or physical GPU support. The build pins direct dependency versions but is not a hermetic supply-chain build.
