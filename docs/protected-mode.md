# Protected mode (experimental 0.4.0)

DesktopApplication defaults to protected mode. Existing runDesktop calls retain
compatibility mode. Set protectedMode=false only for trusted legacy content.
Protected mode is Linux-only, requires a working /dev/urandom, disables
debugging, native bindings and the GUI configure hook, and rejects WebSocket
upgrades. The local HTTP listener is bound to 127.0.0.1.

The public GET/HEAD paths /, /index.html, /app.js and /style.css must contain
only non-sensitive, side-effect-free content. All other requests need a
per-process 256-bit token in X-Desktop-Token. Mutating requests also require
the exact same Origin. The initial navigation carries the token in a fragment;
use an external script to read and immediately remove it:

    const token = location.hash.slice(1);
    history.replaceState(null, "", location.pathname + location.search);
    const response = await fetch("/api/info", {
        headers: {"X-Desktop-Token": token}
    });

Keep the token in memory; reload requires restarting the app. Do not log it,
persist it, or send it to other origins. Serve only trusted scripts; the
restrictive CSP does not allow inline JavaScript. No user identity or role
authorization is supplied by this mechanism.

Native navigation restrictions, protection from hostile local processes,
response-header override prevention, and end-to-end security tests are still
open. Do not use for sensitive production workloads. The existing GUI test
explicitly selects compatibility mode; policy unit tests run in dub test.
