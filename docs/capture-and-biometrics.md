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

This is an adapter contract, not an actual fingerprint or facial recognition driver. Native hardware integration, enrollment, anti-spoofing, challenge/session binding, account mapping and platform-specific validation have not been implemented. Never use a fake adapter as a production authentication mechanism. A verified local modality is not by itself application authorization or a qualified electronic signature.

For application-side guarded operations, see [Operation-scoped biometric approval](biometric-operation-approval.md). The operation wrapper requires an application-owned session/account mapping and atomic commit guard.
