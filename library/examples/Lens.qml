pragma ComponentBehavior: Bound
import QtQuick 6.11
import "../qml" as FG

// qml6 library/examples/Lens.qml
Window {
    id: gallery
    width: 720
    height: 456
    minimumWidth: 260
    minimumHeight: 300
    visible: true
    color: FG.Tokens.colorDeep
    title: qsTr("Wallpaper lens")

    Image {
        id: artwork
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        source: "horizon.svg"
        sourceSize: Qt.size(1440, 940)
    }
    Rectangle { anchors.fill: parent; color: "#b5090f1e" }
    Item {
        id: plate
        anchors.centerIn: parent
        width: Math.min(FG.Tokens.sizeLockWidth, parent.width - 2 * FG.Tokens.spaceLg)
        height: FG.Tokens.sizeLockHeight
        Rectangle {
            anchors.fill: parent
            visible: !lens.ready
            radius: lens.radius
            color: opaque.checked ? FG.Tokens.colorBase : Qt.alpha(FG.Tokens.colorBase, FG.Tokens.alphaField)
            border.width: 1
            border.color: Qt.alpha(FG.Tokens.colorRim, .72)
        }
        FG.GlassLens {
            id: lens
            anchors.fill: parent
            wallpaper: artwork
            solid: opaque.checked
        }
        Text {
            anchors.centerIn: parent
            width: parent.width - 2 * FG.Tokens.spaceLg
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            font.family: FG.Tokens.fontSans
            font.pixelSize: FG.Tokens.typeTitle
            font.weight: Font.Medium
            color: FG.Tokens.colorText
            text: qsTr("Last light on the lake")
        }
    }
    FG.GlassSwitch {
        id: opaque
        anchors.top: plate.bottom
        anchors.topMargin: FG.Tokens.spaceXl
        anchors.horizontalCenter: parent.horizontalCenter
        text: qsTr("Solid surface")
        focus: true
    }
    Shortcut { sequence: "Escape"; onActivated: gallery.close() }
}
