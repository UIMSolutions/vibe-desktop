module vibe.webview.biometricapproval;

public import vibe.webview.biometrics;
import core.time : Duration, MonoTime, dur;

/// An application-defined operation snapshot. Identifiers must be opaque,
/// non-secret references; the digest identifies the exact canonical payload.
struct BiometricApprovalRequest {
    string sessionId;
    string accountId;
    string operationId;
    string action;
    string resourceId;
    string payloadSha256;

    void validate() const {
        foreach (value; [sessionId, accountId, operationId, action, resourceId]) {
            if (value.length == 0 || value.length > 256)
                throw new Exception("Invalid approval reference");
            foreach (c; value)
                if (c <= 0x20 || c == 0x7f)
                    throw new Exception("Invalid approval reference");
        }
        if (payloadSha256.length != 64)
            throw new Exception("Expected SHA-256 payload digest");
        foreach (c; payloadSha256)
            if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')))
                throw new Exception("Expected lowercase SHA-256 payload digest");
    }
}

/// Only committed means the application callback reported an atomic commit.
/// No reusable biometric proof or authorization token is returned.
enum BiometricApprovalStatus {
    denied, declined, unavailable, rejected, cancelled, failed, expired,
    notCommitted, committed
}

/// Each callback receives a copy of the exact request, not a mutable reference.
alias BiometricApprovalCheck = bool delegate(BiometricApprovalRequest);

/// Trusted D application code only, called synchronously on a suitable worker.
/// isCurrentAndAuthorized must check the active session, account-to-local-user
/// mapping, operation identity, exact payload digest, and business authorization.
/// confirm must display the exact action in trusted UI and obtain explicit consent.
/// commitIfCurrent must atomically recheck all those conditions, consume the
/// operation ID once, and apply the exact payload. Return false without committing.
/// Exceptions propagate, including indeterminate commit outcomes; do not retry
/// those unless the application's transaction store confirms they did not commit.
BiometricApprovalStatus approveBiometricOperation(
    BiometricVerificationService service,
    BiometricApprovalRequest request,
    BiometricModality modality,
    BiometricApprovalCheck isCurrentAndAuthorized,
    BiometricApprovalCheck confirm,
    BiometricApprovalCheck commitIfCurrent,
    Duration maxAge = dur!"seconds"(60))
{
    request.validate();
    if (service is null || isCurrentAndAuthorized is null ||
        confirm is null || commitIfCurrent is null)
        throw new Exception("Approval requires trusted callbacks and verification");
    if (modality != BiometricModality.fingerprint && modality != BiometricModality.face)
        throw new Exception("Explicit biometric modality required");
    if (maxAge <= dur!"msecs"(0) || maxAge > dur!"seconds"(120))
        throw new Exception("Invalid approval lifetime");

    auto started = MonoTime.currTime;
    bool expired() { return MonoTime.currTime - started >= maxAge; }

    if (!isCurrentAndAuthorized(request)) return BiometricApprovalStatus.denied;
    if (expired()) return BiometricApprovalStatus.expired;
    if (!confirm(request)) return BiometricApprovalStatus.declined;
    if (expired()) return BiometricApprovalStatus.expired;
    if (!isCurrentAndAuthorized(request)) return BiometricApprovalStatus.denied;
    if (expired()) return BiometricApprovalStatus.expired;

    auto verification = service.verify(modality);
    if (expired()) return BiometricApprovalStatus.expired;
    switch (verification.status) {
        case BiometricVerificationStatus.unavailable: return BiometricApprovalStatus.unavailable;
        case BiometricVerificationStatus.rejected: return BiometricApprovalStatus.rejected;
        case BiometricVerificationStatus.cancelled: return BiometricApprovalStatus.cancelled;
        case BiometricVerificationStatus.failed: return BiometricApprovalStatus.failed;
        case BiometricVerificationStatus.verified:
            if (!verification.verified() || verification.modality != modality)
                return BiometricApprovalStatus.failed;
            break;
        default: return BiometricApprovalStatus.failed;
    }

    if (!isCurrentAndAuthorized(request)) return BiometricApprovalStatus.denied;
    if (expired()) return BiometricApprovalStatus.expired;
    // The callback owns the atomic check-and-commit; this final precheck alone
    // cannot prevent races in external session or transaction stores.
    return commitIfCurrent(request) ? BiometricApprovalStatus.committed :
        BiometricApprovalStatus.notCommitted;
}

