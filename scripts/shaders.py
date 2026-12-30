#!/usr/bin/env python3
"""Rebuild or verify Qt Quick shader packages with Qt Shader Tools."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SHADERS = ("components/plugins/fibly.background/Liquid.frag",
           "components/plugins/fibly.image-picker/Round.frag",
           "library/qml/GlassLens.frag")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="rebuild in a temporary directory and compare byte-for-byte")
    args = parser.parse_args()
    qsb = os.environ.get("QSB_BIN") or shutil.which("qsb") or shutil.which("qsb6") or "/usr/lib/qt6/bin/qsb"
    if not os.access(qsb, os.X_OK):
        sys.exit("Install Qt Shader Tools or set QSB_BIN to the path to qsb.")
    subprocess.run([qsb, "--version"], check=True)
    with tempfile.TemporaryDirectory() as out:
        builds = {}
        for name in SHADERS:
            source = ROOT / name
            target = source.with_suffix(".frag.qsb")
            build = Path(out) / target.name
            subprocess.run([qsb, "--glsl", "100 es,120,150", "-o", build, source], check=True)
            if not build.stat().st_size:
                sys.exit(f"Empty shader package for {source.name}")
            builds[target] = build.read_bytes()
        for target, data in builds.items():
            if args.check:
                if target.read_bytes() != data:
                    sys.exit(f"{target.name} differs. Check source and Qt Shader Tools version (release uses 6.12.1).")
                print("Verified", target.name)
            else:
                target.write_bytes(data)
                print("Built", target.name)


if __name__ == "__main__":
    main()
