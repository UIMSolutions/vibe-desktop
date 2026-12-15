# Neko Assembly Viewer

Run `dub run --compiler=ldc2` in this directory on Linux. Port 18781 must be free. Node.js/npm is required for the initial build, which embeds pinned Three.js 0.170.0 using esbuild 0.24.2. No CDN or node_modules is required at runtime.

The authenticated local REST endpoint serves an embedded fictional pump assembly with six components in three groups. The frontend creates simplified box geometry, links component identifiers to mesh selection and details, aggregates a bill of materials, and supports visibility, isolation, orbit, zoom and an explosion slider. The tree and bill of materials remain usable when WebGL initialization fails. License text is accessible via the authenticated /api/licenses endpoint.

This example is not a CAD model importer or a production PLM application. Geometry and explosion vectors are illustrative, not engineering data. No persistence, arbitrary-depth product structure, GLB-to-BOM mapping, measurement or ERP integration is implemented. CI builds the executable and checks the bundled JavaScript syntax; actual GPU rendering and user interactions require separate verification. Native GTK/WebKitGTK and appropriate drivers are still required.
