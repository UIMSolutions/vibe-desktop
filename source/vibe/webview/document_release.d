module vibe.webview.document_release;

public import vibe.webview.biometricapproval;
public import vibe.webview.document_signature : DocumentMarkRecord;
import vibe.webview.document_signature : documentSha256Hex;
import core.time : Duration, dur;

/// Declared copy method, not proof of how the PDF was generated.
enum DocumentReleaseCopyKind { unspecified, imageOnlyPdf, vectorPdf }

/// Digest-only snapshot of the exact source, handwritten-mark JSON bytes,
/// and proposed output PDF. No document, coordinates, or biometric proof
/// are retained by the manifest. Not an electronic signature.
struct DocumentReleaseManifest {
    enum maxSourceBytes = 50 * 1024 * 1024;
    enum maxCopyBytes = 64 * 1024 * 1024;
    private string sourceDigest, markDigest, copyDigest;
    private DocumentReleaseCopyKind kind_;

    string sourceSha256() const { return sourceDigest; }
    string markRecordSha256() const { return markDigest; }
    string copySha256() const { return copyDigest; }
    DocumentReleaseCopyKind copyKind() const { return kind_; }

    private static bool isDigest(string value) {
        if (value.length != 64) return false;
        foreach (c; value)
            if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f'))) return false;
        return true;
    }

    private static string kindText(DocumentReleaseCopyKind kind) {
        switch (kind) {
            case DocumentReleaseCopyKind.imageOnlyPdf: return "image-only-pdf";
            case DocumentReleaseCopyKind.vectorPdf: return "vector-pdf";
            default: throw new Exception("Explicit document copy method required");
        }
    }

    // Only a lightweight envelope check; NOT PDF validation or sanitization.
    private static bool pdfEnvelope(immutable(ubyte)[] bytes, size_t limit) {
        return bytes.length >= 5 && bytes.length <= limit &&
            bytes[0] == '%' && bytes[1] == 'P' && bytes[2] == 'D' &&
            bytes[3] == 'F' && bytes[4] == '-';
    }

    void validate() const {
        kindText(kind_);
        if (!isDigest(sourceDigest) || !isDigest(markDigest) ||
            !isDigest(copyDigest) || sourceDigest == copyDigest)
            throw new Exception("Invalid document release manifest");
    }

    /// Use immutable byte snapshots loaded by trusted application code.
    /// Mark JSON must match the source, and the proposed copy must differ.
    /// The caller must review the exact output and validate actual PDF contents.
    static DocumentReleaseManifest fromArtifacts(immutable(ubyte)[] source,
        string markJson, immutable(ubyte)[] copy, DocumentReleaseCopyKind kind)
    {
        kindText(kind);
        if (!pdfEnvelope(source, maxSourceBytes) || !pdfEnvelope(copy, maxCopyBytes))
            throw new Exception("Invalid or oversized PDF envelope");
        auto mark = DocumentMarkRecord.fromJson(markJson);
        DocumentReleaseManifest result;
        result.sourceDigest = documentSha256Hex(source);
        if (mark.documentSha256 != result.sourceDigest)
            throw new Exception("Mark record does not match source PDF");
        result.markDigest = documentSha256Hex(cast(const(ubyte)[]) markJson);
        result.copyDigest = documentSha256Hex(copy);
        result.kind_ = kind;
        result.validate();
        return result;
    }

    /// Recheck the exact selected artifact bytes, including whitespace in the
    /// mark JSON. The application must do this inside its atomic release step
    /// (or bind to an immutable content-addressed store with equivalent guarantees).
    bool matchesArtifacts(immutable(ubyte)[] source, string markJson,
                          immutable(ubyte)[] copy) const {
        validate();
        if (!pdfEnvelope(source, maxSourceBytes) || !pdfEnvelope(copy, maxCopyBytes) ||
            !markJson.length || markJson.length > DocumentMarkRecord.maxJsonBytes)
            return false;
        return documentSha256Hex(source) == sourceDigest &&
            documentSha256Hex(cast(const(ubyte)[]) markJson) == markDigest &&
            documentSha256Hex(copy) == copyDigest;
    }

