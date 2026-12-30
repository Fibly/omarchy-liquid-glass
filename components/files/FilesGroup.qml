import QtQuick

// A quiet common recess behind related controls. The control owns input.
Rectangle {
    property bool divided: false
    radius: height / 2
    color: Qt.alpha(theme.foreground, .055)
    border.color: Qt.alpha(theme.foreground, .18)
    Rectangle {
        visible: parent.divided
        anchors.centerIn: parent
        width: 1
        height: Math.round(parent.height * .44)
        color: Qt.alpha(theme.foreground, .2)
    }
}
