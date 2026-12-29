import QtQuick

Window {
    visible: true
    title: qsTr("Focus timer · Fibly")
    width: 920
    height: 660
    minimumWidth: 280
    minimumHeight: 260
    color: "#252148"
    FocusView { anchors.fill: parent }
}
