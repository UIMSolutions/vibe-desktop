// Exercise the real protocol implementation against a private D-Bus,
// never the host's fingerprint reader or the production system bus.
#include "fprintd.cpp"
#include <chrono>
#include <future>
#include <cstring>

namespace {
constexpr const char *reader = "/net/reactivated/Fprint/Device/0";
constexpr const char *xml = R"XML(
<node>
  <interface name="net.reactivated.Fprint.Manager">
    <method name="GetDefaultDevice"><arg type="o" direction="out"/></method>
  </interface>
  <interface name="net.reactivated.Fprint.Device">
    <method name="Claim"><arg type="s" direction="in"/></method>
    <method name="VerifyStart"><arg type="s" direction="in"/></method>
    <method name="VerifyStop"/>
    <method name="Release"/>
    <signal name="VerifyStatus"><arg type="s"/><arg type="b"/></signal>
  </interface>
</node>
)XML";

enum class Scenario { match, mismatch, unfinished, spoof, unknown, noDevice,
                      noEnrollment, stopFailure, releaseFailure, disconnect };
struct Fixture {
    GTestDBus *test_bus;
    const char *address;
    GDBusConnection *daemon;
    GDBusConnection *impostor;
    GDBusNodeInfo *info;
    guint manager_id;
    guint reader_id;
    Scenario scenario = Scenario::match;
    unsigned claims = 0, starts = 0, stops = 0, releases = 0;

    static GDBusConnection *connect(const char *address) {
        GError *error = nullptr;
        auto connection = g_dbus_connection_new_for_address_sync(address,
            static_cast<GDBusConnectionFlags>(G_DBUS_CONNECTION_FLAGS_AUTHENTICATION_CLIENT |
                                             G_DBUS_CONNECTION_FLAGS_MESSAGE_BUS_CONNECTION),
            nullptr, nullptr, &error);
        g_assert_no_error(error);
        g_assert_nonnull(connection);
        g_dbus_connection_set_exit_on_close(connection, FALSE);
        return connection;
    }

    Fixture() {
        test_bus = g_test_dbus_new(G_TEST_DBUS_NONE);
        g_test_dbus_up(test_bus);
        address = g_test_dbus_get_bus_address(test_bus);
        daemon = connect(address);
        impostor = connect(address);
        GError *error = nullptr;
        auto name_reply = g_dbus_connection_call_sync(daemon, bus, bus_path, bus,
            "RequestName", g_variant_new("(su)", service, 0u),
            G_VARIANT_TYPE("(u)"), G_DBUS_CALL_FLAGS_NONE, rpc_timeout_ms, nullptr, &error);
        g_assert_no_error(error);
        g_assert_nonnull(name_reply);
        guint32 code = 0;
        g_variant_get(name_reply, "(u)", &code);
        g_assert_cmpuint(code, ==, 1);
        g_variant_unref(name_reply);
        info = g_dbus_node_info_new_for_xml(xml, &error);
        g_assert_no_error(error);
        static const GDBusInterfaceVTable vtable = { &Fixture::method, nullptr, nullptr, { nullptr } };
        manager_id = g_dbus_connection_register_object(daemon, manager_path, info->interfaces[0],
            &vtable, this, nullptr, &error);
        g_assert_no_error(error);
        g_assert_cmpuint(manager_id, !=, 0);
        reader_id = g_dbus_connection_register_object(daemon, reader, info->interfaces[1],
            &vtable, this, nullptr, &error);
        g_assert_no_error(error);
        g_assert_cmpuint(reader_id, !=, 0);
    }

    ~Fixture() {
        g_dbus_connection_unregister_object(daemon, manager_id);
        g_dbus_connection_unregister_object(daemon, reader_id);
        g_dbus_node_info_unref(info);
        for (auto connection : {impostor, daemon}) {
            g_dbus_connection_close_sync(connection, nullptr, nullptr);
            g_object_unref(connection);
        }
        g_test_dbus_down(test_bus);
        g_object_unref(test_bus);
    }

    static void signal_status(GDBusConnection *connection, const char *message, gboolean done) {
        GError *error = nullptr;
        const auto ok = g_dbus_connection_emit_signal(connection, nullptr, reader,
            device_iface, "VerifyStatus", g_variant_new("(sb)", message, done), &error);
        g_assert_no_error(error);
        g_assert_true(ok);
    }