    /// Versioned, fixed-field ASCII encoding, independent of JSON key order.
    /// Bind copy type and all three hashes to the operation payload.
    string payloadSha256() const {
        validate();
        auto canonical = "vibe.desktop.document-release/v1\n" ~
            kindText(kind_) ~ "\n" ~ sourceDigest ~ "\n" ~ markDigest ~ "\n" ~ copyDigest ~ "\n";
        return documentSha256Hex(cast(const(ubyte)[]) canonical);
    }
}

/// Application-owned session/account/operation/resource references; non-secret.
/// The action and payload digest are derived here, not supplied by the UI.
struct DocumentReleaseRequest {
    string sessionId;
    string accountId;
    string operationId;
    string documentId;
    DocumentReleaseManifest manifest;

    BiometricApprovalRequest operation() const {
        auto result = BiometricApprovalRequest(sessionId, accountId, operationId,
            "document-release", documentId, manifest.payloadSha256());
        result.validate();
        return result;
    }
}

alias DocumentReleaseCheck = bool delegate(DocumentReleaseRequest);

/// Trusted D only. The callback must present the exact candidate output and
/// obtain explicit consent. Authorization must verify account-to-local-user
/// mapping and current operation/digests; the final callback must atomically
/// recheck artifact bytes and consume the operation ID while releasing the
/// exact approved copy. No browser auth endpoint or reusable proof is exposed.
BiometricApprovalStatus approveDocumentRelease(
    BiometricVerificationService service, DocumentReleaseRequest request,
    BiometricModality modality, DocumentReleaseCheck isCurrentAndAuthorized,
    DocumentReleaseCheck confirm, DocumentReleaseCheck commitIfCurrent,
    Duration maxAge = dur!"seconds"(60))
{
    if (isCurrentAndAuthorized is null || confirm is null || commitIfCurrent is null)
        throw new Exception("Document release requires trusted callbacks");
    auto operation = request.operation();
    return approveBiometricOperation(service, operation, modality,
        (BiometricApprovalRequest op) { return op == operation && isCurrentAndAuthorized(request); },
        (BiometricApprovalRequest op) { return op == operation && confirm(request); },
        (BiometricApprovalRequest op) { return op == operation && commitIfCurrent(request); },
        maxAge);
}

/// In-memory snapshot for application flows that review and release the same
/// bytes. No file paths or browser-provided authorization are retained.
/// The application must keep its input buffers stable during prepare().
/// Copies may contain sensitive content; keep their lifetime short.
struct DocumentReleaseCandidate {
    private DocumentReleaseRequest request_;
    private immutable(ubyte)[] source_, copy_;
    private string markJson_;

    static DocumentReleaseCandidate prepare(string sessionId, string accountId,
        string operationId, string documentId, const(ubyte)[] source,
        const(char)[] markJson, const(ubyte)[] copy, DocumentReleaseCopyKind kind)
    {
        // Bound memory use before copying any untrusted inputs.
        if (source.length < 5 || source.length > DocumentReleaseManifest.maxSourceBytes ||
            copy.length < 5 || copy.length > DocumentReleaseManifest.maxCopyBytes ||
            markJson.length == 0 || markJson.length > DocumentMarkRecord.maxJsonBytes)
            throw new Exception("Invalid or oversized document release candidate");
        DocumentReleaseCandidate result;
        result.source_ = source.idup;
        result.copy_ = copy.idup;
        result.markJson_ = markJson.idup;
        auto manifest = DocumentReleaseManifest.fromArtifacts(
            result.source_, result.markJson_, result.copy_, kind);
        result.request_ = DocumentReleaseRequest(sessionId, accountId, operationId,
            documentId, manifest);
        result.request_.operation();
        return result;
    }

    /// Returned request is a value; changing it cannot modify the candidate.
    DocumentReleaseRequest request() { return request_; }
    immutable(ubyte)[] sourceBytes() const { return source_; }
    immutable(ubyte)[] copyBytes() const { return copy_; }
    string markRecordJson() const { return markJson_; }

    /// Recheck in the application's atomic release guard if required.
    bool matchesManifest() {
        return request_.manifest.matchesArtifacts(source_, markJson_, copy_);
    }
}

alias DocumentReleaseCandidateCheck = bool delegate(DocumentReleaseCandidate);

