module app;

import vibe.desktop.fprintd;
import std.stdio : write, writeln, readln, stdout;
import std.string : strip;

void main() {
    version (linux) {
        auto backend = createFprintdBackend(() {
            write("Verify the current local user's enrolled fingerprint? [y/N] ");
            stdout.flush();
            const answer = readln().strip();
            if (answer != "y" && answer != "Y") return false;
            writeln("Touch or swipe the enrolled finger on the reader.");
            return true;
        });
        auto service = new BiometricVerificationService(
            DesktopCapabilities.grant(DesktopCapability.biometricVerify), backend);
        auto result = service.verify(BiometricModality.fingerprint);
        writeln("Local verification result: ", result.status);
        writeln("This result is not application authorization.");
    } else {
        writeln("The fprintd adapter requires Linux.");
    }
}
