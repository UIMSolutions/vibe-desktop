module vibe.desktop;

/// Public desktop API. The legacy namespace remains the implementation owner.
public import vibe.webview;

unittest {
    import legacy = vibe.webview;
    static assert(is(DesktopSettings == legacy.DesktopSettings));
    static assert(is(DesktopApplication == legacy.DesktopApplication));
    auto settings = DesktopSettings.init;
    settings.validate();
}
