module vibe.webview.fprintd;

public import vibe.webview.biometrics;

/// Synchronous fingerprint verification for the current unprivileged Linux user.
/// The mandatory confirmation callback must implement an explicit, trusted
/// local user prompt. Call from worker code, never expose as a JavaScript binding.
/// timeoutMs bounds the scan wait; D-Bus setup and cleanup have separate limits.
IBiometricBackend createFprintdBackend(bool delegate() confirm, uint timeoutMs = 15000) {
    if (confirm is null) throw new Exception("Local biometric confirmation required");
    if (timeoutMs < 1000 || timeoutMs > 60000)
        throw new Exception("Fingerprint timeout must be 1000–60000 ms");
    version (linux) {
        return new FprintdBackend(confirm, timeoutMs);
    } else {
        throw new Exception("fprintd is available on Linux only");
    }
}

version (linux) {
    import vibe.webview.native : vibe_webview_fprintd_verify;

    private final class FprintdBackend : IBiometricBackend {
        private bool delegate() confirm;
        private uint timeoutMs;
        this(bool delegate() confirm, uint timeoutMs) {
            this.confirm = confirm;
            this.timeoutMs = timeoutMs;
        }
        BiometricVerificationResult verify(BiometricModality modality) {
            if (modality != BiometricModality.fingerprint)
                return BiometricVerificationResult(BiometricVerificationStatus.unavailable, modality);
            if (!confirm())
                return BiometricVerificationResult(BiometricVerificationStatus.cancelled, modality);
            return BiometricVerificationResult(mapStatus(vibe_webview_fprintd_verify(timeoutMs)), modality);
        }
    }

    private BiometricVerificationStatus mapStatus(int status) {
        switch (status) {
            case 0: return BiometricVerificationStatus.unavailable;
            case 1: return BiometricVerificationStatus.verified;
            case 2: return BiometricVerificationStatus.rejected;
            case 3: return BiometricVerificationStatus.cancelled;
            default: return BiometricVerificationStatus.failed;
        }
    }

    unittest {
        import std.exception : assertThrown;
        assertThrown(createFprintdBackend(null));
        assertThrown(createFprintdBackend(() => false, 999));
        size_t prompts;
        auto backend = createFprintdBackend(() { ++prompts; return false; });
        auto service = new BiometricVerificationService(
            DesktopCapabilities.grant(DesktopCapability.biometricVerify), backend);
        assert(service.verify(BiometricModality.face).status == BiometricVerificationStatus.unavailable);
        assert(prompts == 0);
        assert(service.verify(BiometricModality.fingerprint).status == BiometricVerificationStatus.cancelled);
        assert(prompts == 1);
        assert(mapStatus(1) == BiometricVerificationStatus.verified);
        foreach (status; [-1, 4, 5, 99])
            assert(mapStatus(status) == BiometricVerificationStatus.failed);
    }
}
