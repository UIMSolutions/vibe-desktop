#pragma once
#include <string>
#include <cstring>

namespace vibe_pdf_download {
static constexpr unsigned long long max_bytes = 64ULL * 1024 * 1024;

// WebKit's generated object URLs have this origin-qualified UUID form.
// Do not accept data URLs, remote origins, userinfo, or arbitrary URI paths.
inline bool local_blob(const char* uri, const std::string& origin) {
    if (!uri) return false;
    const std::string prefix = "blob:" + origin + "/";
    const std::string value(uri);
    if (value.compare(0, prefix.size(), prefix) != 0 ||
        value.size() != prefix.size() + 36) return false;
    for (size_t i = 0; i < 36; ++i) {
        const char c = value[prefix.size()+i];
        if (i == 8 || i == 13 || i == 18 || i == 23) {
            if (c != '-') return false;
        } else if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') ||
                     (c >= 'A' && c <= 'F'))) return false;
    }
    return true;
}

inline bool pdf_response(const char* mime, unsigned long long size) {
    return mime && std::strcmp(mime, "application/pdf") == 0 &&
           size > 0 && size <= max_bytes;
}
}
