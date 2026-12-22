"""Run a real WebKit download against a private local HTTP fixture."""
import base64
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


def fixture_pdf():
    # A small valid one-page PDF, byte-for-byte known to the test.
    objects = (
        b"<< /Type /Catalog /Pages 2 0 R >>",
        b"<< /Type /Pages /Count 1 /Kids [3 0 R] >>",
        b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 72 72] /Resources << >> >>",
    )
    out = bytearray(b"%PDF-1.4\n")
    offsets = []
    for index, obj in enumerate(objects, 1):
        offsets.append(len(out))
        out.extend(str(index).encode() + b" 0 obj\n" + obj + b"\nendobj\n")
    xref = len(out)
    out.extend(b"xref\n0 4\n0000000000 65535 f \n")
    for offset in offsets:
        out.extend(f"{offset:010d} 00000 n \n".encode())
    out.extend(f"trailer\n<< /Size 4 /Root 1 0 R >>\nstartxref\n{xref}\n%%EOF\n".encode())
    return bytes(out)


PDF = fixture_pdf()
SENTINEL = b"existing file must never be replaced"


def run_case(executable, mode):
    hits = []
    mime = "text/plain" if mode == "wrong-mime" else "application/pdf"

    class Fixture(BaseHTTPRequestHandler):
        def do_GET(self):
            if self.path == "/":
                payload = b'<!doctype html><meta charset="utf-8"><title>Download fixture</title><link rel="stylesheet" href="/style.css"><a id="download" download="untrusted-name.pdf">Save PDF copy</a><script src="/app.js"></script>'
                content_type = "text/html; charset=utf-8"
            elif self.path == "/style.css":
                payload = b"#download { position:fixed; inset:0; display:grid; place-items:center; background:#fff; color:#000; }"
                content_type = "text/css"
            elif self.path == "/app.js":
                payload = (
                    "const data = Uint8Array.from(atob('" + base64.b64encode(PDF).decode() +
                    "'), c => c.charCodeAt(0));\n"
                    "const link = document.getElementById('download');\n"
                    "link.href = URL.createObjectURL(new Blob([data], {type:'" + mime + "'}));\n"
                    "link.addEventListener('click', () => { fetch('/clicked').catch(() => {}); });\n"
                ).encode()
                content_type = "application/javascript"
            elif self.path == "/clicked":
                hits.append(self.path)
                payload = b"ok"
                content_type = "text/plain"
            else:
                self.send_error(404)
                return
            self.send_response(200)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(payload)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Security-Policy",
                             "default-src 'none'; script-src 'self'; style-src 'self'; connect-src 'self'; "
                             "object-src 'none'; base-uri 'none'; frame-src 'none'; form-action 'none'")
            self.end_headers()
            self.wfile.write(payload)

        def log_message(self, *_):
            pass

    with tempfile.TemporaryDirectory(prefix="vibe-pdf-download-") as directory:
        root = Path(directory)
        home = root / "home"
        downloads = home / "Downloads"
        config = home / ".config"
        output = root / "selected"
        for path in (downloads, config, output):
            path.mkdir(parents=True, exist_ok=True)
        (config / "user-dirs.dirs").write_text('XDG_DOWNLOAD_DIR="$HOME/Downloads"\n')
        target = output / "chosen.pdf"
        if mode == "existing":
            target.write_bytes(SENTINEL)
        env = os.environ.copy()
        env.update(HOME=str(home), XDG_CONFIG_HOME=str(config),
                   XDG_DATA_HOME=str(home / ".local/share"), XDG_CACHE_HOME=str(home / ".cache"))

        with ThreadingHTTPServer(("127.0.0.1", 0), Fixture) as server:
            thread = threading.Thread(target=server.serve_forever, daemon=True)
            thread.start()
            try:
                subprocess.run([executable, str(server.server_port), mode, str(output)],
                               env=env, check=True, timeout=30)
                assert hits == ["/clicked"], f"{mode}: expected one actual browser click, got {hits}"
                assert not list(downloads.iterdir()), f"{mode}: unexpected default download"
                if mode == "accept":
                    assert target.read_bytes() == PDF, "saved bytes differ from source Blob"
                    assert sorted(p.name for p in output.iterdir()) == ["chosen.pdf"]
                elif mode == "existing":
                    assert target.read_bytes() == SENTINEL, "existing file replaced"
                    assert sorted(p.name for p in output.iterdir()) == ["chosen.pdf"]
                else:
                    assert not list(output.iterdir()), f"{mode}: output was created"
                print("PASS:", mode, flush=True)
            finally:
                server.shutdown()
                thread.join()


if __name__ == "__main__":
    executable = str(Path(sys.argv[1]).resolve())
    for case in ("disabled", "wrong-mime", "cancel", "accept", "existing"):
        run_case(executable, case)
