import QtQuick 6.11
import Quickshell.Io

QtObject {
    id: wall
    required property string path
    required property bool active
    property var colors: ({})
    property string loaded: ""
    property string loading: ""
    property double checkedAt: 0

    // Let a burst of symlink replacements settle, including events arriving
    // while stat or the image decoder is still running.
    function check() {
        if (extract.running || signature.running) {
            settle.restart()
            return
        }
        checkedAt = Date.now()
        signature.running = true
    }
    function fallback() {
        loaded = ""
        colors = ({})
    }
    Component.onCompleted: check()
    // The watcher handles normal changes immediately. Check for edits to the
    // symlink target after opening, without spawning a process on every toggle.
    onActiveChanged: if (active && (!loaded || !changes.running || Math.abs(Date.now() - checkedAt) > 30000)) settle.restart()

    property Process changes: Process {
        command: ["inotifywait", "-mq", "-e", "create,moved_to,moved_from,delete,attrib,close_write",
                  "--format", "%f", "--", wall.path.slice(0,wall.path.lastIndexOf("/"))]
        running: true
        stdout: SplitParser {
            onRead: data => { if (data.trim() === "background") settle.restart() }
        }
    }
    property Timer settle: Timer {
        interval: 140
        onTriggered: wall.check()
    }
    property Process signature: Process {
        command: ["stat", "-Lc", "%d:%i:%s:%y:%z", "--", wall.path]
        stdout: StdioCollector {
            onStreamFinished: {
                if (settle.running) return
                const id = text.trim()
                if (!id) { wall.fallback(); return }
                if (wall.loaded === id) return
                wall.loading = id
                extract.running = true
            }
        }
    }
    property Process extract: Process {
        command: ["/usr/bin/python3", decodeURIComponent(Qt.resolvedUrl("wallpaper.py").toString().slice(7)), wall.path]
        stdout: StdioCollector {
            onStreamFinished: {
                if (settle.running) return
                let sample
                try { sample = JSON.parse(text) } catch (_) { sample = null }
                if (sample?.stale) { settle.restart(); return }
                if (!sample?.glow) { wall.fallback(); return }
                wall.colors = sample
                wall.loaded = wall.loading
            }
        }
    }
}
