"""Build a version-matched, per-user Folio from a pinned upstream tree."""
import argparse
import hashlib
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import tarfile
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "components/files"
URL = "https://github.com/omacom/folio.git"
VERSION = "0.8.7"
COMMIT = "ade02c9c91021435c20a1cafc5770debaf6e97b7"
BINARY = ".local/lib/omarchy-liquid-glass/folio"
RUNNER = ".local/bin/folio"
SERVICES = ".local/share/dbus-1/services/"
DBUS = {
    "org.freedesktop.FileManager1": "--file-manager-service",
    "org.freedesktop.impl.portal.desktop.folio": "chooser",
}


def inputs():
    """Only presentation sources are added alongside the pinned diff."""
    assets = {"glasspalette.h": ROOT / "library/qt/glasspalette.h",
              "liquid/GlassPanel.qml": ROOT / "library/qml/GlassPanel.qml",
              "liquid/Tokens.qml": ROOT / "library/qml/Tokens.qml"}
    for name in ("FilesGroup", "FilesHighlight", "FilesSheet", "FilesWindow"):
        assets[name + ".qml"] = SRC / (name + ".qml")
    return assets


def recipe():
    digest = hashlib.sha256()
    for path in [Path(__file__), SRC / "folio.patch", *inputs().values()]:
        if not path.is_file() or path.is_symlink():
            raise ValueError(f"Missing or unexpected Files source at {path}")
        digest.update(hashlib.sha256(path.read_bytes()).digest())
    return digest.hexdigest()


def package():
    result = subprocess.run(["pacman", "-Q", "folio"], text=True, capture_output=True)
    revision = result.stdout.strip().removeprefix("folio ")
    if result.returncode or revision.split("-")[0] != VERSION or "/" in revision:
        raise ValueError(f"Files supports the installed Omarchy folio {VERSION} package. "
                         "Keep the current system version and leave files unselected.")
    marker = Path("/var/lib/pacman/local") / ("folio-" + revision) / "desc"
    if not marker.is_file() or not os.access("/usr/bin/folio", os.X_OK):
        raise ValueError("The standard Omarchy Folio installation is required.")
    return marker


def prerequisites():
    package()
    subprocess.run(["pkg-config", "--print-errors", "--exists", "Qt6Core >= 6.11", "Qt6Gui",
                    "Qt6Qml", "Qt6Quick", "Qt6QuickControls2", "Qt6DBus", "Qt6Concurrent",
                    "Qt6Network", "fontconfig", "gio-2.0", "gio-unix-2.0", "wayland-client",
                    "zlib"], check=True)


def check_source(source):
    """Validate the selected tree during preflight, before starting CMake."""
    source = Path(source).expanduser().resolve(strict=True)
    git = ["git", "--no-replace-objects", "-C", source]
    rev = subprocess.run([*git, "rev-parse", "--verify", "--quiet", COMMIT + "^{commit}"],
                         text=True, capture_output=True)
    if rev.returncode or rev.stdout.strip() != COMMIT:
        raise ValueError(f"Folio checkout must contain the v{VERSION} commit {COMMIT}.")
    return git


def prepare(work, source=None):
    """Export the pinned commit only. Do not run a checkout's working files."""
    if source is None:
        source = work / "source"
        subprocess.run(["git", "clone", "--quiet", "--no-checkout", "--depth=1",
                        "--single-branch", "--branch", "v" + VERSION, URL, source], check=True)
    git = check_source(source)
    tree = work / "folio"
    tree.mkdir()
    with tempfile.TemporaryFile() as archive:
        subprocess.run([*git, "archive", "--format=tar", COMMIT], stdout=archive, check=True)
        archive.seek(0)
        with tarfile.open(fileobj=archive) as tar:
            tar.extractall(tree, filter="data")
    if (tree / "LICENSE").read_bytes() != (ROOT / "licenses/Folio-MIT.txt").read_bytes():
        raise ValueError("Unexpected upstream license.")
    # TMPDIR can be inside another Git working tree. Keep all patch paths
    # rooted at this export, even if its parent has its own .git directory.
    subprocess.run(["git", "apply", "--whitespace=error", SRC / "folio.patch"], cwd=tree,
                   env={**os.environ, "GIT_CEILING_DIRECTORIES": str(tree.parent.resolve())}, check=True)
    if "background: FilesWindow" not in (tree / "src/Main.qml").read_text():
        raise ValueError("Files patch did not apply to the exported sources.")
    (tree / "src/liquid").mkdir()
    for name, src in inputs().items():
        shutil.copyfile(src, tree / "src" / name)
    (tree / "src/liquid/qmldir").write_text("singleton Tokens 1.0 Tokens.qml\nGlassPanel 1.0 GlassPanel.qml\n")
    # Qt embeds file times in its resource table. Use the timestamp from
    # Git's archive for patched sources and copied assets as well.
    stamp = (tree / "LICENSE").stat().st_mtime_ns
    for path in (tree / "src").rglob("*"):
        if path.is_file() and not path.is_symlink():
            os.utime(path, ns=(stamp, stamp))
    return tree


