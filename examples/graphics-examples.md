# Additional graphics examples

Run from the individual example directories with `dub run --compiler=ldc2` on Linux.

## SVG editor (18779)

Pure browser SVG. Select, drag, add, rename and delete up to 50 steps, connect two steps, and display the current diagram as JSON. Reset restores the sample diagram. No npm dependency or network access at runtime. Edits are in memory; JSON display is not file export or durable persistence. This is a general directed diagram editor, not a BPMN 2.0 implementation.

## Charts dashboard (18780)

Pinned ECharts 5.6.0 and esbuild 0.24.2; Node.js/npm is needed for the initial build, which bundles only the selected ECharts components. DUB embeds the resulting JavaScript and license text. Bar/line switching, monthly drill-down, pie chart, resize and refresh. Fictional transport metrics come from an authenticated local REST endpoint. The license text is also served through a protected endpoint. No external CDN, npm or node_modules at runtime. The build pins direct versions, not the complete transitive dependency graph.

Both examples use the existing protected bootstrap routes and do not weaken CSP. The examples require native Webview/GTK/WebKitGTK dependencies on Linux. CI compiles both and checks JavaScript syntax; interactive rendering, editing and chart behavior still require runtime tests.
