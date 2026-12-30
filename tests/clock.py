"""Exercise only the clock and its available space. No Omarchy process or input."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

TESTS = Path(__file__).resolve().parent
SOURCE = TESTS.parent / "components/plugins/fibly.lock"


def check(qml):
    with tempfile.TemporaryDirectory(prefix="glass-clock-") as root:
        work = Path(root)
        for name in ("LockClock.qml", "LockView.qml"):
            shutil.copyfile(SOURCE / name, work / name)
        shutil.copyfile(TESTS / "ClockLayout.qml", work / "ClockLayout.qml")
        # Only the geometry and the named background of the host view.
        (work / "SystemLockView.qml").write_text("""
import QtQuick 6.11
import QtQuick.Effects
Item {
    readonly property int fieldHeight: 67
    property bool loadBackground: true
    property alias backdrop: media
    Item {
        anchors.fill: parent
        Item { id: media; anchors.fill: parent; objectName: "lockWallpaper" }
        MultiEffect { source: media; anchors.fill: parent }
    }
}
""")
        commons = work / "qs/Commons"
        commons.mkdir(parents=True)
        registry = Path(os.getenv("OMARCHY_PATH") or "/usr/share/omarchy") / "default/i18n/locales.json"
        formats = {"en-US", "de-DE", "fr-FR", "pt-BR", "ar-EG", "ko-KR", "ja-JP", "ta-LK",
                   "bn-BD", "hi-IN", "si-LK"}
        if registry.is_file():
            formats.update(entry["formatLocale"] for entry in json.loads(registry.read_text()).values())
        types = {"Color": 'property color accent: "#cbb6fa"', "Style": "property real fontScale: 1",
                 "I18n": 'property string formatLocale: "en-US"\nreadonly property var formats: '
                         + json.dumps(sorted(formats))}
        with (commons / "qmldir").open("w") as module:
            module.write("module qs.Commons\n")
            for name, prop in types.items():
                module.write(f"singleton {name} 1.0 {name}.qml\n")
                (commons / f"{name}.qml").write_text(
                    "pragma Singleton\nimport QtQuick 6.11\nQtObject { " + prop + " }\n")
        env = dict(os.environ, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
                   QT_QPA_PLATFORMTHEME="generic", QT_FORCE_STDERR_LOGGING="1", QML_DISABLE_DISK_CACHE="1")
        subprocess.run([qml, "-I", work, work / "ClockLayout.qml"], env=env, check=True, timeout=30)


if __name__ == "__main__":
    check(sys.argv[1] if len(sys.argv) == 2 else "qml6")
