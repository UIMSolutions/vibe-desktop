# Signature capture and local biometric verification

The two responsibilities are independent. A drawn mark records a handwritten representation; it does not verify the signer's identity or cryptographically bind a document.

## Capture

Embed `assets/signature/signature-pad.js` in a trusted, local application. Construct `new VibeSignaturePad(canvas, onChange)`; call `undo()`, `clear()`, `toJson()` or `pngBlob()`. Use `touch-action: none` for the canvas. The widget uses pointer events, fixed canvas dimensions up to 4096, at most 64 strokes and 8192 total points, and stores x/y integer coordinates only. No timing or pressure is collected. `CapturedSignature.fromJson` validates this schema (512 KiB input cap); `toJson` serializes it. Do not equate schema validation with identity, consent, or authenticity. The example is offline and retains the mark only in application memory; applications must define explicit authorization, storage, retention, deletion and document binding. Do not log signature payloads.

## Verification

`vibe.desktop.biometrics` defines a capability-gated service and a trusted platform adapter port:

```d
import vibe.desktop.biometrics;
auto policy = DesktopCapabilities.grant(DesktopCapability.biometricVerify);
auto service = new BiometricVerificationService(policy); // no backend installed
auto result = service.verify(BiometricModality.fingerprint);
assert(result.status == BiometricVerificationStatus.unavailable);
```

A real adapter must request local user verification using the operating system or authenticator, bind the check to the intended local user, honor cancellation, and report only a result and verified modality. The library does not request, store or compare raw biometric samples or templates. Absent adapter, unknown modality, platform errors and mismatches never count as successful biometric verification. No automatic native binding, HTTP endpoint or webcam recognition is provided. Generic WebAuthn user verification may be implemented by a PIN as well as a biometric, so do not mark it as biometric-specific unless the trusted adapter has adequate modality evidence. See [W3C Web Authentication](https://www.w3.org/TR/webauthn-3/) for the authenticator-local verification model.

## Linux fprintd adapter (experimental)

Install and configure your distribution's `fprintd` package and enroll the
current local user's fingerprints using the system settings. The adapter uses
the system D-Bus socket, not a shell command or a caller-provided username.
It refuses root and setuid processes, pins the daemon's unique bus owner,
claims the default reader for the current user, accepts only a final match
signal, then stops verification and releases the reader. No enrollment,
template access or deletion is implemented.

```d
import vibe.desktop.fprintd;
auto policy = DesktopCapabilities.grant(DesktopCapability.biometricVerify);
// Supply a real local confirmation from trusted application code.
auto backend = createFprintdBackend(() { return userConfirmedFingerprintPrompt(); }, 15000);
auto service = new BiometricVerificationService(policy, backend);
// Invoke synchronously on a worker; show scan instructions in the trusted UI.
auto result = service.verify(BiometricModality.fingerprint);
```

Run the manual console example with `cd examples/fingerprint-verification && dub run --compiler=ldc2` after enrolling a fingerprint in the OS. Do not execute it as root.

The confirmation function in this example is application supplied; no
automatic approval is permitted. The scan timeout is configurable from one
to sixty seconds; D-Bus setup, method calls and cleanup add separate latency.
PolicyKit permissions are not bypassed, and no interactive privilege
escalation is requested. Missing service, reader or enrollment, errors,
no match, declined confirmation and timeout cannot verify successfully.
This implementation is not yet validated on real fingerprint hardware.
Facial recognition, enrollment, anti-spoofing assessment and other native platform adapters remain open. The native adapter itself does not bind verification to an application account or challenge. Never use a fake adapter as a production authentication mechanism. A verified local modality is not by itself application authorization or a qualified electronic signature.

### Automated protocol verification

CI runs a private D-Bus mock against the same implementation used by the
native adapter. It checks final matches, mismatches, incomplete matches,
signals from an unrelated connection, unknown terminal statuses, missing
devices and enrollment, disconnects, and failure of stop/release cleanup.
It requires no fingerprint hardware, enrollment or biometric samples.
The test address is internal to the test translation unit; the public ABI
continues to use only the fixed system bus address. These tests complement,
but do not replace, validation with real hardware and system permissions.

For application-side guarded operations, see [Operation-scoped biometric approval](biometric-operation-approval.md). The operation wrapper requires an application-owned session/account mapping and atomic commit guard.
