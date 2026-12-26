module uim.inventory.infrastructure.logging;

import vibe.core.log : logInfo, logWarn, logError;

/// Thin technical logging facade so that the core never imports vibe.d.
struct AppLogger {
    string component;

    void info(string message) const { logInfo("[%s] %s", component, message); }
    void warn(string message) const { logWarn("[%s] %s", component, message); }
    void error(string message) const { logError("[%s] %s", component, message); }
}
