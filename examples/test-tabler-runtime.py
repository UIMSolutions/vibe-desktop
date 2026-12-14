"""Run built examples from a fresh directory without node_modules."""
import pathlib
import subprocess
import tempfile
import time
import urllib.request
import os
import signal

root = pathlib.Path(__file__).resolve().parent
for example, executable, port in [
    ("tabler-dashboard", "vibe-webview-example-tabler-dashboard", 18774),
    ("neko-desktop", "vibe-webview-neko-desktop", 18775),
]:
    binary = root / example / executable
    assert binary.is_file(), f"Missing executable: {binary}"
    with tempfile.TemporaryDirectory() as work:
        proc = subprocess.Popen([str(binary)], cwd=work, start_new_session=True)
        try:
            deadline = time.monotonic() + 30
            while True:
                if proc.poll() is not None:
                    raise RuntimeError(f"{example} exited: {proc.returncode}")
                try:
                    with urllib.request.urlopen(f"http://127.0.0.1:{port}/style.css", timeout=2) as res:
                        css = res.read()
                        assert res.status == 200 and "text/css" in res.headers["Content-Type"]
                        assert b".card" in css and len(css) > 10000
                    with urllib.request.urlopen(f"http://127.0.0.1:{port}/", timeout=2) as res:
                        assert b"/style.css" in res.read()
                    print(f"{example}: embedded CSS served successfully", flush=True)
                    break
                except OSError:
                    if time.monotonic() >= deadline:
                        raise
                    time.sleep(.25)
        finally:
            try:
                os.killpg(proc.pid, signal.SIGTERM)
            except ProcessLookupError:
                pass
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                os.killpg(proc.pid, signal.SIGKILL)
                proc.wait()
