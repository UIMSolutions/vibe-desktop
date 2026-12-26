#define WEBVIEW_HEADER
#define WEBVIEW_STATIC
#include <webview/webview.h>
#include <webkit2/webkit2.h>
#include <string>
#include "pdf_download_policy.hpp"

static bool allowed(const char* uri, const std::string& origin) {
    if (!uri) return false;
    const std::string value(uri);
    // Exact authority boundary; never allow userinfo or host-prefix matches.
    return value.compare(0, origin.size(), origin) == 0 &&
           value.size() > origin.size() && value[origin.size()] == '/';
}

static gboolean decide(WebKitWebView* browser, WebKitPolicyDecision* decision,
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
        if (g_object_get_data(G_OBJECT(browser), "vibe-local-pdf-download-enabled") &&
            webkit_navigation_action_is_user_gesture(action) &&
            vibe_pdf_download::local_blob(uri, origin)) {
            // Download only; never render or navigate to the blob URI.
            webkit_policy_decision_download(decision);
            return TRUE;
        }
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
