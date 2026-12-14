# Graphics Services — 0.6.0 foundation

Graphics rendering stays in the Webview frontend; business state and services stay in D. Applications embed all UI assets and do not require a CDN. Native GTK/WebKitGTK, graphics drivers and system libraries remain runtime dependencies.

## Examples

- `examples/graphics-2d`: interactive fictional warehouse diagram using Canvas 2D; pan, zoom and select.
- `examples/graphics-3d`: colored cube, shader compilation, rotation speed and pause/resume; WebGL 2 preferred, WebGL 1 fallback, clear unavailable/context-lost messages.

Run either from its package directory with `dub run --compiler=ldc2`. Ports 18776 and 18777 must be available. Neither example requires npm. Both use protected mode and the existing public bootstrap paths /, /app.js and /style.css. The capability report POST is authenticated using the session token.

The D `GraphicsCapabilities` struct validates the shape of the browser report and provides a preferred WebGL renderer hint. The report is advisory, not an authorization or GPU certification. WebGPU detection reports presence of navigator.gpu only; adapter/device availability is not checked. Graphics context creation does not establish hardware acceleration or performance. WebGL availability is dependent on target OS, engine, GPU, drivers and configuration.

MIME inference covers GLTF, GLB, OBJ, STL, KTX2, GLSL/WGSL, GeoJSON and WASM. This is format recognition, not model loading, shader validation or a WASM execution policy. Protected mode does not automatically publish additional model/texture/font routes. CSP has not been weakened. Local model loading, explicit resource access policy, optional version-pinned Three.js/ECharts/OpenLayers adapters and browser rendering tests are follow-up work. CI currently builds examples and checks JS syntax; interactive graphics and physical GPU behavior still require target-system tests.
