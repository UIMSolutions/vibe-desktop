# Offline Chart.js dashboard

Linux: install Node.js/npm and the native dependencies from the root README.
Run `dub run --compiler=ldc2` in this directory. The initial asset preparation
requires npm access; subsequent builds reuse cached assets. The executable
embeds Chart.js 4.4.9 and Tabler 1.0.0, with no runtime CDN or Node dependency.
The existing protected-mode CSP and token policy are unchanged: the bundle
uses /app.js and the data API requires the session token.

The optional D module vibe.webview.chartjs serializes categorical chart
configurations (line, bar, pie, doughnut, radar, polarArea). Scatter, bubble,
mixed datasets and time adapters are not yet part of the typed API.
The demo supports refresh and line/bar switching with chart destruction.
Third-party licenses are served through the authenticated /api/licenses route.
The existing ECharts dashboard remains independent.

Validation: run root dub test with DMD and LDC, build this example and test
the GUI in protected mode, including offline launch and denied unauthenticated
/api/chart. The initial npm resolution is version-pinned but not lockfile-based.
