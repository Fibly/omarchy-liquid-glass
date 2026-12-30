"""Run the offline interaction checks with a disposable Chromium profile."""
import argparse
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
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("browser", nargs="?", help="Chromium executable")
    parser.add_argument("--webgl", action="store_true", help="Use ANGLE and check lens pixels")
    parser.add_argument("--sweep", action="store_true",
                        help="Test each slider step and both sides of each responsive breakpoint")
    parser.add_argument("--verify-qml", metavar="QML", help="Run the copied Qt snippets with this QML executable")
    parser.add_argument("--scale", type=float, default=1.0, help="Device scale from 1 to 3")
    args = parser.parse_args()
    if not 1 <= args.scale <= 3:
        parser.error("Choose a scale between 1 and 3.")
    webgl = args.webgl
    choices = [args.browser] if args.browser else defaults
    binary = next((which(name) for name in choices if which(name)), None)
    if not binary:
        sys.exit("Pass a local Chromium executable as the first argument.")
    sources = [prepare(p) for p in PAGES]
    pages = json.dumps(sources).replace("<", "\\u003c")
    viewports = {320, 390, 768, 1440}
    if args.sweep:
        for page in sources:
            for match in re.findall(r"@media\s*\(\s*max-width\s*:\s*(\d+)px\s*\)", page):
                point = int(match)
                viewports.update((point - 1, point, point + 1))
    patterns = (HERE.parents[1] / "docs/PATTERNS.md").read_text(encoding="utf-8")
    layout = json.dumps(patterns.split("```css\n", 1)[1].split("```", 1)[0])
    style = (HERE.parents[1] / "docs/STYLE.md").read_text(encoding="utf-8")
    sample = style.split("```html\n", 1)[1].split("```", 1)[0]
    starter = json.dumps(sample[sample.index("<section"):sample.index("</section>")+10])
    checks = (HERE / "browser.js").read_text(encoding="utf-8")
    with TemporaryDirectory(prefix="glass-ui-") as directory:
        home = Path(directory)
        runner = home / "check.html"
        runner.write_text('<!doctype html><meta charset="utf-8"><title>Pending</title>'
                          '<body><script>const pages=' + pages + ";\nconst layout=" + layout + ";\nconst starter=" + starter
                          + ";\nconst webgl=" + json.dumps(webgl) + ";\nconst sweep=" + json.dumps(args.sweep)
                          + ";\nconst viewports=" + json.dumps(sorted(viewports)) + ";\n" + checks + "</script>",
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
            *(["--use-gl=angle","--use-angle=swiftshader"] if webgl else ["--disable-webgl"]),
            f"--force-device-scale-factor={args.scale}", "--virtual-time-budget=10000", runner.as_uri()
        ], capture_output=True, timeout=240 if args.sweep else 45, env=env, text=True, errors="replace")
        status = re.search(r"<title>(.*?)</title>", result.stdout, re.DOTALL)
        report = unescape(status[1]) if status else "Browser did not render the test page."
        if result.returncode or not report.startswith("PASS "):
            sys.exit(report + "\n" + result.stderr[-1200:])
        print(f"{report} at {args.scale:g}×")
        if args.verify_qml:
            from handbook import verify
            block = re.search(r'<pre id="copied-qml">(.*?)</pre>', result.stdout, re.S)
            if not block:
                sys.exit("Missing copied Qt examples")
            verify(args.verify_qml, json.loads(unescape(block[1])))


if __name__ == "__main__":
    main()
