pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T

T.Switch {
    id: control
    property color accent: Tokens.colorAccent
    property bool highContrast: false
    property bool reducedMotion: false
    property bool touch: false
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    font.family: Tokens.fontSans
    font.pixelSize: Tokens.typeBody
    opacity: enabled ? 1 : Tokens.alphaDisabled
    spacing: Tokens.spaceGutter
    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: Math.max(touch ? Tokens.sizeTouch : Tokens.sizeControl, implicitContentHeight + topPadding + bottomPadding)
    indicator: Rectangle {
        id: track
        implicitWidth: 40
        implicitHeight: 22
        x: control.mirrored ? control.leftPadding : control.width - width - control.rightPadding
        y: (control.height - height) / 2
        radius: height / 2
        color: control.checked ? control.accent : control.highContrast ? Tokens.colorDeep : "#3fffffff"
        border.color: control.highContrast ? Tokens.colorText : Qt.alpha(Tokens.colorRim, control.hovered ? .74 : .53)
        Behavior on color { enabled: !control.reducedMotion; ColorAnimation { duration: Tokens.motionHover } }
        Rectangle {
            x: 3 + control.visualPosition * (track.width - width - 6)
            y: 3
            width: height
            height: track.height - 6
            radius: height / 2
            color: control.checked ? Tokens.colorOnAccent : Tokens.colorText
            Behavior on x {
                enabled: !control.reducedMotion && !control.pressed
                NumberAnimation { duration: Tokens.motionTrack; easing.type: Easing.OutCubic }
            }
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: -4
            radius: height / 2
            visible: control.visualFocus
            color: "transparent"
            border.width: 2
            border.color: Tokens.colorFocus
        }
    }
    contentItem: Text {
        text: control.text
        font: control.font
        color: Tokens.colorText
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        textFormat: Text.PlainText
        leftPadding: control.mirrored ? control.indicator.width + control.spacing : 0
        rightPadding: control.mirrored ? 0 : control.indicator.width + control.spacing
    }
}