def compile_files(work, source=None, tests=False):
    tree = prepare(work, source)
    out = work / "build"
    env = dict(os.environ)
    env.setdefault("SOURCE_DATE_EPOCH", str(int((tree / "LICENSE").stat().st_mtime)))
    if tests:
        shutil.copyfile(ROOT / "tests/FilesTheme.cpp", tree / "tests/FilesTheme.cpp")
        with (tree / "CMakeLists.txt").open("a") as cmake:
            cmake.write("\nfolio_add_test(NAME test_liquid_glass SOURCES tests/FilesTheme.cpp)\n")
    subprocess.run(["cmake", "-S", tree, "-B", out, "-DCMAKE_INSTALL_PREFIX=/usr",
                    "-DCMAKE_BUILD_TYPE=Release", "-DBUILD_TESTING=" + ("ON" if tests else "OFF")],
                   env=env, check=True)
    jobs = os.environ.get("CMAKE_BUILD_PARALLEL_LEVEL") or str(min(4, os.cpu_count() or 1))
    subprocess.run(["cmake", "--build", out, "--parallel", jobs], env=env, check=True)
    binary = out / "folio"
    subprocess.run([binary, "--help"], check=True, stdout=subprocess.DEVNULL)
    if tests:
        profile = work / "test-home"
        profile.mkdir(mode=0o700)
        # Keep file operations on the same filesystem as the selected
        # build scratch directory, including when /tmp is a ramdisk.
        env = {"HOME": str(profile), "TMPDIR": tempfile.gettempdir(),
               "USER": os.environ.get("USER", "desktop"), "LANG": "C.UTF-8",
               "PATH": "/usr/bin:/bin", "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software",
               "XDG_RUNTIME_DIR": str(profile), "GSETTINGS_BACKEND": "memory", "GIO_USE_VFS": "local",
               "DBUS_SYSTEM_BUS_ADDRESS": f"unix:path={profile}/no-system-bus"}
        subprocess.run(["dbus-run-session", "--", "ctest", "--test-dir", out,
                        "--no-tests=error", "--output-on-failure", "-j", "3"], env=env, check=True)
    return binary


def payload(tx, refresh=True):
    """Plan first. Build only after the installer has checked for conflicts."""
    stamp = recipe()
    previous = tx.before.get("filesBuild", {})
    if previous and not refresh:
        # Never start a network build as a side effect of adding/removing
        # another component. Keep these exact files until the next refresh.
        names = {BINARY, RUNNER, *(SERVICES + name + ".service" for name in DBUS)}
        return {name: entry["installed"] for name, entry in tx.before["files"].items()
                if name in names or name.startswith(".local/share/licenses/omarchy-liquid-glass/files/")}
    marker = str(package())
    if previous.get("recipe") == stamp and previous.get("package") == marker:
        target = tx.before["files"][BINARY]["installed"]
    else:
        target = {"build": stamp, "mode": 0o755}
    tx.after["filesBuild"] = {"recipe": stamp, "package": marker}
    # Keep the process basename 'folio' for Omarchy's open-terminal-here.
    # No package process or version check runs on the hot path.
    launcher = f"""#!/bin/sh
app="$HOME/{BINARY}"
if [ "$FIBLY_FILES_STOCK" != 1 ] && [ -f {shlex.quote(marker)} ] && [ -x "$app" ]; then
    exec "$app" "$@"
fi
exec /usr/bin/folio "$@"
"""
    result = {BINARY: target, RUNNER: tx.blob(launcher.encode(), 0o755)}
    path = str(tx.home / RUNNER)
    if any(char in path for char in "\n\r\\"):
        raise ValueError("Unsupported home path for D-Bus service activation.")
    for name, option in DBUS.items():
        service = f"[D-BUS Service]\nName={name}\nExec={shlex.quote(path)} {option}\n"
        result[SERVICES + name + ".service"] = tx.blob(service.encode())
    for src, dest in [("licenses/Folio-MIT.txt", "Folio-MIT.txt"), ("LICENSE", "LICENSE")]:
        result[".local/share/licenses/omarchy-liquid-glass/files/" + dest] = tx.blob((ROOT / src).read_bytes())
    return result


def pending(tx):
    change = tx.changes.get(BINARY)
    return bool(change and change[1] and "build" in change[1])


def build_pending(tx, source):
    if not pending(tx):
        return
    key = tx.after["filesBuild"]
    with tempfile.TemporaryDirectory(prefix="liquid-glass-files-") as folder:
        data = compile_files(Path(folder), source).read_bytes()
    if recipe() != key["recipe"] or str(package()) != key["package"]:
        raise ValueError("Files sources or the system package changed during the build. Recheck the plan.")
    # Recheck the pre-build snapshot in transaction.commit before publication.
    spec = tx.blob(data, 0o755)
    tx.changes[BINARY] = (tx.changes[BINARY][0], spec)
    tx.after["files"][BINARY]["installed"] = spec


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Build Files and run Folio's own tests without installing it.")
    parser.add_argument("--source", type=Path, help="existing Git checkout with the pinned Folio commit")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="liquid-glass-files-check-") as folder:
        compile_files(Path(folder), args.source, tests=True)