/// Trusted D only. The callbacks receive the same frozen candidate by value.
/// Present and commit candidate.copyBytes, not bytes reloaded from a path.
/// The application's atomic guard must still check authorization, current
/// operation, replay, and the actual bytes being released.
BiometricApprovalStatus approveDocumentReleaseCandidate(
    BiometricVerificationService service, DocumentReleaseCandidate candidate,
    BiometricModality modality, DocumentReleaseCandidateCheck isCurrentAndAuthorized,
    DocumentReleaseCandidateCheck confirm, DocumentReleaseCandidateCheck commitIfCurrent,
    Duration maxAge = dur!"seconds"(60))
{
    if (isCurrentAndAuthorized is null || confirm is null || commitIfCurrent is null)
        throw new Exception("Document release requires trusted callbacks");
    auto request = candidate.request();
    request.operation(); // Reject the default/unprepared candidate.
    return approveDocumentRelease(service, request, modality,
        (DocumentReleaseRequest snapshot) {
            return snapshot.operation() == request.operation() && isCurrentAndAuthorized(candidate);
        },
        (DocumentReleaseRequest snapshot) {
            return snapshot.operation() == request.operation() && confirm(candidate);
        },
        (DocumentReleaseRequest snapshot) {
            return snapshot.operation() == request.operation() && commitIfCurrent(candidate);
        }, maxAge);
}

