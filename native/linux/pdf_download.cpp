#define WEBVIEW_HEADER
#define WEBVIEW_STATIC
#include <webview/webview.h>
#include <webkit2/webkit2.h>
#include <gtk/gtk.h>
#include "pdf_download_policy.hpp"

namespace {
const char* policy_key = "vibe-pdf-download-policy";
const char* enabled_key = "vibe-local-pdf-download-enabled";
const char* dialog_key = "vibe-pdf-download-dialog";
struct Policy {
    std::string origin;
    bool enabled;
    WebKitDownload* active = nullptr;
    bool closing = false;
    Policy(std::string value, bool allow) : origin(value), enabled(allow) {}
};

Policy* policy(WebKitWebView* browser) {
    return static_cast<Policy*>(g_object_get_data(G_OBJECT(browser), policy_key));
}
void close_dialog(WebKitDownload* download) {
    auto dialog = static_cast<GtkWidget*>(g_object_get_data(G_OBJECT(download), dialog_key));
    if (dialog) {
        g_object_set_data(G_OBJECT(download), dialog_key, nullptr);
        gtk_widget_destroy(dialog);
    }
}
void dialog_destroyed(GtkWidget* dialog, WebKitDownload* download) {
    if (g_object_get_data(G_OBJECT(download), dialog_key) != dialog) return;
    g_object_set_data(G_OBJECT(download), dialog_key, nullptr);
    webkit_download_cancel(download);
}
void dialog_response(GtkDialog* dialog, gint response, WebKitDownload* download) {
    if (g_object_get_data(G_OBJECT(download), dialog_key) != dialog) return;
    g_object_ref(download);
    gchar* uri = response == GTK_RESPONSE_ACCEPT
        ? gtk_file_chooser_get_uri(GTK_FILE_CHOOSER(dialog)) : nullptr;
    gchar* hostname = nullptr;
    gchar* filename = uri ? g_filename_from_uri(uri, &hostname, nullptr) : nullptr;
    bool valid = filename && !hostname && g_path_is_absolute(filename) &&
                 g_str_has_suffix(filename, ".pdf") &&
                 !g_file_test(filename, G_FILE_TEST_EXISTS) &&
                 !g_file_test(filename, G_FILE_TEST_IS_SYMLINK);
    close_dialog(download);
    if (valid) {
        // Never allow an overwrite, including a file created after selection.
        webkit_download_set_allow_overwrite(download, FALSE);
        webkit_download_set_destination(download, uri);
    } else webkit_download_cancel(download);
    g_free(filename); g_free(hostname); g_free(uri);
    g_object_unref(download);
}
gboolean deny_destination(WebKitDownload* download, gchar*, gpointer) {
    webkit_download_cancel(download);
    return TRUE;
}
gboolean decide_destination(WebKitDownload* download, gchar*, WebKitWebView* browser) {
    auto state = policy(browser);
    auto response = webkit_download_get_response(download);
    if (!state || state->closing || !state->enabled || state->active != download ||
        !response || !vibe_pdf_download::pdf_response(
            webkit_uri_response_get_mime_type(response), webkit_uri_response_get_content_length(response))) {
        webkit_download_cancel(download);
        return TRUE;
    }
    auto top = gtk_widget_get_toplevel(GTK_WIDGET(browser));
    if (!GTK_IS_WINDOW(top) || gtk_widget_in_destruction(top)) {
        webkit_download_cancel(download);
        return TRUE;
    }
    auto dialog = gtk_file_chooser_dialog_new("Save visual PDF copy (new file only)",
        GTK_WINDOW(top), GTK_FILE_CHOOSER_ACTION_SAVE, "_Cancel", GTK_RESPONSE_CANCEL,
        "_Save", GTK_RESPONSE_ACCEPT, nullptr);
    gtk_window_set_modal(GTK_WINDOW(dialog), TRUE);
    gtk_window_set_destroy_with_parent(GTK_WINDOW(dialog), TRUE);
    gtk_file_chooser_set_local_only(GTK_FILE_CHOOSER(dialog), TRUE);
    // Existing files are never eligible, even if the chooser permits selection.
    gtk_file_chooser_set_do_overwrite_confirmation(GTK_FILE_CHOOSER(dialog), FALSE);
    gtk_file_chooser_set_current_name(GTK_FILE_CHOOSER(dialog), "visually-marked-copy.pdf");
    // Ignore the untrusted WebKit suggested filename.
    g_object_set_data(G_OBJECT(download), dialog_key, dialog);
    g_signal_connect_object(dialog, "response", G_CALLBACK(dialog_response), G_OBJECT(download), G_CONNECT_DEFAULT);
    g_signal_connect_object(dialog, "destroy", G_CALLBACK(dialog_destroyed), G_OBJECT(download), G_CONNECT_DEFAULT);
    gtk_widget_show(dialog);
    // WebKitGTK >= 2.40: returning TRUE defers transfer until the native
    // dialog selects a destination or cancels; no default download location.
    return TRUE;
}
void failed(WebKitDownload*, GError* error, WebKitWebView* browser) {
    auto state = policy(browser);
    if (!state || state->closing ||
        (error && g_error_matches(error, WEBKIT_DOWNLOAD_ERROR, WEBKIT_DOWNLOAD_ERROR_CANCELLED_BY_USER))) return;
    auto top = gtk_widget_get_toplevel(GTK_WIDGET(browser));
    if (!GTK_IS_WINDOW(top) || gtk_widget_in_destruction(top)) return;
    auto dialog = gtk_message_dialog_new(GTK_WINDOW(top), GTK_DIALOG_DESTROY_WITH_PARENT,
        GTK_MESSAGE_ERROR, GTK_BUTTONS_CLOSE, "%s", "Unable to save the PDF copy. Choose a new local file.");
    g_signal_connect_swapped(dialog, "response", G_CALLBACK(gtk_widget_destroy), dialog);
    gtk_widget_show(dialog);
}
void received(WebKitDownload* download, guint64, gpointer) {
    if (webkit_download_get_received_data_length(download) > vibe_pdf_download::max_bytes)
        webkit_download_cancel(download);
}
void finished(WebKitDownload* download, WebKitWebView* browser) {
    close_dialog(download);
    auto state = policy(browser);
    if (state && state->active == download) {
        state->active = nullptr;
        g_object_unref(download);
    }
}
void browser_destroyed(WebKitWebView* browser, gpointer) {
    auto state = policy(browser);
    if (!state) return;
    state->closing = true;
    if (auto active = state->active) {
        state->active = nullptr;
        close_dialog(active);
        webkit_download_cancel(active);
        g_object_unref(active);
    }
}
void download_started(WebKitWebContext*, WebKitDownload* download, WebKitWebView* browser) {
    // The WebKit context can be shared: never interfere with other views.
    auto initiator = webkit_download_get_web_view(download);
    if (initiator && initiator != browser) return;
    auto state = policy(browser);
    auto request = webkit_download_get_request(download);
    if (!initiator || !state || state->closing || !state->enabled || state->active || !request ||
        !vibe_pdf_download::local_blob(webkit_uri_request_get_uri(request), state->origin)) {
        g_signal_connect(download, "decide-destination", G_CALLBACK(deny_destination), nullptr);
        webkit_download_cancel(download);
        return;
    }
    state->active = WEBKIT_DOWNLOAD(g_object_ref(download));
    g_signal_connect_object(download, "decide-destination", G_CALLBACK(decide_destination), G_OBJECT(browser), G_CONNECT_DEFAULT);
    g_signal_connect(download, "received-data", G_CALLBACK(received), nullptr);
    g_signal_connect_object(download, "failed", G_CALLBACK(failed), G_OBJECT(browser), G_CONNECT_DEFAULT);
    g_signal_connect_object(download, "finished", G_CALLBACK(finished), G_OBJECT(browser), G_CONNECT_DEFAULT);
}
}

