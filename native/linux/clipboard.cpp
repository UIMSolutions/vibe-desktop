#include <gtk/gtk.h>
#include <climits>
#include <cstring>

extern "C" int vibe_webview_clipboard_read(char** result) {
    if (!result) return -2;
    *result = nullptr;
    auto display = gdk_display_get_default();
    if (!display) return -3;
    auto clipboard = gtk_clipboard_get_for_display(display, GDK_SELECTION_CLIPBOARD);
    if (!clipboard) return -3;
    *result = gtk_clipboard_wait_for_text(clipboard);
    return 0;
}

extern "C" int vibe_webview_clipboard_write(const char* text, size_t length) {
    if (!text || length > INT_MAX || std::memchr(text, 0, length) ||
        !g_utf8_validate(text, static_cast<gssize>(length), nullptr)) return -2;
    auto display = gdk_display_get_default();
    if (!display) return -3;
    auto clipboard = gtk_clipboard_get_for_display(display, GDK_SELECTION_CLIPBOARD);
    if (!clipboard) return -3;
    gtk_clipboard_set_text(clipboard, text, static_cast<int>(length));
    return 0;
}

extern "C" void vibe_webview_clipboard_free(char* text) {
    g_free(text);
}
