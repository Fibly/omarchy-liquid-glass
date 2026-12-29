import QtQuick 6.11
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

QtObject {
    id: colors
    property var tones: ({})
    property color glow: tones.glow || Commons.Color.accent
    property color flash: tones.flash || glow
    property color reflection: tones.reflection || "#bddaff"
    property color accent: tones.accent || Commons.Color.accent
    Behavior on glow { ColorAnimation { duration: Style.duration(275) } }
    Behavior on flash { ColorAnimation { duration: Style.duration(250) } }
    Behavior on reflection { ColorAnimation { duration: Style.duration(275) } }
    Behavior on accent { ColorAnimation { duration: Style.duration(275) } }
    property FileView current: FileView {
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "") + "/omarchy-glass-active.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { colors.tones = JSON.parse(text()) || {} }
            catch (_) { colors.tones = {} }
        }
        onLoadFailed: colors.tones = ({})
    }
}
