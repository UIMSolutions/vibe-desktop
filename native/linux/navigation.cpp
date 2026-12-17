#define WEBVIEW_HEADER
#define WEBVIEW_STATIC
#include <webview/webview.h>
#include <webkit2/webkit2.h>
#include <string>

static bool allowed(const char* uri, const std::string& origin) {
    if (!uri) return false;
    const std::string value(uri);
    // Exact authority boundary; never allow userinfo or host-prefix matches.
    return value.compare(0, origin.size(), origin) == 0 &&
           value.size() > origin.size() && value[origin.size()] == '/';
}

static gboolean decide(WebKitWebView*, WebKitPolicyDecision* decision,
                       WebKitPolicyDecisionType type, gpointer data) {
    const auto& origin = *static_cast<std::string*>(data);
    if (type == WEBKIT_POLICY_DECISION_TYPE_NEW_WINDOW_ACTION) {
        webkit_policy_decision_ignore(decision);
        return TRUE;
    }
    const char* uri = nullptr;
    if (type == WEBKIT_POLICY_DECISION_TYPE_NAVIGATION_ACTION) {
        auto action = webkit_navigation_policy_decision_get_navigation_action(
            WEBKIT_NAVIGATION_POLICY_DECISION(decision));
        auto request = webkit_navigation_action_get_request(action);
        uri = webkit_uri_request_get_uri(request);
    } else if (type == WEBKIT_POLICY_DECISION_TYPE_RESPONSE) {
        auto request = webkit_response_policy_decision_get_request(
            WEBKIT_RESPONSE_POLICY_DECISION(decision));
        uri = webkit_uri_request_get_uri(request);
    } else {
        webkit_policy_decision_ignore(decision);
        return TRUE;
    }
    if (allowed(uri, origin)) webkit_policy_decision_use(decision);
    else webkit_policy_decision_ignore(decision);
    return TRUE;
}

static WebKitWebView* deny_create(WebKitWebView*, WebKitNavigationAction*, gpointer) {
    return nullptr;
}

extern "C" int vibe_webview_restrict_navigation(webview_t view, unsigned short port) {
    if (!view || !port) return -2;
    auto widget = webview_get_native_handle(view, WEBVIEW_NATIVE_HANDLE_KIND_BROWSER_CONTROLLER);
    if (!widget || !WEBKIT_IS_WEB_VIEW(widget)) return -3;
    auto browser = WEBKIT_WEB_VIEW(widget);
    try {
        auto origin = new std::string("http://127.0.0.1:" + std::to_string(port));
        g_signal_connect_data(browser, "decide-policy", G_CALLBACK(decide), origin,
            [](gpointer p, GClosure*) { delete static_cast<std::string*>(p); },
            G_CONNECT_DEFAULT);
        g_signal_connect(browser, "create", G_CALLBACK(deny_create), nullptr);
        return 0;
    } catch (...) { return -1; }
}

static gboolean camera_permission(WebKitWebView* browser, WebKitPermissionRequest* request, gpointer data) {
    const auto& origin = *static_cast<std::string*>(data);
    if (allowed(webkit_web_view_get_uri(browser), origin) &&
        WEBKIT_IS_USER_MEDIA_PERMISSION_REQUEST(request)) {
        auto media = WEBKIT_USER_MEDIA_PERMISSION_REQUEST(request);
        if (webkit_user_media_permission_is_for_video_device(media) &&
            !webkit_user_media_permission_is_for_audio_device(media)) {
            auto dialog = gtk_message_dialog_new(nullptr, GTK_DIALOG_MODAL,
                GTK_MESSAGE_QUESTION, GTK_BUTTONS_YES_NO, "%s",
                "Allow this local application to use your camera?");
            const auto response = gtk_dialog_run(GTK_DIALOG(dialog));
            gtk_widget_destroy(dialog);
            if (response == GTK_RESPONSE_YES && allowed(webkit_web_view_get_uri(browser), origin)) {
                webkit_permission_request_allow(request);
                return TRUE;
            }
        }
    }
    webkit_permission_request_deny(request);
    return TRUE;
}

extern "C" int vibe_webview_enable_camera(webview_t view, unsigned short port) {
    if (!view || !port) return -2;
    auto widget = webview_get_native_handle(view, WEBVIEW_NATIVE_HANDLE_KIND_BROWSER_CONTROLLER);
    if (!widget || !WEBKIT_IS_WEB_VIEW(widget)) return -3;
    auto browser = WEBKIT_WEB_VIEW(widget);
    try {
        auto origin = new std::string("http://127.0.0.1:" + std::to_string(port));
        webkit_settings_set_enable_media_stream(webkit_web_view_get_settings(browser), TRUE);
        g_signal_connect_data(browser, "permission-request", G_CALLBACK(camera_permission), origin,
            [](gpointer p, GClosure*) { delete static_cast<std::string*>(p); }, G_CONNECT_DEFAULT);
        return 0;
    } catch (...) { return -1; }
}
