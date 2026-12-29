"""Exercise the packaged desktop sampler, native color reader and Qt panel together."""
from colorsys import rgb_to_hsv
import json
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory


HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]


def run():
    compiler = shlex.split(os.environ.get("CXX") or "c++")
    for exe in (compiler[0], "pkg-config", "magick"):
        if not shutil.which(exe):
            sys.exit(f"Missing {exe}. See docs/VALIDATION.md.")
    flags = subprocess.check_output(
        ["pkg-config", "--cflags", "--libs", "Qt6Gui", "Qt6Qml", "Qt6Test"], text=True
    )
    with TemporaryDirectory(prefix="glass-bridge-") as folder:
        binary = Path(folder) / "palette-test"
        subprocess.run([*compiler, "-std=c++17", "-fPIC", "-Wall", "-Wextra",
                        str(HERE / "Palette.cpp"), "-o", str(binary), *shlex.split(flags)], check=True)
        env = dict(os.environ, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
                   XDG_STATE_HOME=folder, XDG_RUNTIME_DIR=folder, QML_DISABLE_DISK_CACHE="1")
        background = Path(folder) / "omarchy/current/background"
        background.parent.mkdir(parents=True)
        colors = []
        for name, low, high in (("1-first-light", 0, 32), ("2-aurora-ribbons", 86, 145)):
            background.unlink(missing_ok=True)
            background.symlink_to(ROOT / "backgrounds" / (name + ".jpg"))
            result = subprocess.check_output(
                [sys.executable, str(ROOT / "components/common/wallpaper.py"), str(background)],
                env=env, text=True, timeout=20
            )
            data = (Path(folder) / "omarchy-glass-active.json").read_text()
            palette = json.loads(data)
            if json.loads(result) != palette or not palette:
                sys.exit(f"{name} failed to publish its active palette")
            hue, saturation, value = rgb_to_hsv(*(v / 255 for v in bytes.fromhex(palette["flash"][1:])))
            if not (low <= hue * 360 <= high and saturation > .55 and value > .70):
                sys.exit(f"{name} unexpectedly lost its vivid highlight")
            colors.append(data)
        subprocess.run([str(binary), str(HERE), *colors], check=True, env=env, timeout=20)


if __name__ == "__main__":
    run()