unittest {
    import std.exception : assertThrown;
    import core.thread : Thread;

    static final class Fake : IBiometricBackend {
        size_t calls;
        BiometricVerificationResult result =
            BiometricVerificationResult(BiometricVerificationStatus.verified, BiometricModality.fingerprint);
        void delegate() onVerify;
        BiometricVerificationResult verify(BiometricModality modality) {
            ++calls;
            if (onVerify !is null) onVerify();
            return result;
        }
    }

    alias Status = BiometricApprovalStatus;
    auto backend = new Fake;
    auto service = new BiometricVerificationService(
        DesktopCapabilities.grant(DesktopCapability.biometricVerify), backend);
    auto request = BiometricApprovalRequest("session-1", "account-1", "operation-1",
        "release", "document-1", "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa");
    bool allowed = true, consent = true, consumed = false;
    size_t commits, checks, confirmations;
    bool check(BiometricApprovalRequest snapshot) {
        assert(snapshot == request);
        ++checks;
        return allowed && !consumed;
    }
    bool confirm(BiometricApprovalRequest snapshot) {
        assert(snapshot == request);
        ++confirmations;
        // A callback cannot modify the operation snapshot used by other callbacks.
        snapshot.operationId = "other";
        return consent;
    }
    bool commit(BiometricApprovalRequest snapshot) {
        assert(snapshot == request);
        ++commits;
        if (!allowed || consumed) return false;
        consumed = true;
        return true;
    }
    Status run(Duration age = dur!"seconds"(60)) {
        return approveBiometricOperation(service, request, BiometricModality.fingerprint,
            &check, &confirm, &commit, age);
    }

    allowed = false;
    assert(run() == Status.denied);
    assert(backend.calls == 0 && confirmations == 0 && commits == 0);
    allowed = true; consent = false;
    assert(run() == Status.declined);
    assert(backend.calls == 0 && commits == 0);
    consent = true;
    foreach (failure; [BiometricVerificationStatus.unavailable, BiometricVerificationStatus.rejected,
                       BiometricVerificationStatus.cancelled, BiometricVerificationStatus.failed]) {
        backend.result.status = failure;
        assert(run() != Status.committed);
        assert(commits == 0);
    }
    backend.result.status = BiometricVerificationStatus.verified;
    backend.result.modality = BiometricModality.face;
    assert(run() == Status.failed && commits == 0);
    backend.result.modality = BiometricModality.fingerprint;
    backend.onVerify = () { allowed = false; };
    assert(run() == Status.denied && commits == 0);
    allowed = true;
    backend.onVerify = () { Thread.sleep(dur!"msecs"(20)); };
    assert(run(dur!"msecs"(1)) == Status.expired && commits == 0);
    backend.onVerify = null;
    assert(run() == Status.committed && commits == 1);
    assert(run() == Status.denied && commits == 1);

    // Even after the last precheck, the transaction's atomic guard can refuse.
    consumed = false;
    assert(approveBiometricOperation(service, request, BiometricModality.fingerprint,
        &check, &confirm, (BiometricApprovalRequest _) { return false; }) == Status.notCommitted);
    assertThrown(approveBiometricOperation(service, request, BiometricModality.fingerprint,
        &check, &confirm, delegate bool(BiometricApprovalRequest _) { throw new Exception("unknown commit outcome"); }));
    auto invalid = request;
    invalid.payloadSha256 = "wrong";
    assertThrown(approveBiometricOperation(service, invalid, BiometricModality.fingerprint,
        &check, &confirm, &commit));
}
