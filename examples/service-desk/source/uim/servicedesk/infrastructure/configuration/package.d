module uim.servicedesk.infrastructure.configuration;

import vibe.webview : DesktopSettings;

/// Embedded defaults (`config/desktop.json`) overridden by VIBE_DESKTOP_* / LANG.
DesktopSettings loadSettings() {
    return DesktopSettings.fromJson(import("desktop.json")).withEnvironment();
}
