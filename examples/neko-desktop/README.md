# Neko Desktop Reference

Linux prototype combining Tabler, protected vibe.d REST, domain validation,
repository ports and a local SQLite adapter. No cloud dependency at runtime.
The database is created in the working directory. Install the pinned Tabler
CSS package once with npm install --ignore-scripts; no CDN is used. Then run
dub run --compiler=ldc2. DUB builds the native Webview archive automatically.
Install libsqlite3-dev in addition to the root README dependencies.
Port 18775 must be free. Unit tests use an in-memory database:
dub test --compiler=ldc2.

This is not a production ERP or a security certification. Database encryption,
multi-user access, backup, migrations beyond initial schema, graceful repository
shutdown integration and sync are not implemented. The repository is owned
by the backend thread; process termination closes its SQLite handle.
Never use sensitive operational data in this example.
