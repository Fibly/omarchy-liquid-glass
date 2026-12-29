import QtQuick 6.11
import Quickshell

// The Glass Bar normally publishes the active colors. In a modular setup
// without that bar, one small watcher supplies all installed surfaces.
Item {
    visible: false
    Wallpaper {
        active: true
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state")
            + "/omarchy/current/background"
    }
}
