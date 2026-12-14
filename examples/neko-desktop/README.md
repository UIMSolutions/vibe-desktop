# Neko Desktop Reference

Linux prototype combining Tabler, protected vibe.d REST, domain validation,
repository ports and a local SQLite adapter. No cloud dependency at runtime.
The database is created in the working directory. Install Node.js/npm for the first build, then run dub run --compiler=ldc2.
The pinned Tabler CSS is prepared automatically and embedded in the binary;
no node_modules directory or CDN is required at runtime. DUB builds the native Webview archive automatically.
Install libsqlite3-dev in addition to the root README dependencies.
Port 18775 must be free. Unit tests use an in-memory database:
dub test --compiler=ldc2.

This is not a production ERP or a security certification. Database encryption,
multi-user access, backup, migrations beyond initial schema, graceful repository
shutdown integration and sync are not implemented. The repository is owned
by the backend thread; process termination closes its SQLite handle.
Never use sensitive operational data in this example.
