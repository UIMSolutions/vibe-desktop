# Offline Chart.js dashboard

Linux: install Node.js/npm and the native dependencies from the root README.
Run `dub run --compiler=ldc2` in this directory. The first build resolves
npm assets; subsequent builds reuse cached assets. The executable embeds
Chart.js 4.4.9 and Tabler 1.0.0 without a runtime CDN or Node dependency.

The D modules vibe.webview.chartjs and vibe.webview.chartwidgets provide
categorical, scatter, bubble and mixed line/bar configurations, chart canvases,
Tabler cards and a dashboard model. Titles are HTML-escaped, identifiers
validated and duplicate IDs rejected. The example demonstrates four charts,
sparkline styling, manual and opt-in polling refresh, and theme switching.
Polling uses sample data; it is not a streaming transport.

The protected-mode CSP and session token policy are unchanged. The bundle
uses /app.js and the data API requires the session token. Third-party licenses
are served through authenticated /api/licenses. ECharts remains independent.
The initial npm resolution is version-pinned but not lockfile-based.

The delivery card uses the fluent barChart builder with horizontal, stacked
bars and axis titles. Preview CSV calls the authenticated /api/chart.csv route
and displays the returned data in a read-only text area for manual copying.
No native filesystem access or download permission is needed.
