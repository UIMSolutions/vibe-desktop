module vibe.webview.biometrics;

public import vibe.webview.capabilities;

/// No biometric samples, templates or identification scores cross this API.
enum BiometricModality { unspecified, fingerprint, face }
enum BiometricVerificationStatus { unavailable, verified, rejected, cancelled, failed }

struct BiometricVerificationResult {
    BiometricVerificationStatus status;
    BiometricModality modality;
    bool verified() const {
        return status == BiometricVerificationStatus.verified &&
            (modality == BiometricModality.fingerprint || modality == BiometricModality.face);
    }
}

/// Trusted platform adapter. Prompt locally and report a verified result only
/// if the requested biometric modality actually verified an enrolled local user.
/// Generic PIN/UV success without modality evidence MUST NOT be reported as biometric success.
interface IBiometricBackend {
    BiometricVerificationResult verify(BiometricModality modality);
}

/// Local biometric check, not an application login or signature authorization.
/// Call only from trusted D code; there is deliberately no JavaScript bridge.
final class BiometricVerificationService {
    private DesktopCapabilities policy;
    private IBiometricBackend backend;

    this(DesktopCapabilities policy, IBiometricBackend backend = null) {
        this.policy = policy;
        this.backend = backend;
    }

    BiometricVerificationResult verify(BiometricModality modality) {
        policy.require(DesktopCapability.biometricVerify);
        if (modality != BiometricModality.fingerprint && modality != BiometricModality.face)
            throw new Exception("Explicit biometric modality required");
        if (backend is null)
            return BiometricVerificationResult(BiometricVerificationStatus.unavailable, modality);
        try {
            auto result = backend.verify(modality);
            switch (result.status) {
                case BiometricVerificationStatus.verified:
                    if (result.modality == modality) return result;
                    break;
                case BiometricVerificationStatus.unavailable:
                case BiometricVerificationStatus.rejected:
                case BiometricVerificationStatus.cancelled:
                case BiometricVerificationStatus.failed:
                    return BiometricVerificationResult(result.status, modality);
                default: break;
            }
        } catch (Exception) {
            // Do not expose platform diagnostics or biometric information to callers.
        }
        return BiometricVerificationResult(BiometricVerificationStatus.failed, modality);
    }
}

unittest {
    import std.exception : assertThrown;
    static final class Fake : IBiometricBackend {
        size_t calls;
        BiometricVerificationResult result;
        bool fail;
        BiometricVerificationResult verify(BiometricModality modality) {
            ++calls;
            if (fail) throw new Exception("platform diagnostic");
            return result;
        }
    }
    auto backend = new Fake;
    auto denied = new BiometricVerificationService(DesktopCapabilities.init, backend);
    assertThrown!CapabilityDenied(denied.verify(BiometricModality.fingerprint));
    assert(backend.calls == 0);
    auto policy = DesktopCapabilities.grant(DesktopCapability.biometricVerify);
    auto absent = new BiometricVerificationService(policy);
    assert(absent.verify(BiometricModality.face).status == BiometricVerificationStatus.unavailable);
    auto service = new BiometricVerificationService(policy, backend);
    backend.result = BiometricVerificationResult(BiometricVerificationStatus.verified, BiometricModality.fingerprint);
    assert(service.verify(BiometricModality.fingerprint).verified());
    assert(!service.verify(BiometricModality.face).verified());
    backend.result.modality = BiometricModality.unspecified;
    assert(!service.verify(BiometricModality.fingerprint).verified());
    backend.result.status = BiometricVerificationStatus.cancelled;
    assert(service.verify(BiometricModality.face).status == BiometricVerificationStatus.cancelled);
    backend.fail = true;
    assert(service.verify(BiometricModality.face).status == BiometricVerificationStatus.failed);
    assertThrown(service.verify(BiometricModality.unspecified));
}
