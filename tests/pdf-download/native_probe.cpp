// Real native WebKit/GTK download regression; test-only UI automation.
#define WEBVIEW_HEADER
#define WEBVIEW_STATIC
#include <webview/webview.h>
#include <webkit2/webkit2.h>
#include <gtk/gtk.h>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>

extern "C" int vibe_webview_restrict_navigation(webview_t, unsigned short);
extern "C" int vibe_webview_configure_pdf_downloads(webview_t, unsigned short, int);

struct Test {
    webview_t view = nullptr;
    WebKitWebView* browser = nullptr;
    std::string mode, directory, target;
    gint64 started = g_get_monotonic_time(), loaded = 0, clicked = 0, chooser_seen = 0, finished = 0;
    bool configured = false, responded = false, failed = false;
    bool saw_download = false, saw_dialog = false;
    int result = 1;
    void stop(bool ok, const char* message) {
        result = ok ? 0 : 1;
        std::fprintf(stderr, "%s: %s (download=%d dialog=%d response=%d failure=%d)\n",
            mode.c_str(), message, saw_download, saw_dialog, responded, failed);
        webview_terminate(view);
    }
};

static void failed(WebKitDownload*, GError* error, gpointer data) {
    auto& t = *static_cast<Test*>(data);
    t.failed = true;
    std::fprintf(stderr, "Download error domain=%u code=%d\n", error ? error->domain : 0, error ? error->code : 0);
}
static void finished(WebKitDownload*, gpointer data) {
    static_cast<Test*>(data)->finished = g_get_monotonic_time();
}
static void download_started(WebKitWebContext*, WebKitDownload* download, gpointer data) {
    auto& t = *static_cast<Test*>(data);
    t.saw_download = true;
    // Observation only. Connect before the production policy so immediate
    // policy cancellation cannot hide a terminal event from the test.
    g_signal_connect(download, "failed", G_CALLBACK(failed), data);
    g_signal_connect(download, "finished", G_CALLBACK(finished), data);
}
static void load_changed(WebKitWebView*, WebKitLoadEvent event, gpointer data) {
    if (event == WEBKIT_LOAD_FINISHED) static_cast<Test*>(data)->loaded = g_get_monotonic_time();
}
static bool real_click(Test& t) {
    auto widget = GTK_WIDGET(t.browser);
    auto window = gtk_widget_get_window(widget);
    if (!window || !gtk_widget_get_mapped(widget)) return false;
    int x = 0, y = 0;
    gdk_window_get_origin(window, &x, &y);
    x += gtk_widget_get_allocated_width(widget)/2;
    y += gtk_widget_get_allocated_height(widget)/2;
    // A real X11 pointer event provides a genuine user gesture in WebKit.
    const std::string command = "xdotool mousemove " + std::to_string(x) + " " +
        std::to_string(y) + " click 1";
    gint code = 0;
    return g_spawn_command_line_sync(command.c_str(), nullptr, nullptr, &code, nullptr)
        && g_spawn_check_wait_status(code, nullptr);
}

