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
For an application-owned workflow that reviews and releases the exact same PDF bytes, see the
[immutable document release candidate](../../docs/document-release-approval.md#review-and-release-immutable-candidate-bytes).
No biometric proof, certificate-based signing, or automatic record persistence is implemented here.

## Visual PDF copy (experimental)

Open a PDF, draw a mark, navigate to the desired page and select **Place mark
on this page**. Click the location on the page preview to place the mark.
The overlay is a preview only. Review it and select **Prepare image-only PDF
copy**, then **Save PDF copy**. One placement per document is supported.
Editing the mark, clearing or switching the document, or changing the
viewer rotation removes the placement and revokes the prepared download.
Placement uses the PDF's original page orientation; zoom does not change it.

The export rasterizes every page at a bounded resolution and creates a
new image-only PDF locally, without copying original PDF objects.
The result is not an electronic signature, a certified reproduction, or
an accessible or archival copy: searchable text, links, interactive forms,
attachments, annotations as objects, metadata, accessibility tags and
cryptographic signatures are not carried over. Visible content depends on
PDF.js rendering; review the output and retain the original. Do not rely on
the copy for document authenticity. Limits: 25 pages, 12 million pixels per
page, 80 million in total and 64 MiB total PDF output. Large pages may be
rendered at a lower resolution.

The Linux example opts into the native PDF download policy using the
saveFileDialog capability. Click **Save PDF copy** and choose a new local
filename ending in .pdf in the GTK save dialog; cancel to avoid saving.
Existing files are not overwritten. The policy accepts only an origin-bound
Blob with PDF MIME metadata and a declared size of 1 byte–64 MiB. MIME metadata is not content or signature validation. There is
no file path endpoint, no native JavaScript binding and no network transfer.
Requires WebKitGTK 2.40 or newer for asynchronous destination selection.
Native chooser, cancellation and actual download through the full viewer
remain subject to interactive validation. A failed/interrupted transfer
may leave a partial output file; retain the original.

## Vector PDF copy (experimental)

Select **Prepare vector PDF copy (experimental)** after placing the mark.
The local PDF-lib adapter (version 1.17.1) builds a fresh PDF from embedded
page content and draws the captured strokes as vector paths. Text and vector
graphics generally remain searchable/scalable when supported by the source.
It checks the original PDF bytes against the captured SHA-256 digest again
before export. The source remains unchanged.

For this first implementation, input is limited to 16 MiB and 25 pages,
output to 64 MiB. Only zero-origin, unrotated pages with matching media/crop
boxes and ordinary page content are supported. Forms, annotations (including
links and signature widgets), optional content, document actions, name trees,
nonstandard user units and page groups are refused. Encrypted or malformed
input is not supported. There is no automatic fallback: choose the existing
image-only export separately if appropriate. Review the rendered result
and retain the original. This is not a digital signature, accessibility or
archival conversion, or a PDF sanitizer; parsing and embedding untrusted PDF
resources still presents risks, and resource graphs may retain metadata or
other objects. Do not use vector export to remove sensitive information.

All library resources are embedded at build time (npm installation is
required for the first build; no CDN/runtime downloads). The dependency and
known transitive versions are pinned; a registry integrity lockfile is not
yet supplied. Full native WebView vector export interaction remains to be
validated; the existing native PDF save tests exercise the common save path.
