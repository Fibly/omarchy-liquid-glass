#!/usr/bin/env python3
"""Run tests in place, with no changes to Omarchy or the running session."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def find(*names):
    for name in names:
        path = shutil.which(name)
        if path:
            return path
        for folder in ("/usr/lib/qt6/bin", "/usr/lib/qt6", "/usr/lib/qt6/libexec"):
            if os.access(Path(folder) / name, os.X_OK):
                return str(Path(folder) / name)
    sys.exit(f"Missing {names[0]}. See docs/VALIDATION.md for dependencies.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--all", action="store_true", help="also test Qt, the C++ palette reader, Lua, shaders and the browser examples")
    parser.add_argument("--browser", help="path to the local Chromium executable for --all")
    args = parser.parse_args()
    os.chdir(ROOT)
    env = dict(os.environ, PYTHONDONTWRITEBYTECODE="1", QML_DISABLE_DISK_CACHE="1",
               QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", QT_FORCE_STDERR_LOGGING="1")

    def run(*command, quiet=False, qml=False):
        if not quiet:
            print("+", *command, flush=True)
        result = subprocess.run(command, env=env, text=True, stdout=subprocess.PIPE if qml else None,
                                stderr=subprocess.STDOUT if qml else None, timeout=120)
        if qml:
            print(result.stdout, end="")
            issues = ("TypeError", "ReferenceError", "Binding loop", "Unable to assign", "QWARN", "failed to load")
            if any(issue.lower() in result.stdout.lower() for issue in issues):
                sys.exit("Unexpected Qt diagnostic.")
        if result.returncode:
            sys.exit("Failed to run " + " ".join(str(s) for s in command))

    py = sys.executable
    run(py, "library/build.py", "--check")
    run(py, "-m", "unittest", "discover", "-s", "tests", "-v")
    node = find("node")
    for file in ("tests/desktop.mjs", "library/tests/web.test.js"):
        run(node, file)
    for file in [*Path("library").rglob("*.js"), *Path("components/icons").glob("*.mjs")]:
        run(node, "--check", file, quiet=True)
    for name in ("toggle", "pi-prompt"):
        run(find("bash"), "-n", Path("components/launcher") / name)
    if not args.all:
        print("Core checks passed. Use --all for the desktop toolchain and browser checks.")
        return

    validator = shutil.which("omarchy-plugin-validate")
    if validator:
        import install
        manifests = sorted(Path("components/plugins").glob("*/manifest.json"))
        for manifest in manifests:
            run(validator, manifest.parent, quiet=True)
        print("Omarchy validated", len(manifests), "plugin manifests.")
        if (install.SYSTEM / "shell/plugins/lock/manifest.json").is_file():
            # The lock is only a template until it is paired with this
            # machine's native service and view. Validate the assembled tree.
            with tempfile.TemporaryDirectory() as home:
                tx = install.Install(home)
                for name, spec in install.plugin_files(tx, "fibly.lock").items():
                    path = tx.path(name)
                    path.parent.mkdir(parents=True, exist_ok=True)
                    path.write_bytes(tx.data(spec))
                run(validator, Path(home) / install.lockscreen.PLUGIN, quiet=True)
                print("Omarchy validated the locally assembled lock.")
    else:
        print("Omarchy's optional host validator is unavailable. Only the bundled manifest checks ran.")
    for path in sorted(Path("components/hyprland").glob("*.lua")):
        run(find("luac"), "-p", path)
    run(py, "scripts/shaders.py", "--check")
    compiler = find("qmlcachegen", "qmlcachegen6")
    files = sorted(f for f in Path("components").rglob("*") if f.suffix in {".qml", ".js"})
    with tempfile.TemporaryDirectory() as folder:
        for file in files:
            out = Path(folder) / (file.name + "c")
            run(compiler, "--only-bytecode", "-o", out, file, quiet=True)
    print("Bytecode compilation passed for", len(files), "desktop QML and JavaScript files.")
    run(find("qmllint", "qmllint6"), "--max-warnings", "0", "-i", "library/qml/qmldir", *sorted(Path("library").rglob("*.qml")))
    for file in ("tests/Launcher.qml", "tests/BarGeometry.qml", "library/tests/Smoke.qml"):
        run(find("qml6", "qml"), file, qml=True)
    run(py, "tests/clock.py", find("qml6", "qml"), qml=True)
    run(py, "tests/lens.py", find("qml6", "qml"), qml=True)
    run(find("qmltestrunner", "qmltestrunner6"), "-input", "library/tests/tst_Focus.qml", qml=True)
    run(py, "library/tests/native.py", qml=True)
    run(py, "library/tests/browser.py", "--verify-qml", find("qml6", "qml"), *([args.browser] if args.browser else []))
    run(py, "library/tests/browser.py", "--webgl", *([args.browser] if args.browser else []))
    print("All automated checks passed. See docs/VALIDATION.md for session and visual checks.")


if __name__ == "__main__":
    main()
