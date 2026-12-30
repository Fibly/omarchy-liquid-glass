"""Instantiate the actual Qt snippets from Markdown and the offline copy buttons."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

LIBRARY = Path(__file__).resolve().parents[1]
DOCS = LIBRARY.parent / "docs"


def examples(page):
    return re.findall(r"^```qml\n(.*?)^```", (DOCS / page).read_text(encoding="utf-8"), re.M | re.S)


def verify(qml, copied):
    style = examples("STYLE.md")
    layouts = examples("PATTERNS.md")
    if len(copied) < 6 or len(style) < 2 or not layouts:
        raise ValueError("Missing Qt examples")
    with tempfile.TemporaryDirectory(prefix="glass-guide-") as scratch:
        root = Path(scratch)
        shutil.copytree(LIBRARY / "qml", root / "qml")
        env = dict(os.environ, HOME=scratch, XDG_RUNTIME_DIR=scratch, QT_QPA_PLATFORM="offscreen",
                   QT_QUICK_BACKEND="software", QML_DISABLE_DISK_CACHE="1", QT_FORCE_STDERR_LOGGING="1")
        for name in ("DISPLAY", "WAYLAND_DISPLAY", "DBUS_SESSION_BUS_ADDRESS"):
            env.pop(name, None)
        for index, source in enumerate([*copied, *style, *layouts]):
            imports, body = 'import QtQuick\nimport "qml" as FG\n', source
            if source.startswith("import "):
                header, body = source.split("\n\n", 1)
                imports = header + "\n"
            markup = imports + """
Window {
    id: exampleWindow
    visible: true
    width: 440
    height: 420
    QtObject {
        id: desktopGlass
        readonly property var tones: ({ accent: "#83dfef" })
    }
    Item {
        id: host
        width: 440
        height: 420
        """ + body + """
    }
    Timer {
        interval: 45
        running: true
        repeat: true
        property var widths: [320,390,391,398]
        property int step: 0
        onTriggered: {
            const demo = host.children[0]
            if (!demo || !demo.visible || demo.width <= 0 || demo.width > host.width
                    || demo.height <= 0 || demo.height > host.height) {
                console.error("Invalid guide geometry")
                Qt.exit(1)
                return
            }
            """ + ("""
            if (Math.abs(demo.x + demo.width / 2 - host.width / 2) > .51
                || demo.width !== Math.min(host.width - 32, 366)
                || body.x !== 18 || demo.width - body.width - body.x !== 18
                || body.children[0].width !== body.width) {
                console.error("Misaligned guide panel", host.width)
                Qt.exit(1)
                return
            }
            if (step < widths.length) {
                host.width = widths[step++]
                return
            }
            """ if source in layouts else "") + """
            Qt.quit()
        }
    }
}
"""
            scene = root / f"Example{index}.qml"
            scene.write_text(markup, encoding="utf-8")
            check = subprocess.run([qml, scene.name], cwd=root, env=env,
                                   text=True, capture_output=True, timeout=12)
            log = check.stdout + check.stderr
            if check.returncode or re.search(r"error|binding loop|failed to load|unable to assign|cannot assign|is not a type",
                                             log, re.I):
                # A missing optional platform portal is expected in an isolated session.
                log = "\n".join(line for line in log.splitlines() if "org.freedesktop.portal.Settings.ReadAll" not in line)
                if log.strip() or check.returncode:
                    raise SystemExit(f"Qt example {index} failed ({check.returncode})\n{log}\n{source}")
    print(f"PASS {len(copied)} copied Qt components and {len(style)+len(layouts)} guide examples")
