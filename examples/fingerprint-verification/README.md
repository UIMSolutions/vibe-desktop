# Fingerprint verification (Linux, manual hardware example)

Requires the distribution's running fprintd service, a supported fingerprint reader, and an enrolled fingerprint for the current unprivileged user. Do not run with sudo. Execute `dub run --compiler=ldc2` and explicitly confirm the local prompt. The example prints only the verification status; it does not enroll, store, delete or log biometric samples. The native scan has a 15-second wait limit plus system-bus setup and cleanup latency.

CI builds this example but does not perform hardware verification. A success is not a document signature or application authorization.
