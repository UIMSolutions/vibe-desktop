# Offline signature pad

Run `dub run --compiler=ldc2` from this example. The embedded canvas widget supports mouse, touch, stylus, undo, clear and JSON export, without external assets or storage. The library's reusable widget is in `assets/signature/signature-pad.js`; embed it in an application's trusted bootstrap script. The D type `vibe.desktop.signature.CapturedSignature` validates the same coordinate-only schema. The widget also offers `pngBlob()` for an application-controlled export; this example displays JSON only.

A handwritten mark is not a cryptographic signature or biometric verification. No pressure, timestamps, facial images or fingerprints are collected. Treat exported marks as sensitive application data. This example does not persist or upload them.

See [capture and biometrics](../../docs/capture-and-biometrics.md).
