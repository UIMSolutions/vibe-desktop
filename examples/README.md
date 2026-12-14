# Desktop examples

All examples are independent DUB packages. Use LDC and the custom Linux
libwebview.so built with the upstream GTK sizing fix, navigation.cpp and
clipboard.cpp (see the repository CI workflow). Set LIBRARY_PATH and
LD_LIBRARY_PATH to the directory containing that library if needed.

| Example | Demonstrates | Security mode |
| --- | --- | --- |
| hello | REST, synchronous and asynchronous native bridge | Compatibility |
| standalone | Calculator with native D arithmetic, no HTTP server | Trusted local HTML |
| protected-rest | Product catalog, session token, rejected unauthenticated API call | Protected |
| clipboard | Native GTK clipboard read/write with explicit capabilities | Trusted local HTML |
| dispatcher | Worker enqueue and manual GUI-thread pumping | Trusted local HTML |

Run from the repository root, for example:

    cd examples/protected-rest
    dub run --compiler=ldc2

The protected example uses port 18768, the hello example 18765. Only the
protected example uses the HTTP security middleware and native navigation
guard. The other native bridge examples must never load untrusted content
or navigate to remote pages. The dispatcher example is intentionally manual:
automatic event-loop scheduling and async result futures are not implemented.
The clipboard example is Linux-specific; it reads/writes the actual desktop
clipboard. The examples use in-memory demonstration data, not a database.
The protected token lives only in memory after removing the URL fragment;
restart the application after a page reload.

CI compiles all packages. Separate GUI integration tests exercise the
underlying features; the interactive examples themselves require manual
runtime testing.
