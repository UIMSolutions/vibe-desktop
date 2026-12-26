module vibe.webview.native;
package enum WEBVIEW_HINT_NONE = 0;
extern(C) nothrow @nogc {
    alias Handle = void*;
    version (linux) {
        int vibe_webview_clipboard_read(char** result);
        int vibe_webview_clipboard_write(const(char)* text, size_t length);
        void vibe_webview_clipboard_free(char* text);
        int vibe_webview_fprintd_verify(uint timeoutMs);
    }
    version (linux) int vibe_webview_restrict_navigation(Handle w, ushort port);
    version (linux) int vibe_webview_configure_pdf_downloads(Handle w, ushort port, int enabled);
    Handle webview_create(int debugMode, void* window);
    int webview_destroy(Handle w);
    int webview_run(Handle w);
    int webview_terminate(Handle w);
    int webview_set_title(Handle w, const(char)* title);
    int webview_set_size(Handle w, int width, int height, int hint);
    int webview_navigate(Handle w, const(char)* url);
    int webview_set_html(Handle w, const(char)* html);
    int webview_eval(Handle w, const(char)* js);
    int webview_dispatch(Handle w, void function(Handle, void*) nothrow callback, void* arg);
    int webview_bind(Handle w, const(char)* name, void function(const(char)*, const(char)*, void*) nothrow callback, void* arg);
    int webview_return(Handle w, const(char)* id, int status, const(char)* result);
}
