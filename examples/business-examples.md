# Business desktop examples

Run from the individual example directory with `dub run --compiler=ldc2`.
Linux native Webview integration is built automatically by DUB; see the root README.

| Example | Functionality | Mode |
| --- | --- | --- |
| tabler-dashboard | Local Tabler CSS and authenticated metrics API | Protected |
| product-management | In-memory create, list, update, delete | Protected |
| sqlite-notes | Local SQLite persistence, parameterized UPDATE | Trusted embedded HTML |
| offline-application | Local text draft, no HTTP server | Trusted embedded HTML |
| websocket-monitor | One-message WebSocket echo | Compatibility, development only |
| master-detail | Product list and selected record | Trusted embedded HTML |
| transport-management | Simulated three-state business workflow | Protected |
| hexagonal-application | Domain, application service, repository port and memory adapter | Protected |

For Tabler examples, install Node.js/npm for the first build. DUB automatically
prepares the pinned MIT-licensed Tabler 1.0.0 CSS and embeds it in the executable.
No manual npm install, node_modules directory or CDN is required at runtime.
The first build needs internet access; cached assets can be reused offline.
For SQLite install libsqlite3-dev on Debian/Ubuntu. The example creates
notes.sqlite3 in the working directory. The offline example writes workspace.txt.
Neither file is encrypted. Do not enter sensitive data into these prototypes.

Protected examples use the current session token and separate local CSS/JS
resources. Restart them after page reload. Ports 18770–18774 must be free.
WebSocket upgrades are deliberately unavailable in protected mode. The monitor
has no authenticated upgrade and is for local development only.
Never navigate trusted embedded native bridge examples to untrusted content.

CI builds all eight packages; interactive runtime and persistence checks are
not yet automated for these examples.
