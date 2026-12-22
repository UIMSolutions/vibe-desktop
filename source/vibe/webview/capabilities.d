module vibe.webview.capabilities;

/// Native operations are independently granted; never infer write from read.
enum DesktopCapability : uint {
    clipboardRead = 1u << 0,
    clipboardWrite = 1u << 1,
    openFileDialog = 1u << 2,
    saveFileDialog = 1u << 3,
    notification = 1u << 4,
    windowControl = 1u << 5,
    biometricVerify = 1u << 6
}

final class CapabilityDenied : Exception {
    this() { super("Desktop capability denied"); }
}

/// Immutable-after-construction policy, owned by trusted D application code.
struct DesktopCapabilities {
    private uint mask;
    private enum uint knownMask = (1u << 7) - 1;

    static DesktopCapabilities grant(DesktopCapability[] values...) {
        DesktopCapabilities result;
        foreach (value; values) {
            if (!valid(value)) throw new Exception("Unknown desktop capability");
            result.mask |= cast(uint) value;
        }
        return result;
    }

    private static bool valid(DesktopCapability value) {
        auto bit = cast(uint) value;
        return bit != 0 && (bit & (bit - 1)) == 0 &&
            (bit & knownMask) == bit;
    }

    bool allows(DesktopCapability value) const {
        return valid(value) && (mask & cast(uint) value) != 0;
    }

    void require(DesktopCapability value) const {
        if (!allows(value)) throw new CapabilityDenied;
    }
}

unittest {
    import std.exception : assertThrown;
    DesktopCapabilities empty;
    assert(!empty.allows(DesktopCapability.clipboardRead));
    assertThrown!CapabilityDenied(empty.require(DesktopCapability.clipboardRead));
    auto policy = DesktopCapabilities.grant(
        DesktopCapability.clipboardWrite, DesktopCapability.notification);
    assert(policy.allows(DesktopCapability.clipboardWrite));
    assert(policy.allows(DesktopCapability.notification));
    assert(!policy.allows(DesktopCapability.clipboardRead));
    assert(!policy.allows(cast(DesktopCapability) 0));
    assert(!policy.allows(cast(DesktopCapability) 3));
    assert(!policy.allows(cast(DesktopCapability) 0x80000000u));
    assertThrown(DesktopCapabilities.grant(cast(DesktopCapability) 3));
    policy.require(DesktopCapability.clipboardWrite);
}
