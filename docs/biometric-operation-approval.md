# Operation-scoped biometric approval


Use `vibe.desktop.biometricapproval` for sensitive local application operations
such as releasing a document. The function takes a snapshot of the session,
application account, unique operation ID, action, resource ID and lowercase
SHA-256 digest of the exact canonical payload. Supply only non-secret identifiers,
never bearer tokens or biometric data.

The synchronous flow checks authorization, obtains explicit confirmation in
trusted UI, rechecks authorization, invokes the biometric adapter, then checks
authorization again before invoking the application's atomic commit callback.
No transferable proof or reusable approval token is returned. A monotonic
lifetime (default 60 seconds, maximum 120) bounds the time before invocation of
the commit callback, not the execution time of blocking callbacks.

```d
import vibe.desktop.biometricapproval;
// Existing trusted application services, not supplied by the library:
auto status = approveBiometricOperation(
    biometricService, request, BiometricModality.fingerprint,
    &isCurrentAndAuthorized, &confirmExactOperation, &commitIfCurrent);
```

The application must verify that the active session belongs to the intended
account, that the account maps to the local user being verified, and that
the operation and exact payload are still authorized. The final callback
must atomically repeat these checks and consume the unique operation ID
in the same transaction as the business action. A repeated operation must
not commit again; the library itself does not maintain a transaction store.
A false callback result means no commit. Exceptions propagate: after an
indeterminate commit outcome, check the operation record before retrying.
This API does not independently prove account identity, cryptographically
bind a biometric assertion to a payload, or implement an electronic signature.
Do not expose callbacks or biometric status as a general HTTP/JavaScript
authentication endpoint.

For a source PDF, handwritten mark record and proposed output PDF, see the
[document release manifest API](document-release-approval.md).
