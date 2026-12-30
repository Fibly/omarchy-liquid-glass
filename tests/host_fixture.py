"""A packaging fixture, with no lock system or authentication implementation."""
import json


def native_view(system):
    folder = system / "shell/plugins/lock"
    folder.mkdir(parents=True, exist_ok=True)
    manifest = {
        "schemaVersion": 1,
        "id": "omarchy.lock", "kinds": ["service"], "keepLoaded": True,
        "entryPoints": {"service": "Service.qml"},
        "omarchy": {"capabilities": ["authentication"]},
    }
    (folder / "manifest.json").write_text(json.dumps(manifest))
    (folder / "Service.qml").write_text("import QtQuick\nItem { LockView {} }\n")
    (folder / "LockView.qml").write_text(
        "import QtQuick\nItem { property bool loadBackground: false\n"
        "readonly property int fieldHeight: 67\n"
        "readonly property bool errorState: false\n"
        "readonly property var inputBorderSpec: null\n"
        'Item { objectName: "lockWallpaper" }\n'
        'Text { objectName: "fingerprintUnavailableNotice" }\n'
        "BorderSurface {} }\n")
    (folder / "FingerprintModel.js").write_text("// packaging fixture\n")
    return folder
