// fprintd system-bus integration; no biometric data crosses this C ABI.
#include "fprintd_status.hpp"
#include <gio/gio.h>
#include <unistd.h>

namespace {
using namespace vibe_fprintd;
constexpr const char *service = "net.reactivated.Fprint";
constexpr const char *manager = "net.reactivated.Fprint.Manager";
constexpr const char *manager_path = "/net/reactivated/Fprint/Manager";
constexpr const char *device_iface = "net.reactivated.Fprint.Device";
constexpr const char *bus = "org.freedesktop.DBus";
constexpr const char *bus_path = "/org/freedesktop/DBus";
constexpr int rpc_timeout_ms = 3000;

struct Session {
    GMainContext *context = nullptr;
    GDBusConnection *connection = nullptr;
    gchar *owner = nullptr;
    gchar *device = nullptr;
    guint subscription = 0;
    bool claimed = false;
    bool started = false;
    Status result = pending;

    Session() {
        context = g_main_context_new();
        g_main_context_push_thread_default(context);
    }
    Session(const Session&) = delete;
    Session& operator=(const Session&) = delete;
    ~Session() {
        if (subscription) g_dbus_connection_signal_unsubscribe(connection, subscription);
        // Closing our private bus connection also drops the claim if an RPC failed.
        if (connection) {
            g_dbus_connection_close_sync(connection, nullptr, nullptr);
            g_object_unref(connection);
        }
        g_free(device);
        g_free(owner);
        g_main_context_pop_thread_default(context);
        g_main_context_unref(context);
    }

    GVariant *call(const char *destination, const char *path, const char *iface,
                   const char *method, GVariant *parameters, const GVariantType *reply,
                   GError **error = nullptr) const {
        return g_dbus_connection_call_sync(connection, destination, path, iface,
            method, parameters, reply, G_DBUS_CALL_FLAGS_NONE,
            rpc_timeout_ms, nullptr, error);
    }

    bool device_call(const char *method, GVariant *parameters = nullptr,
                     GError **error = nullptr) const {
        auto r = call(owner, device, device_iface, method, parameters, G_VARIANT_TYPE_UNIT, error);
        if (!r) return false;
        g_variant_unref(r);
        return true;
    }

    bool cleanup() {
        if (subscription) {
            g_dbus_connection_signal_unsubscribe(connection, subscription);
            subscription = 0;
        }
        // fprintd explicitly says not to reuse a disconnected device.
        if (result == disconnected) return false;
        bool ok = true;
        if (started) { ok = device_call("VerifyStop") && ok; started = false; }
        if (claimed) { ok = device_call("Release") && ok; claimed = false; }
        return ok;
    }

    static void signal(GDBusConnection *, const gchar *sender, const gchar *path,
                       const gchar *iface, const gchar *name, GVariant *params, gpointer data) {
        auto &s = *static_cast<Session*>(data);
        if (s.result != pending || g_strcmp0(sender, s.owner) ||
            g_strcmp0(path, s.device) || g_strcmp0(iface, device_iface) ||
            g_strcmp0(name, "VerifyStatus") ||
            !g_variant_is_of_type(params, G_VARIANT_TYPE("(sb)"))) return;
        const gchar *message = nullptr;
        gboolean done = FALSE;
        g_variant_get(params, "(&sb)", &message, &done);
        s.result = classify(message, done);
    }
};

Status error_status(GError *error) {
    if (!error) return failed;
    gchar *name = g_dbus_error_get_remote_error(error);
    const bool absent = g_strcmp0(name, "net.reactivated.Fprint.Error.NoSuchDevice") == 0 ||
                        g_strcmp0(name, "net.reactivated.Fprint.Error.NoEnrolledPrints") == 0 ||
                        g_strcmp0(name, "org.freedesktop.DBus.Error.ServiceUnknown") == 0;
    g_free(name);
    g_error_free(error);
    return absent ? unavailable : failed;
}

// Internal entry point also used by the private-bus integration test.
Status verify_at_address(unsigned timeout_ms, const char *address) {
    if (timeout_ms < 1000 || timeout_ms > 60000) return failed;
    Session s;
    s.connection = g_dbus_connection_new_for_address_sync(
        address,
        static_cast<GDBusConnectionFlags>(G_DBUS_CONNECTION_FLAGS_AUTHENTICATION_CLIENT |
                                         G_DBUS_CONNECTION_FLAGS_MESSAGE_BUS_CONNECTION),
        nullptr, nullptr, nullptr);
    if (!s.connection) return unavailable;
    g_dbus_connection_set_exit_on_close(s.connection, FALSE);

    auto owner_reply = s.call(bus, bus_path, bus, "GetNameOwner",
        g_variant_new("(s)", service), G_VARIANT_TYPE("(s)"));
    if (!owner_reply) {
        auto activated = s.call(bus, bus_path, bus, "StartServiceByName",
            g_variant_new("(su)", service, 0u), G_VARIANT_TYPE("(u)"));
        if (!activated) return unavailable;
        g_variant_unref(activated);
        owner_reply = s.call(bus, bus_path, bus, "GetNameOwner",
            g_variant_new("(s)", service), G_VARIANT_TYPE("(s)"));
    }
    if (!owner_reply) return unavailable;
    g_variant_get(owner_reply, "(s)", &s.owner);
    g_variant_unref(owner_reply);
    if (!g_dbus_is_unique_name(s.owner)) return failed;

    // Pin method calls and signal sender to one unique service owner.
    GError *error = nullptr;
    auto dev = s.call(s.owner, manager_path, manager, "GetDefaultDevice",
                      nullptr, G_VARIANT_TYPE("(o)"), &error);
    if (!dev) return error_status(error);
    g_variant_get(dev, "(o)", &s.device);
    g_variant_unref(dev);

    error = nullptr;
    if (!s.device_call("Claim", g_variant_new("(s)", ""), &error))
        return error_status(error);
    s.claimed = true;
    s.subscription = g_dbus_connection_signal_subscribe(s.connection, s.owner,
        device_iface, "VerifyStatus", s.device, nullptr, G_DBUS_SIGNAL_FLAGS_NONE,
        &Session::signal, &s, nullptr);
    if (!s.subscription) { s.cleanup(); return failed; }

    error = nullptr;
    if (!s.device_call("VerifyStart", g_variant_new("(s)", "any"), &error)) {
        auto status = error_status(error);
        s.cleanup();
        return status;
    }
    s.started = true;
    const auto deadline = g_get_monotonic_time() + static_cast<gint64>(timeout_ms) * 1000;
    while (s.result == pending && g_get_monotonic_time() < deadline) {
        if (g_dbus_connection_is_closed(s.connection)) { s.result = failed; break; }
        if (!g_main_context_iteration(s.context, FALSE)) g_usleep(10000);
    }
    if (s.result == pending) s.result = cancelled;
    const Status result = s.result == disconnected ? unavailable : s.result;
    // A positive result is returned only after expected cleanup succeeds.
    const bool clean = s.cleanup();
    return result == verified && !clean ? failed : result;
}

Status verify(unsigned timeout_ms) {
    // Refuse privileged or setuid processes; never accept an arbitrary username
    // or a caller-supplied DBUS_SYSTEM_BUS_ADDRESS override.
    if (getuid() == 0 || geteuid() != getuid()) return failed;
    return verify_at_address(timeout_ms, "unix:path=/run/dbus/system_bus_socket");
}
}

extern "C" int vibe_webview_fprintd_verify(unsigned timeout_ms) noexcept {
    try { return verify(timeout_ms); }
    catch (...) { return vibe_fprintd::failed; }
}
