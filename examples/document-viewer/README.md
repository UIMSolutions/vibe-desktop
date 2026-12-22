# Document viewer with handwritten marks

Run the offline viewer with `cd examples/document-viewer && dub run --compiler=ldc2`.
Open any supported document, review the content, then draw a mark in the
separate signature panel. Select **Show mark record** to copy the JSON
manually. This record includes the SHA-256 digest of the exact source bytes
and the bounded coordinate-only mark. It does not contain the document or
its filename. The original document is never modified.

The viewer computes the digest before handing the bytes to the preview
parser (including the PDF worker). If Web Crypto is unavailable, the viewer
continues to display the document, but capture is disabled. Switching or
closing a document, or a render error, discards the current mark and exported
JSON. Nothing is sent to the server or saved automatically. App data remains
in browser memory; this is not a guarantee of secure erasure.

`vibe.desktop.document_signature.DocumentMarkRecord` validates the JSON
schema and can compare its digest against the exact document bytes
(`matchesDocument`). This confirms only byte consistency; the sidecar may
be altered or produced by anyone and does not prove identity, consent
or integrity against an attacker. Store records securely only after
application-specific authorization and retention decisions.

The existing `documentViewerPage()` stays read-only and unchanged.
Use `documentViewerPageWithSignatureCapture()` to opt in and serve the
bundled widget and controller as in the example. All resources are local
and served through the existing protected static asset paths.

A biometric approval workflow can use the separate
[operation-scoped approval API](../../docs/biometric-operation-approval.md)
in trusted application code. It is not automatically exposed by the viewer.
No biometric proof, PDF signature field placement, certificate-based
signing, or automatic record persistence is implemented here.
