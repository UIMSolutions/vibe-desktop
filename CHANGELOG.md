# Changelog

## 0.5.0 — Linux release candidate (unreleased)

- Localization for English and German: `vibe.desktop.i18n` with `DesktopTranslations`, `DesktopLanguage`, Accept-Language/environment negotiation, plurals and number/date formatting, built on `uim-foundation:i18n`; `.properties`/`.po`/`.mo`/`.json` import via `uim-framework:i18n`.
- `DesktopSettings.language` (JSON key `language`) and `DesktopSettings.withEnvironment()` (`VIBE_DESKTOP_TITLE`, `VIBE_DESKTOP_PORT`, `VIBE_DESKTOP_LANGUAGE`/`LANG`); protected-mode denial text is localized.
- New bilingual examples: `inventory-clean-architecture` (clean hexagonal reference with Tabler, Diet, REST, CLI and filesystem repository), `i18n-basics` and `service-desk`.
- Architecture documentation: `uml.md`, `NAFv4.md`, `docs/i18n.md`; README restructured.
- Replaced deprecated `HTTPServerRequest.path` with `requestPath`.
- DesktopApplication settings and backend-thread router factory.
- Synchronous and bounded asynchronous native bridge for trusted content.
- Protected loopback HTTP mode with session token, Host/Origin checks, CSP and native navigation restrictions.
- Explicit desktop capabilities, GTK clipboard adapter and manual GUI dispatcher.
- Automatic DUB native static archive build using Webview 0.12.0, guarded GTK sizing patch, cache and symbol verification.
- DMD and LDC Linux CI, downstream DUB builds, 14 example packages, Neko domain and SQLite tests and native GUI integration tests.
- Corrected WebSocket callback and reference application REST handler signatures.

### Compatibility

Linux host architecture builds with GTK3 and WebKitGTK 4.1 development dependencies. vibe.d >= 0.10.7 is the declared dependency; CI verifies the resolved dependency set, not every possible newer release. No custom system libwebview installation is required on Linux.

### Known limitations

Windows/macOS unverified; no automatic GUI dispatcher scheduling or futures; no authenticated WebSocket upgrades in protected mode; no bounded backend shutdown or production security certification. The 14 example programs are compile-tested; individual interactive workflows are not all runtime-tested. Local example data is unencrypted.

### Release gate

CI run 190 passed on the code merged through PR 14. Verify CI on the final main commit after merging release preparation, then create the version tag and release. Registry publication is a separate step.
