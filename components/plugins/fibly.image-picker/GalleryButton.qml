import QtQuick 6.11
import QtQuick.Shapes
import qs.Commons

Rectangle {
    id: button
    required property string name
    required property string label
    property color tint: "#cbb6fa"
    property bool primary: false
    property bool raised: false
    property bool highlighted: false
    property real size: Style.space(34)
    readonly property color ink: primary ? "#141523" : "#fafaff"
    width: primary ? Math.max(Style.space(105),line.implicitWidth+Style.space(22)) : size
    height: size
    radius: height/2
    color: primary ? Qt.tint("#f4f7ff",Qt.alpha(tint,mouse.containsMouse ? .49 : .28))
          : Qt.tint(raised ? "#92111824" : "#00ffffff",Qt.alpha(highlighted ? tint : "#ffffff",mouse.pressed ? .23 : highlighted ? .21 : mouse.containsMouse ? .13 : 0))
    border.width: raised || highlighted || primary ? 1 : 0
    border.color: Qt.alpha("#fcfdff",.28)
    opacity: enabled ? 1 : .48
    scale: mouse.pressed ? .94 : mouse.containsMouse ? 1.027 : 1
    signal hit()
    Accessible.name: label
    Accessible.role: Accessible.Button
    Accessible.onPressAction: if (enabled) hit()
    Behavior on scale { NumberAnimation { duration: Style.duration(103); easing.type: Easing.OutCubic } }
    Behavior on color { ColorAnimation { duration: Style.duration(96) } }
    Row {
        id: line
        anchors.centerIn: parent
        spacing: Style.space(7)
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(button.size*.51); height: width
            Shape {
                anchors.centerIn: parent
                width:24; height:24; scale:parent.width/24
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: button.ink; strokeWidth:2.0
                    joinStyle:ShapePath.RoundJoin; capStyle:ShapePath.RoundCap
                    fillColor:"transparent"
                    PathSvg {
                        path: ({
                            close:"M6 6 L18 18 M18 6 L6 18",
                            preview:"M4 10 V4 H10 M14 4 H20 V10 M20 14 V20 H14 M10 20 H4 V14",
                            returnIcon:"M10 4 V10 H4 M14 4 V10 H20 M20 14 H14 V20 M4 14 H10 V20",
                            grid:"M3 3 H10 V10 H3 Z M14 3 H21 V10 H14 Z M3 14 H10 V21 H3 Z M14 14 H21 V21 H14 Z",
                            strip:"M3 4 H21 V15 H3 Z M3 20 H7 M10 20 H14 M17 20 H21",
                            left:"M15 5 L8 12 L15 19",right:"M9 5 L16 12 L9 19",
                            done:"M4 12 L10 18 L20 6"
                        })[button.name]||""
                    }
                }
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: button.primary
            font.family:"Adwaita Sans"; font.pixelSize: Style.space(14); font.weight: Font.DemiBold
            color:button.ink
            text:button.label
        }
    }
    MouseArea {
        id:mouse
        hoverEnabled: true
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: button.hit()
    }
}
