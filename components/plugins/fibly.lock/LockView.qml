pragma ComponentBehavior: Bound
import QtQuick 6.11

// SystemLockView is the host's own LockView.qml, copied without edits.
// Each visual loads independently. Neither can take focus or receive input.
SystemLockView {
    id: view
    function backdropItem() {
        for (const surface of view.children) {
            for (const media of surface.children) {
                if (media.objectName === "lockWallpaper") return media
            }
        }
        return null
    }
    Loader {
        id: clock
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width
        height: Math.max(0, Math.floor((view.height - view.fieldHeight) / 2) - 18)
        active: view.loadBackground && height >= 94 && width >= 260
        enabled: false
        source: "LockClock.qml"
        onLoaded: item.wallpaper = view.backdropItem()
    }
    // Keep one paint binding for the field lifetime. During wallpaper
    // replacement or a resize the native border can change independently.
    Loader {
        enabled: false
        active: "inputBorderSpec" in view
        source: "LockLens.qml"
        onLoaded: {
            item.nativeBorder = Qt.binding(() => view.inputBorderSpec)
            item.typeface = Qt.binding(() => clock.item?.typeface ?? "Adwaita Sans")
            item.invalid = Qt.binding(() => view.errorState)
            item.useImage = Qt.binding(() => !!clock.item && !!clock.item.wallpaper)
            item.media = view.backdropItem()
        }
    }
}
