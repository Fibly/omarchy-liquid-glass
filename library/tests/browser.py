"""Run the offline interaction checks with a disposable Chromium profile."""
from html import unescape
import json
import os
from pathlib import Path
import re
from shutil import which
import subprocess
import sys
from tempfile import TemporaryDirectory


HERE = Path(__file__).resolve().parent
PAGES = [HERE.parent / "examples/focus.html", HERE.parents[1] / "examples/index.html"]
CAPTURE = """<script>
window.issues = [];
for (const name of ["warn","error"]) console[name]=(...args)=>issues.push(args.join(" "));
addEventListener("error",event=>issues.push(event.message || "Missing local asset"),true);
addEventListener("unhandledrejection",event=>issues.push(String(event.reason)));
</script>"""


def prepare(path):
    source = path.read_text(encoding="utf-8")
    return source.replace("<head>", '<head><base href="' + path.as_uri() + '">' + CAPTURE, 1)


def main():
    defaults = ["chromium", "chromium-browser", "google-chrome", "helium-browser"]
    binary = next((which(name) for name in (sys.argv[1:] or defaults) if which(name)), None)
    if not binary:
        sys.exit("Pass a local Chromium executable as the first argument.")
    pages = json.dumps([prepare(p) for p in PAGES]).replace("<", "\\u003c")
    checks = (HERE / "browser.js").read_text(encoding="utf-8")
    with TemporaryDirectory(prefix="glass-ui-") as directory:
        home = Path(directory)
        runner = home / "check.html"
        runner.write_text('<!doctype html><meta charset="utf-8"><title>Pending</title>'
                          '<body><script>const pages=' + pages + ";\n" + checks + "</script>",
                          encoding="utf-8")
        env = os.environ.copy()
        for key in ("DISPLAY", "WAYLAND_DISPLAY", "DBUS_SESSION_BUS_ADDRESS"):
            env.pop(key, None)
        for key in ("HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME"):
            env[key] = str(home)
        result = subprocess.run([
            binary, "--headless", "--no-first-run", "--disable-background-networking",
            "--disable-extensions", "--disable-sync", "--no-default-browser-check",
            "--user-data-dir=" + str(home / "profile"), "--dump-dom",
            "--virtual-time-budget=6000", runner.as_uri()
        ], capture_output=True, timeout=45, env=env, text=True, errors="replace")
        status = re.search(r"<title>(.*?)</title>", result.stdout, re.DOTALL)
        report = unescape(status[1]) if status else "Browser did not render the test page."
        if result.returncode or not report.startswith("PASS "):
            sys.exit(report + "\n" + result.stderr[-1200:])
        print(report)


if __name__ == "__main__":
    main()
