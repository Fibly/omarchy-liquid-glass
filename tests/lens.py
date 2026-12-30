"""Check the installer’s actual lens on a passive background. No auth or input."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import tomllib
from unittest.mock import patch

from host_fixture import native_view

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(ROOT / "scripts"))
import install


def stage(work):
    host = work / "mock"
    native_view(host)
    tx = install.Install(work)
    with patch.object(install, "SYSTEM", host):
        payload = install.plugin_files(tx, "fibly.lock")
    for path, spec in payload.items():
        file = tx.path(path)
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_bytes(tx.data(spec))
    plugin = work / install.lockscreen.PLUGIN
    manifest = json.loads((plugin / "manifest.json").read_text())
    base = (plugin / manifest["entryPoints"]["service"]).parent
    colors = tomllib.loads((ROOT / "shell.toml").read_text())["lock"]
    shutil.copy(HERE / "LensAppearance.qml", base)
    (base / "SystemLockView.qml").write_text("""
import QtQuick 6.11
import qs.Commons as Commons
import qs.Ui as Ui
Item {
    id: view
    property bool errorState: false
    property bool loadBackground: true
    readonly property int fieldHeight: 67
    readonly property var inputBorderSpec: ({native:true, failed: errorState})
    property real travel: 0
    property url picture
    property alias photo: paper
    property alias panel: frame
    property alias reader: reader
    property alias prompt: label
    Item {
        anchors.fill: parent
        Item {
            id: media
            objectName: "lockWallpaper"
            property alias current: paper
            readonly property bool ready: view.loadBackground && paper.status === Image.Ready
            anchors.fill: parent
            Image { id: paper; anchors.fill: parent; source: view.loadBackground ? view.picture : "" }
        }
        Ui.BorderSurface {
            id: frame
            width: 381
            height: view.fieldHeight
            anchors.centerIn: parent
            radius: 16
            clip: true
            borderSpec: view.inputBorderSpec
            transform: Translate { x: view.travel }
            color: Commons.Color.lock.background
            Text {
                id: label
                width: frame.width - 118
                height: frame.height - 4
                anchors.centerIn: parent
                font.pixelSize: 30
                elide: Text.ElideRight
                text: Commons.I18n.t("lock.enterPassword")
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                color: "transparent"
            }
        }
        Text {
            id: reader
            objectName: "fingerprintUnavailableNotice"
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: frame.bottom
            anchors.topMargin: 18
            font.pixelSize: 18
            text: "A long reader unavailable notice needs space in every locale"
        }
    }
}
""")
    ui = base / "qs/Ui"
    ui.mkdir(parents=True)
    (ui / "qmldir").write_text("module qs.Ui\nBorderSurface 1.0 BorderSurface.qml\n")
    (ui / "BorderSurface.qml").write_text(
        "import QtQuick\nRectangle { property var borderSpec: ({native: true}) }\n")
    commons = base / "qs/Commons"
    commons.mkdir(parents=True)
    color = ('property color accent: "#cbb6fa"\nproperty bool solid: false\n'
             'property var lock: ({background: Qt.alpha("' + colors["background"]
             + '", solid ? 1 : ' + str(colors["background-alpha"]) + ')})')
    types = {"Color": color, "Style": "property real fontScale: 1\nproperty var font: ({heading: 18})",
             "I18n": 'property string formatLocale: "en-US"\nfunction t(key) { return "Saisir le mot de passe" }',
             "Border": "function flat(color, width) { return { native:false } }"}
    with (commons / "qmldir").open("w") as module:
        module.write("module qs.Commons\n")
        for name, prop in types.items():
            module.write(f"singleton {name} 1.0 {name}.qml\n")
            (commons / f"{name}.qml").write_text(
                "pragma Singleton\nimport QtQuick 6.11\nQtObject { " + prop + " }\n")
    for label in ("white", "black", "bands"):
        if label == "bands":
            pixels = bytes(248 if (x - y // 2) % 80 < 40 else 7 for y in range(360)
                           for x in range(640) for _ in range(3))
        else:
            pixels = bytes([255 if label == "white" else 0]) * (640*360*3)
        (base / f"in-{label}.ppm").write_bytes(b"P6\n640 360\n255\n" + pixels)
    return base, colors


def read(path):
    header, size, maximum, body = path.read_bytes().split(b"\n", 3)
    assert header == b"P6" and size == b"640 360" and maximum == b"255"
    assert len(body) == 640*360*3
    def sample(x, y):
        i = 3 * (x + 640*y)
        return body[i:i+3]
    return sample


def luminance(rgb):
    def linear(c):
        s = c / 255
        return s / 12.92 if s <= .04045 else ((s + .055) / 1.055)**2.4
    return sum(w * linear(c) for w, c in zip((.2126,.7152,.0722), rgb))


def analyze(base, colors):
    pixels = {k: read(base / f"{k}.ppm") for k in ("white","black","failure","bands","restore")}
    ratios = []
    for label, roles in [("white", ("text", "placeholder", "text-error")), ("failure", ("text-error",))]:
        # Include the full type band plus the reader slot. The rim sits outside it.
        samples = [pixels[label](x, y) for y in range(166, 195, 2) for x in range(150, 490, 2)]
        maximum = max(map(luminance, samples))
        ratios.extend((luminance(bytes.fromhex(colors[role][1:])) + .05)/(maximum + .05) for role in roles)
        if label == "white":
            tint = bytes.fromhex(colors["selection"][1:])
            a = colors["selection-alpha"]
            background = max(luminance([c*a + p*(1-a) for c,p in zip(tint,pixel)]) for pixel in samples)
            ratios.append((luminance(bytes.fromhex(colors["text"][1:]))+.05)/(background+.05))
    assert min(ratios) >= 4.5, ("lens contrast", ratios)
    for label in ("bands", "restore"):
        def light(x, y):
            return sum(pixels[label](x,y)) / 3
        # Measure a broad light and dark stripe inside the field, then trace
        # the bright-to-dark boundary where it curves near the upper rim.
        row = [light(x,180) for x in range(190,450)]
        span = max(row)-min(row)
        assert span >= 38, ("wallpaper hidden", label, span)
        def transition(y):
            center = 240 + y/2 + 40
            line = list(range(int(center)-15, int(center)+16))
            return max(line, key=lambda x:light(x-2,y)-light(x+2,y)) - center
        mid, lip = transition(180), transition(150)
        assert abs(mid) <= 4 and abs(lip-mid) >= 2, ("missing refraction", mid, lip)
    # Changing the instance must never stack a native border over the lens.
    assert (base / "cached.ppm").read_bytes() == (base / "bands.ppm").read_bytes(), "reloaded lens changed"
    dark = pixels["black"]
    assert max(sum(dark(182,y)) for y in range(146,151)) > sum(dark(182,180))+100, "missing rim"
    print(f"PASS installed wallpaper lens, span {span:.1f}, bend {abs(lip-mid):.1f} px, "
          f"minimum type contrast {min(ratios):.2f} to 1")


def main():
    qml = sys.argv[1] if len(sys.argv) > 1 else shutil.which("qml6") or "qml"
    with tempfile.TemporaryDirectory(prefix="glass-lens-") as folder:
        work = Path(folder)
        base, colors = stage(work)
        for software in (True, False):
            env = dict(os.environ, HOME=folder, XDG_RUNTIME_DIR=folder, QT_SCALE_FACTOR="1",
                       QT_QPA_PLATFORMTHEME="generic", QT_FORCE_STDERR_LOGGING="1", QML_DISABLE_DISK_CACHE="1")
            args = [qml, "-I", str(base), "LensAppearance.qml"]
            if software:
                env.update(QT_QUICK_BACKEND="software", QT_QPA_PLATFORM="offscreen")
                args.extend(["--", "software"])
            else:
                env.pop("QT_QUICK_BACKEND",None)
                env.update(QT_QPA_PLATFORM="xcb", LIBGL_ALWAYS_SOFTWARE="1", QSG_RHI_BACKEND="opengl")
                args = ["xvfb-run", "-a", *args]
            result = subprocess.run(args, cwd=base, env=env, capture_output=True, text=True, timeout=20)
            log = result.stdout + result.stderr
            if result.returncode or any(w in log for w in ("Binding loop","Error","Unable to","non-bindable",
                                                            "Cannot assign","is not a type","Failed to")):
                sys.exit(log or f"QML exited with status {result.returncode}")
            if software:
                print("PASS software fallback with single tint and restored native outline")
            else:
                analyze(base, colors)
                # An explicitly broken bundle must keep the native field.
                (base / "GlassLens.frag.qsb").unlink()
                missing = subprocess.run([*args, "--", "absent"], cwd=base, env=env,
                                         capture_output=True, text=True, timeout=20)
                report = missing.stdout + missing.stderr
                if missing.returncode or "Lens test" in report:
                    sys.exit(report or "Missing shader left an invalid field")
                print("PASS cached lens matches first frame and missing shader restores native paint")


if __name__ == "__main__":
    main()
