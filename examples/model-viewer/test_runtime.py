import pathlib
import subprocess
import tempfile
import time
import urllib.request
import urllib.error
import struct
import json

root = pathlib.Path(__file__).resolve().parent
data = (root / ".dub/viewer/sample.glb").read_bytes()
magic, version, length = struct.unpack_from("<4sII", data)
assert (magic, version, length) == (b"glTF", 2, len(data))
size, kind = struct.unpack_from("<I4s", data, 12)
assert kind == b"JSON"
doc = json.loads(data[20:20+size])
assert doc["asset"]["version"] == "2.0"
assert all("uri" not in b for b in doc["buffers"])
assert not doc.get("images")
with tempfile.TemporaryDirectory() as work:
    proc = subprocess.Popen([str(root / "vibe-webview-model-viewer")], cwd=work)
    try:
        deadline = time.monotonic() + 30
        while True:
            if proc.poll() is not None:
                raise RuntimeError(f"Viewer exited: {proc.returncode}")
            try:
                with urllib.request.urlopen("http://127.0.0.1:18778/app.js", timeout=2) as res:
                    assert res.status == 200 and len(res.read()) > 100000
                break
            except OSError:
                if time.monotonic() >= deadline:
                    raise
                time.sleep(.25)
        for path in ("/api/model", "/api/licenses"):
            try:
                urllib.request.urlopen("http://127.0.0.1:18778"+path, timeout=2)
                raise AssertionError("Protected endpoint unexpectedly public")
            except urllib.error.HTTPError as error:
                assert error.code == 401
        print("Embedded viewer bundle and protected endpoints verified")
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()
