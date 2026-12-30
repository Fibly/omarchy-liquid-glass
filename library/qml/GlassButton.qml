pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T

T.Button {
    id: control
    property color accent: Tokens.colorAccent
    property bool primary: false
    property bool reducedMotion: false
    property bool highContrast: false
    property bool touch: false
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    // Qt Quick Templates handles Space. Match browser activation for both Enter keys.
    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) control.click() }
    Keys.onEnterPressed: event => { if (!event.isAutoRepeat) control.click() }
    horizontalPadding: Tokens.spaceLg
    verticalPadding: Tokens.spaceSm
    implicitWidth: Math.max(implicitContentWidth + leftPadding + rightPadding, implicitHeight)
    implicitHeight: Math.max(touch ? Tokens.sizeTouch : Tokens.sizeControl, implicitContentHeight + topPadding + bottomPadding)
    font.family: Tokens.fontSans
    font.pixelSize: Tokens.typeControl
    font.weight: Tokens.weightStrong
    opacity: enabled ? 1 : Tokens.alphaDisabled
    contentItem: Text {
        text: control.text
        font: control.font
        textFormat: Text.PlainText
        color: control.primary ? Tokens.colorOnAccent : Tokens.colorText
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
        scale: backgroundPlate.scale
    }
    background: Rectangle {
        id: backgroundPlate
        radius: Math.min(Tokens.radiusButton, height / 2)
        scale: control.down && !control.reducedMotion ? Tokens.scalePress : 1
        color: control.primary
            ? Qt.tint(control.accent, control.down ? "#29191521" : control.hovered ? "#33ffffff" : "transparent")
            : control.highContrast ? Tokens.colorBase
            : Qt.alpha(control.checked ? control.accent : Tokens.colorRim, control.down ? Tokens.alphaPressed
                : control.checked ? Tokens.alphaSelected : control.hovered ? Tokens.alphaHover : Tokens.alphaNormal)
        border.width: control.checked || control.highContrast ? 2 : 1
        border.color: control.highContrast ? Tokens.colorText : control.checked ? control.accent
            : Qt.alpha(Tokens.colorRim, control.hovered ? Tokens.alphaHoverEdge : Tokens.alphaNormalEdge)
        Behavior on scale {
            enabled: !control.reducedMotion
            NumberAnimation { duration: control.down ? Tokens.motionPress : Tokens.motionRelease }
        }
        Behavior on color { enabled: !control.reducedMotion; ColorAnimation { duration: Tokens.motionHover } }
        // A separate mark keeps the toggle legible even when high contrast
        // gives the checked and unchecked faces the same background.
        Rectangle {
            objectName: "checkedMarker"
            visible: control.checked
            width: 3
            height: Math.min(16, Math.max(0, parent.height - 12))
            radius: width / 2
            x: control.mirrored ? parent.width - width - 5 : 5
            anchors.verticalCenter: parent.verticalCenter
            color: control.primary ? Tokens.colorOnAccent
                : control.highContrast ? Tokens.colorText : control.accent
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: -4
            radius: parent.radius + 4
            visible: control.visualFocus
            color: "transparent"
            border.color: Tokens.colorFocus
            border.width: 2
        }
    }
}
