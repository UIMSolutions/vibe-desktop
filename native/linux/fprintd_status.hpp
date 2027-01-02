#pragma once
#include <cstring>

namespace vibe_fprintd {
// Public C ABI values are explicitly mapped in the D adapter.
enum Status { pending = -1, unavailable = 0, verified = 1, rejected = 2,
              cancelled = 3, failed = 4, disconnected = 5 };

inline Status classify(const char *result, bool done) noexcept {
    if (!result) return failed;
    if (std::strcmp(result, "verify-disconnected") == 0) return disconnected;
    if (!done) return pending;
    if (std::strcmp(result, "verify-match") == 0) return verified;
    if (std::strcmp(result, "verify-no-match") == 0) return rejected;
    return failed;
}
}
