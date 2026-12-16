import subprocess, tempfile, time, os, signal
from pathlib import Path
with tempfile.TemporaryFile() as output:
    proc = subprocess.Popen(["xvfb-run","-a","dbus-run-session","--","dub","run","--compiler=ldc2"], cwd=Path(__file__).parent, stdout=output, stderr=subprocess.STDOUT, start_new_session=True)
    try:
        deadline=time.monotonic()+120
        while time.monotonic()<deadline:
            output.seek(0)
            log=output.read().decode(errors="replace")
            if "OFFICE_PREVIEW_FAIL" in log:
                raise RuntimeError("Office renderer failed")
            if "OFFICE_PREVIEW_PASS" in log:
                print("Office renderer checks passed")
                break
            if proc.poll() is not None:
                raise RuntimeError("Viewer exited early")
            time.sleep(.25)
        else:
            raise RuntimeError("Office renderer timeout")
    finally:
        try: os.killpg(proc.pid,signal.SIGTERM)
        except ProcessLookupError: pass
        try: proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            os.killpg(proc.pid,signal.SIGKILL)
            proc.wait()
        output.seek(0)
        print(output.read().decode(errors="replace"))
