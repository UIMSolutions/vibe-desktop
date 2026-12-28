# Biometrically confirmed document release (trusted D API)

`vibe.desktop.document_release` associates three exact artifact snapshots with
one business operation: source PDF, the coordinate-only document mark JSON,
and the proposed exported PDF copy. It reuses the operation-scoped biometric
approval API; there is no generic native browser binding or authentication
endpoint. It does not create a digital signature or prove the relationship
between the visible mark and the output content.

The trusted application obtains immutable byte snapshots (for example via
`.idup` on a privately owned buffer), validates and reviews the PDF copy,
and builds the manifest:

```d
import vibe.desktop.document_release;

auto manifest = DocumentReleaseManifest.fromArtifacts(
    originalBytes, markRecordJson, proposedCopyBytes,
    DocumentReleaseCopyKind.vectorPdf);
auto request = DocumentReleaseRequest(
    sessionReference, accountReference, uniqueOperationId, documentReference, manifest);

auto status = approveDocumentRelease(
    biometricService, request, BiometricModality.fingerprint,
    &isCurrentAndAuthorized, &confirmExactDocument, &commitIfCurrent);
```

The example names application-owned services, not default library callbacks.
A missing biometric backend cannot approve. Denial, declined confirmation,
failed verification, expiration and stale operation state do not commit.
Only a successful application-owned atomic commit produces a committed
status. Exceptions may indicate an indeterminate outcome; inspect the
operation store before retrying.

## Artifact and operation binding

The manifest validates the bounded JSON mark record against the source
SHA-256, rejects oversized artifacts and identical source/copy bytes, then
hashes the exact original, exact JSON (including whitespace), and exact
copy. It retains only the digests and declared copy method. The method is a
declaration, not independently verified. An initial PDF header check is
not PDF parsing or validation; the application must validate actual contents.

The payload hash is SHA-256 of this fixed-field ASCII encoding, including
the final LF (each hash lowercase hexadecimal):

```text
vibe.desktop.document-release/v1
vector-pdf
sourceSHA256
markRecordSHA256
copySHA256
```

Use `image-only-pdf` for the raster method. The request constructs action
`document-release` and binds this payload to the session, account, unique
operation ID and document reference. JSON key order is irrelevant to the
encoding of the manifest, but changing any byte of the mark JSON changes
the mark hash and therefore invalidates approval.

## Application responsibilities

- Match the active application account to the intended local user and ensure
  the session, document, operation and all digests are authorized.
- Display the actual proposed output and exact release action in trusted UI
  and request confirmation; a mark alone is not consent.
- In the **same atomic transaction** as the release, check current session
  and business authorization again, verify the artifacts with
  `snapshot.manifest.matchesArtifacts(source, json, output)` (or equivalent
  immutable content-addressed storage checks), and consume the operation ID
  only once. Release only the reviewed bytes. This API has no database,
  replay store, durable audit or cryptographic identity binding.
- Do not expose biometric status, document contents, coordinates or digests
  to logs, HTTP routes or JavaScript as reusable authorization evidence.

Source and output limits are 50 MiB and 64 MiB respectively. The manifest
does not retain the raw files. The existing viewer still exports files
locally; it does not automatically invoke a biometric check or claim a
document release. An application must integrate the trusted workflow
and verify real biometric hardware separately.

## Review and release immutable candidate bytes

For workflows that load artifacts into memory before presenting them to a
trusted viewer, use `DocumentReleaseCandidate.prepare` to take bounded,
independent immutable copies. The source buffers must not be modified
concurrently during preparation. Each callback receives the same candidate
by value, including the exact prepared PDF bytes.

```d
auto candidate = DocumentReleaseCandidate.prepare(
    sessionReference, accountReference, uniqueOperationId, documentReference,
    originalBytes, markRecordJson, proposedCopyBytes,
    DocumentReleaseCopyKind.vectorPdf);
auto status = approveDocumentReleaseCandidate(
    biometricService, candidate, BiometricModality.fingerprint,
    &checkCurrentCandidate, &reviewAndConfirmCandidate, &commitCandidate);
```

These application callbacks take a `DocumentReleaseCandidate`. Render
`candidate.copyBytes()` for the user to review, then release those same
bytes only after the biometric check and atomic business-authorization
check. Do not reopen a filename after approval. Use
`candidate.request()` for the immutable-by-value request references, and
`candidate.matchesManifest()` for an explicit digest recheck.

The candidate is an in-memory convenience, not a durable transaction,
access-control mechanism or proof of PDF validity. It retains document
contents and mark coordinates in memory, unlike the digest-only manifest;
do not log it and keep its lifetime short. Garbage collection is not secure
erasure. The application still owns account mapping, explicit confirmation,
unique operation consumption, and atomic release. No browser endpoint is
added.