extern "C" int vibe_webview_configure_pdf_downloads(webview_t view, unsigned short port, int enabled) {
    if (!view || !port || (enabled != 0 && enabled != 1)) return -2;
    // The asynchronous native chooser must not fall through to automatic saving.
    if (enabled && webkit_get_major_version() == 2 && webkit_get_minor_version() < 40) return -3;
    auto widget = webview_get_native_handle(view, WEBVIEW_NATIVE_HANDLE_KIND_BROWSER_CONTROLLER);
    if (!widget || !WEBKIT_IS_WEB_VIEW(widget)) return -3;
    auto browser = WEBKIT_WEB_VIEW(widget);
    if (policy(browser)) return -2;
    try {
        auto state = new Policy("http://127.0.0.1:" + std::to_string(port), enabled != 0);
        g_object_set_data_full(G_OBJECT(browser), policy_key, state,
            [](gpointer value) { delete static_cast<Policy*>(value); });
        if (enabled) g_object_set_data(G_OBJECT(browser), enabled_key, GINT_TO_POINTER(1));
        g_signal_connect_object(webkit_web_view_get_context(browser), "download-started",
            G_CALLBACK(download_started), G_OBJECT(browser), G_CONNECT_DEFAULT);
        g_signal_connect(browser, "destroy", G_CALLBACK(browser_destroyed), nullptr);
        return 0;
    } catch (...) { return -1; }
}