static gboolean tick(gpointer data) {
    auto& t = *static_cast<Test*>(data);
    const auto now = g_get_monotonic_time();
    if (now - t.started > 20 * G_USEC_PER_SEC) {
        t.stop(false, "timeout"); return G_SOURCE_REMOVE;
    }
    if (!t.clicked && t.loaded && now-t.loaded > 800000) {
        if (!real_click(t)) { t.stop(false,"could not click WebKit document"); return G_SOURCE_REMOVE; }
        t.clicked = now;
    }

    auto windows = gtk_window_list_toplevels();
    for (auto item = windows; item; item = item->next) {
        auto widget = GTK_WIDGET(item->data);
        if (!GTK_IS_FILE_CHOOSER_DIALOG(widget) || !gtk_widget_get_visible(widget)) continue;
        t.saw_dialog = true;
        if (t.mode == "disabled" || t.mode == "wrong-mime") {
            g_list_free(windows); t.stop(false,"unexpected native chooser"); return G_SOURCE_REMOVE;
        }
        if (t.responded) continue;
        if (t.mode == "cancel") {
            t.responded = true;
            gtk_dialog_response(GTK_DIALOG(widget), GTK_RESPONSE_CANCEL);
            break;
        }
        if (!t.configured) {
            auto chooser = GTK_FILE_CHOOSER(widget);
            if (!gtk_file_chooser_set_current_folder(chooser, t.directory.c_str())) continue;
            gtk_file_chooser_set_current_name(chooser, "chosen.pdf");
            t.configured = true; t.chooser_seen = now;
        } else if (now - t.chooser_seen >= 700000) {
            // GtkFileChooser may load the destination folder asynchronously.
            auto path = gtk_file_chooser_get_filename(GTK_FILE_CHOOSER(widget));
            const bool correct = path && t.target == path;
            g_free(path);
            if (correct) {
                t.responded = true;
                gtk_dialog_response(GTK_DIALOG(widget), GTK_RESPONSE_ACCEPT);
                break;
            }
        }
    }
    g_list_free(windows);

    if (t.mode == "disabled" || t.mode == "wrong-mime") {
        // A blocked navigation may not create a download at all. The HTTP
        // fixture independently confirms the actual click took place.
        if (t.clicked && now-t.clicked > 3000000) {
            t.stop(!t.saw_dialog && (!t.saw_download || (t.finished && t.failed)), "blocked download");
            return G_SOURCE_REMOVE;
        }
    } else if (t.finished && now-t.finished > 300000) {
        const bool ok = t.saw_download && t.saw_dialog && t.responded &&
            (t.mode == "accept" ? !t.failed : t.failed);
        t.stop(ok, "download finished");
        return G_SOURCE_REMOVE;
    }
    return G_SOURCE_CONTINUE;
}

int main(int argc, char** argv) {
    if (argc != 4) return 2;
    const auto port = static_cast<unsigned short>(std::strtoul(argv[1],nullptr,10));
    Test t;
    t.mode = argv[2]; t.directory = argv[3]; t.target = t.directory + "/chosen.pdf";
    if (!port || (t.mode!="accept" && t.mode!="cancel" && t.mode!="disabled" &&
                  t.mode!="wrong-mime" && t.mode!="existing")) return 2;
    t.view = webview_create(0,nullptr);
    if (!t.view) return 2;
    auto widget = webview_get_native_handle(t.view, WEBVIEW_NATIVE_HANDLE_KIND_BROWSER_CONTROLLER);
    if (!widget || !WEBKIT_IS_WEB_VIEW(widget)) { webview_destroy(t.view); return 2; }
    t.browser = WEBKIT_WEB_VIEW(widget);
    auto context = WEBKIT_WEB_CONTEXT(g_object_ref(webkit_web_view_get_context(t.browser)));
    const auto observer = g_signal_connect(context,"download-started",G_CALLBACK(download_started),&t);
    g_signal_connect(t.browser,"load-changed",G_CALLBACK(load_changed),&t);
    if (vibe_webview_restrict_navigation(t.view,port) ||
        vibe_webview_configure_pdf_downloads(t.view,port,t.mode!="disabled")) {
        g_signal_handler_disconnect(context,observer);
        webview_destroy(t.view); g_object_unref(context); return 2;
    }
    webview_set_title(t.view,"Native PDF test");
    webview_set_size(t.view,640,480,WEBVIEW_HINT_NONE);
    const std::string url = "http://127.0.0.1:" + std::to_string(port) + "/";
    webview_navigate(t.view,url.c_str());
    const auto timer = g_timeout_add(100,tick,&t);
    webview_run(t.view);
    if (g_main_context_find_source_by_id(nullptr,timer)) g_source_remove(timer);
    g_signal_handler_disconnect(context,observer);
    webview_destroy(t.view);
    g_object_unref(context);
    return t.result;
}
