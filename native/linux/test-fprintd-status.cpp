#include "fprintd_status.hpp"
#include <cassert>
int main() {
    using namespace vibe_fprintd;
    assert(classify("verify-match", true) == verified);
    assert(classify("verify-match", false) == pending);
    assert(classify("verify-no-match", true) == rejected);
    assert(classify("verify-retry-scan", false) == pending);
    assert(classify("verify-retry-scan", true) == failed);
    assert(classify("verify-disconnected", false) == disconnected);
    assert(classify("verify-unknown-error", true) == failed);
    assert(classify("anything-else", true) == failed);
    assert(classify(nullptr, true) == failed);
}
