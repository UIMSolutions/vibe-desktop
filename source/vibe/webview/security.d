module vibe.webview.security;

import std.stdio : File;
import std.conv : to;

package string newSessionToken() {
    version (linux) {
        ubyte[32] bytes;
        auto file = File("/dev/urandom", "rb");
        if (file.rawRead(bytes[]).length != bytes.length)
            throw new Exception("Insufficient OS entropy");
        enum digits = "0123456789abcdef";
        char[64] encoded;
        foreach (i, b; bytes) {
            encoded[2*i] = digits[b >> 4];
            encoded[2*i+1] = digits[b & 15];
        }
        return encoded[].idup;
    } else {
        throw new Exception("Protected mode currently requires Linux");
    }
}

package bool tokenMatches(string expected, string actual) {
    if (expected.length != 64 || actual.length != 64) return false;
    uint diff = 0;
    foreach (i; 0 .. 64) diff |= expected[i] ^ actual[i];
    return diff == 0;
}

package struct RequestPolicy {
    string authority;
    string token;
    string origin() const { return "http://" ~ authority; }

    int validate(string host, string requestOrigin, string method,
                 string suppliedToken, string upgrade, string path) const {
        if (host != authority || upgrade.length) return 403;
        if (requestOrigin.length && requestOrigin != origin()) return 403;
        if (method != "GET" && method != "HEAD" &&
            method != "POST" && method != "PUT" &&
            method != "PATCH" && method != "DELETE") return 405;
        if (method != "GET" && method != "HEAD" &&
            requestOrigin != origin()) return 403;
        if ((method == "GET" || method == "HEAD") &&
            (path == "/" || path == "/index.html" ||
             path == "/app.js" || path == "/style.css" ||
             path == "/pdf-lib.mjs" || path == "/pdf.mjs" || path == "/pdf.worker.mjs" || path == "/office.mjs" || path == "/presentation.mjs")) return 200;
        return tokenMatches(token, suppliedToken) ? 200 : 401;
    }
}

package enum desktopCsp = "default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self'; font-src 'self'; connect-src 'self'; object-src 'none'; base-uri 'none'; frame-src 'none'; frame-ancestors 'none'; form-action 'none'";

unittest {
    import std.array : replicate;
    auto t = "a".replicate(64);
    auto p = RequestPolicy("127.0.0.1:18765", t);
    assert(p.validate(p.authority, "", "GET", "", "", "/") == 200);
    assert(p.validate(p.authority, "", "GET", "", "", "/api") == 401);
    assert(p.validate(p.authority, "", "GET", "", "", "/pdf.worker.mjs") == 200);
    assert(p.validate(p.authority, "", "GET", "", "", "/private.pdf") == 401);
    assert(p.validate(p.authority, "", "GET", "", "", "/pdf-lib.mjs") == 200);
    assert(p.validate(p.authority, "", "GET", "", "", "/api/pdf-lib-license") == 401);
    assert(p.validate(p.authority, "", "GET", "", "", "/office.mjs") == 200);
    assert(p.validate(p.authority, "", "GET", "", "", "/private.docx") == 401);
    assert(p.validate(p.authority, "", "GET", t, "", "/api") == 200);
    assert(p.validate("evil.test", "", "GET", t, "", "/api") == 403);
    assert(p.validate(p.authority, "http://evil.test", "GET", t, "", "/") == 403);
    assert(p.validate(p.authority, "", "POST", t, "", "/api") == 403);
    assert(p.validate(p.authority, p.origin(), "POST", t, "", "/api") == 200);
    assert(p.validate(p.authority, p.origin(), "GET", t, "websocket", "/api") == 403);
    assert(!tokenMatches(t, "b".replicate(64)));
    version (linux) {
        assert(newSessionToken().length == 64);
        assert(newSessionToken() != newSessionToken());
    }
}