unittest {
    import std.exception : assertThrown;

    // Synthetic envelopes exercise byte binding, not PDF structural validation.
    immutable(ubyte)[] source = cast(immutable(ubyte)[]) "%PDF-1.4\nsource";
    immutable(ubyte)[] copy = cast(immutable(ubyte)[]) "%PDF-1.4\nmarked copy";
    immutable(ubyte)[] changed = cast(immutable(ubyte)[]) "%PDF-1.4\nchanged copy";
    enum json = `{"schemaVersion":1,"documentSha256":"4c5341cc40d560b1ae8a1143e8202066dc63aa62bc709a69def655a6e8cad9b8","mark":{"schemaVersion":1,"width":640,"height":200,"strokes":[[[1,2]]]}}`;
    auto manifest = DocumentReleaseManifest.fromArtifacts(source, json, copy,
        DocumentReleaseCopyKind.vectorPdf);
    assert(manifest.matchesArtifacts(source, json, copy));
    assert(!manifest.matchesArtifacts(source, json, changed));
    assert(!manifest.matchesArtifacts(source, json ~ " ", copy));
    assert(!manifest.matchesArtifacts(changed, json, copy));
    auto raster = DocumentReleaseManifest.fromArtifacts(source, json, copy,
        DocumentReleaseCopyKind.imageOnlyPdf);
    assert(raster.payloadSha256() != manifest.payloadSha256());
    assert(manifest.payloadSha256() == "a1c3a328f907da3105b4d17b33cce3a84923a01f8a25a0d05840e770ae28ea8a");
    assertThrown(DocumentReleaseManifest.init.payloadSha256());
    assertThrown(DocumentReleaseManifest.fromArtifacts(changed, json, copy, DocumentReleaseCopyKind.vectorPdf));
    assertThrown(DocumentReleaseManifest.fromArtifacts(source, json, source, DocumentReleaseCopyKind.vectorPdf));

    static final class Fake : IBiometricBackend {
        size_t calls;
        BiometricVerificationStatus result = BiometricVerificationStatus.verified;
        void delegate() duringVerify;
        BiometricVerificationResult verify(BiometricModality modality) {
            ++calls;
            if (duringVerify !is null) duringVerify();
            return BiometricVerificationResult(result, modality);
        }
    }
    alias Status = BiometricApprovalStatus;
    auto backend = new Fake;
    auto service = new BiometricVerificationService(
        DesktopCapabilities.grant(DesktopCapability.biometricVerify), backend);
    auto request = DocumentReleaseRequest("session-1", "account-1", "operation-1", "document-1", manifest);
    assert(request.operation().action == "document-release");
    assert(request.operation().payloadSha256 == manifest.payloadSha256());
    auto candidate = copy;
    bool consent = true, consumed = false;
    size_t commits;
    bool check(DocumentReleaseRequest snapshot) {
        return !consumed && snapshot.operation().payloadSha256 == manifest.payloadSha256() &&
            snapshot.manifest.matchesArtifacts(source,json,candidate);
    }
    bool confirm(DocumentReleaseRequest snapshot) {
        assert(snapshot.documentId == request.documentId);
        return consent;
    }
    bool commit(DocumentReleaseRequest snapshot) {
        if (!check(snapshot)) return false;
        ++commits; consumed = true;
        return true;
    }
    Status run() {
        return approveDocumentRelease(service,request,BiometricModality.fingerprint,&check,&confirm,&commit);
    }

    candidate = changed;
    assert(run() == Status.denied && backend.calls == 0 && commits == 0);
    candidate = copy; consent = false;
    assert(run() == Status.declined && backend.calls == 0);
    consent = true; backend.result = BiometricVerificationStatus.rejected;
    assert(run() == Status.rejected && commits == 0);
    backend.result = BiometricVerificationStatus.verified;
    backend.duringVerify = () { candidate = changed; };
    assert(run() == Status.denied && commits == 0);
    backend.duringVerify = null; candidate = copy;
    assert(run() == Status.committed && commits == 1);
    assert(run() == Status.denied && commits == 1);
    auto invalid = request;
    invalid.manifest = DocumentReleaseManifest.init;
    assertThrown(approveDocumentRelease(service,invalid,BiometricModality.fingerprint,&check,&confirm,&commit));

    // Prepare from mutable buffers, then change them. All three callbacks
    // must continue to see the exact originally selected bytes.
    auto sourceBuffer = source.dup;
    auto copyBuffer = copy.dup;
    auto markBuffer = json.dup;
    auto frozen = DocumentReleaseCandidate.prepare("session-1", "account-1",
        "operation-2", "document-1", sourceBuffer, markBuffer, copyBuffer,
        DocumentReleaseCopyKind.vectorPdf);
    sourceBuffer[$ - 1] = '!';
    copyBuffer[$ - 1] = '!';
    markBuffer[0] = '!';
    assert(frozen.sourceBytes() == source);
    assert(frozen.copyBytes() == copy);
    assert(frozen.markRecordJson() == json);
    assert(frozen.matchesManifest());
    auto detachedRequest = frozen.request();
    detachedRequest.operationId = "other";
    assert(frozen.request().operationId == "operation-2");
    bool released;
    size_t reviewed;
    bool candidateCheck(DocumentReleaseCandidate value) {
        return !released && value.request().operationId == "operation-2" &&
            value.matchesManifest();
    }
    bool candidateConfirm(DocumentReleaseCandidate value) {
        assert(value.copyBytes() == copy && value.markRecordJson() == json);
        ++reviewed;
        return true;
    }
    bool candidateCommit(DocumentReleaseCandidate value) {
        if (!candidateCheck(value)) return false;
        assert(value.copyBytes() == copy);
        released = true;
        return true;
    }
    assertThrown(approveDocumentReleaseCandidate(service, DocumentReleaseCandidate.init,
        BiometricModality.fingerprint, &candidateCheck, &candidateConfirm, &candidateCommit));
    assertThrown(approveDocumentReleaseCandidate(service, frozen,
        BiometricModality.fingerprint, null, &candidateConfirm, &candidateCommit));
    assertThrown(DocumentReleaseCandidate.prepare("session-1", "account-1", "operation-2",
        "document-1", source, markBuffer, copy, DocumentReleaseCopyKind.vectorPdf));
    backend.result = BiometricVerificationStatus.unavailable;
    assert(approveDocumentReleaseCandidate(service, frozen, BiometricModality.fingerprint,
        &candidateCheck, &candidateConfirm, &candidateCommit) == Status.unavailable);
    assert(!released && reviewed == 1);
    backend.result = BiometricVerificationStatus.verified;
    assert(approveDocumentReleaseCandidate(service, frozen, BiometricModality.fingerprint,
        &candidateCheck, &candidateConfirm, &candidateCommit) == Status.committed);
    assert(released && reviewed == 2);
    assert(approveDocumentReleaseCandidate(service, frozen, BiometricModality.fingerprint,
        &candidateCheck, &candidateConfirm, &candidateCommit) == Status.denied);
    assert(reviewed == 2);
}
