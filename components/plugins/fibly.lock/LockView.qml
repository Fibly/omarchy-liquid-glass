pragma ComponentBehavior: Bound
import QtQuick 6.11

// SystemLockView is the host's own LockView.qml, copied without edits.
// The accessory takes no input and occupies only the space above the field.
// Load it independently so the native view doesn't depend on the clock.
SystemLockView {
    id: view
    Loader {
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width
        height: Math.max(0, Math.floor((view.height - view.fieldHeight) / 2) - 18)
        active: view.loadBackground && height >= 94 && width >= 260
        enabled: false
        source: "LockClock.qml"
        onLoaded: {
            // Limit the look-up to the stock background's named media.
            // If its structure changes the clock keeps a local tint.
            for (const surface of view.children) {
                for (const media of surface.children) {
                    if (media.objectName === "lockWallpaper") {
                        item.wallpaper = media
                        return
                    }
                }
            }
        }
    }
}