    static void method(GDBusConnection *, const gchar *, const gchar *, const gchar *,
                       const gchar *name, GVariant *params, GDBusMethodInvocation *invocation,
                       gpointer data) {
        auto &f = *static_cast<Fixture*>(data);
        auto deny = [&](const char *name) {
            g_dbus_method_invocation_return_dbus_error(invocation, name, "synthetic test error");
        };
        if (!std::strcmp(name, "GetDefaultDevice")) {
            if (f.scenario == Scenario::noDevice) {
                deny("net.reactivated.Fprint.Error.NoSuchDevice");
            } else {
                g_dbus_method_invocation_return_value(invocation, g_variant_new("(o)", reader));
            }
            return;
        }
        if (!std::strcmp(name, "Claim")) {
            const gchar *user = nullptr;
            g_variant_get(params, "(&s)", &user);
            g_assert_cmpstr(user, ==, "");
            ++f.claims;
        } else if (!std::strcmp(name, "VerifyStart")) {
            const gchar *finger = nullptr;
            g_variant_get(params, "(&s)", &finger);
            g_assert_cmpstr(finger, ==, "any");
            ++f.starts;
            if (f.scenario == Scenario::noEnrollment) {
                deny("net.reactivated.Fprint.Error.NoEnrolledPrints");
                return;
            }
            g_dbus_method_invocation_return_value(invocation, g_variant_new("()"));
            switch (f.scenario) {
            case Scenario::mismatch: signal_status(f.daemon, "verify-no-match", TRUE); break;
            case Scenario::unfinished: signal_status(f.daemon, "verify-match", FALSE); break;
            case Scenario::spoof: signal_status(f.impostor, "verify-match", TRUE); break;
            case Scenario::unknown: signal_status(f.daemon, "unexpected-status", TRUE); break;
            case Scenario::disconnect: signal_status(f.daemon, "verify-disconnected", TRUE); break;
            default:
                signal_status(f.daemon, "verify-retry-scan", FALSE);
                signal_status(f.daemon, "verify-match", TRUE);
                break;
            }
            return;
        } else if (!std::strcmp(name, "VerifyStop")) {
            ++f.stops;
            if (f.scenario == Scenario::stopFailure) {
                deny("net.reactivated.Fprint.Error.Internal");
                return;
            }
        } else if (!std::strcmp(name, "Release")) {
            ++f.releases;
            if (f.scenario == Scenario::releaseFailure) {
                deny("net.reactivated.Fprint.Error.Internal");
                return;
            }
        } else {
            g_assert_not_reached();
        }
        g_dbus_method_invocation_return_value(invocation, g_variant_new("()"));
    }

    void check(Scenario next, Status expected, unsigned c, unsigned start,
               unsigned stop, unsigned release) {
        scenario = next;
        claims = starts = stops = releases = 0;
        auto result = std::async(std::launch::async, [&] {
            return verify_at_address(1000, address);
        });
        // The mock object callbacks run on this main context. Bound the
        // test itself independently of the verification timeout.
        const auto deadline = g_get_monotonic_time() + 12000000;
        while (result.wait_for(std::chrono::milliseconds(0)) != std::future_status::ready) {
            g_assert_cmpint(g_get_monotonic_time(), <, deadline);
            if (!g_main_context_iteration(nullptr, FALSE)) g_usleep(1000);
        }
        g_assert_cmpint(result.get(), ==, expected);
        g_assert_cmpuint(claims, ==, c);
        g_assert_cmpuint(starts, ==, start);
        g_assert_cmpuint(stops, ==, stop);
        g_assert_cmpuint(releases, ==, release);
    }
};
}

int main() {
    Fixture f;
    f.check(Scenario::match, verified, 1, 1, 1, 1);
    f.check(Scenario::mismatch, rejected, 1, 1, 1, 1);
    f.check(Scenario::unfinished, cancelled, 1, 1, 1, 1);
    f.check(Scenario::spoof, cancelled, 1, 1, 1, 1);
    f.check(Scenario::unknown, failed, 1, 1, 1, 1);
    f.check(Scenario::noDevice, unavailable, 0, 0, 0, 0);
    f.check(Scenario::noEnrollment, unavailable, 1, 1, 0, 1);
    f.check(Scenario::stopFailure, failed, 1, 1, 1, 1);
    f.check(Scenario::releaseFailure, failed, 1, 1, 1, 1);
    f.check(Scenario::disconnect, unavailable, 1, 1, 0, 0);
    return 0;
}
