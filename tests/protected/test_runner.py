import http.client
import os
import signal
import subprocess
import tempfile
import time

def request(path="/api/check", method="GET", headers=None):
    connection = http.client.HTTPConnection("127.0.0.1", 18766, timeout=2)
    try:
        connection.request(method, path, headers=headers or {})
        response = connection.getresponse()
        return response.status, response.read()
    finally:
        connection.close()

with tempfile.TemporaryFile(mode="w+b") as output:
    proc = subprocess.Popen(
        ["xvfb-run", "-a", "dbus-run-session", "--", "dub", "run", "--compiler=ldc2"],
        stdout=output, stderr=subprocess.STDOUT, start_new_session=True,
    )
    try:
        deadline = time.monotonic() + 90
        while True:
            if proc.poll() is not None:
                raise RuntimeError("Protected application exited prematurely")
            try:
                status, _ = request("/")
                if status == 200:
                    break
            except OSError:
                pass
            if time.monotonic() >= deadline:
                raise RuntimeError("HTTP startup timeout")
            time.sleep(0.2)
        assert request()[0] == 401
        assert request(headers={"Host": "evil.invalid"})[0] == 403
        assert request("/", headers={"Origin": "http://evil.invalid"})[0] == 403
        assert request(method="POST")[0] == 403
        assert request(headers={"Upgrade": "websocket", "Connection": "Upgrade"})[0] == 403
        while time.monotonic() < deadline:
            output.seek(0)
            log = output.read().decode(errors="replace")
            if "PROTECTED_BROWSER_FAIL" in log:
                raise RuntimeError("Browser security assertions failed")
            if "PROTECTED_BROWSER_PASS" in log:
                print("Protected browser and HTTP checks passed")
                break
            if proc.poll() is not None:
                raise RuntimeError("Protected application exited prematurely")
            time.sleep(0.2)
        else:
            raise RuntimeError("Browser security test timeout")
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
        output.seek(0)
        print(output.read().decode(errors="replace"))
