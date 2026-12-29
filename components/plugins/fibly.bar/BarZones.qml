pragma ComponentBehavior: Bound
import QtQuick 6.11
import qs.Commons

Item {
    id: zones
    required property var editor
    readonly property var names: ["left","center","right"]
    signal choose(string section)
    Rectangle {
        anchors.bottom:parent.bottom; width:parent.width; height:1
        color:Qt.alpha(zones.editor.ink,.1)
    }
    Rectangle {
        height:Style.space(2);radius:height/2
        width:parent.width/3-Style.space(18)
        anchors.bottom:parent.bottom
        x:zones.names.indexOf(zones.editor.zone)*parent.width/3+Style.space(9)
        color:zones.editor.accent
        Behavior on x {NumberAnimation { duration:Style.duration(160);easing.type:Easing.OutCubic } }
    }
    Repeater {
        model:zones.names
        Rectangle {
            id: zone
            required property int index
            required property string modelData
            readonly property bool chosen:modelData===zones.editor.zone
            readonly property bool dropping:zones.editor.landing?.jump===modelData
            width:zones.width/3; height:Math.max(0,zones.height-Style.space(4))
            x:index*width
            radius:Style.space(10)
            color:Qt.alpha(zones.editor.accent,dropping?.18:pointer.containsMouse?.09:0)
            Behavior on color { ColorAnimation {duration:Style.duration(76)} }
            Accessible.role: Accessible.PageTab
            Accessible.name:caption.text
            Accessible.selected:chosen
            Accessible.onPressAction:zones.choose(zone.modelData)
            Row {
                anchors.centerIn:parent; spacing:Style.space(7)
                Row {
                    anchors.verticalCenter:parent.verticalCenter;spacing:Style.space(2)
                    Repeater {
                        model:3
                        Rectangle {
                            required property int index
                            width: index===zone.index ? Style.space(8) : Style.space(4)
                            height:Style.space(5);radius:height/2
                            color: index===zone.index ? (zone.chosen?zones.editor.light:zones.editor.muted) : Qt.alpha(zones.editor.muted,.32)
                        }
                    }
                }
                Text {
                    id:caption
                    text:zones.editor.region(zone.modelData)
                    color:zone.chosen || pointer.containsMouse ? zones.editor.ink : zones.editor.muted
                    font.family:"Adwaita Sans"
                    font.pixelSize:Style.space(13)
                    font.weight:zone.chosen ? Font.DemiBold : Font.Medium
                }
            }
            MouseArea {
                id:pointer;anchors.fill:parent;cursorShape:Qt.PointingHandCursor;hoverEnabled:true
                onClicked:zones.choose(zone.modelData)
            }
        }
    }
}
