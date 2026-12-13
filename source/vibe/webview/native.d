module vibe.webview.native;
package int WEBVIEW_HINT_NONE() { return vibe_webview_hint_none(); }
extern(C) nothrow @nogc {
    // Supplied by a C ABI shim compiled against the installed webview header.
    int vibe_webview_hint_none();
    alias Handle = void*;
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
