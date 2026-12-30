pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T

T.TextField {
    id: field
    property bool highContrast: false
    property bool reducedMotion: false
    property bool touch: false
    property bool invalid: false
    property color accent: Tokens.colorAccent
    hoverEnabled: true
    clip: true
    focusPolicy: Qt.StrongFocus
    implicitWidth: 240
    implicitHeight: Math.max(touch ? Tokens.sizeTouch : Tokens.sizeControl, contentHeight + topPadding + bottomPadding)
    verticalAlignment: TextInput.AlignVCenter
    leftPadding: Tokens.spaceMd
    rightPadding: Tokens.spaceMd
    topPadding: Tokens.spaceSm
    bottomPadding: Tokens.spaceSm
    font.family: Tokens.fontSans
    font.pixelSize: Tokens.typeBody
    color: Tokens.colorText
    opacity: enabled ? 1 : Tokens.alphaDisabled
    selectionColor: accent
    selectedTextColor: Tokens.colorOnAccent
    placeholderTextColor: highContrast ? Tokens.colorText : Tokens.colorMuted
    Text {
        anchors.fill: parent
        anchors.leftMargin: field.leftPadding
        anchors.rightMargin: field.rightPadding
        visible: !field.length && !field.preeditText
        text: field.placeholderText
        font: field.font
        color: field.placeholderTextColor
        textFormat: Text.PlainText
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }
    background: Rectangle {
        radius: Tokens.radiusField
        color: field.highContrast ? Tokens.colorDeep : Qt.alpha(Tokens.colorDeep, Tokens.alphaField)
        border.width: field.activeFocus || field.highContrast ? 2 : 1
        border.color: field.invalid ? Tokens.colorDanger : field.activeFocus ? Tokens.colorFocus
            : field.highContrast ? Tokens.colorText : Qt.alpha(Tokens.colorRim, field.hovered ? .72 : .5)
        // Keep the error outline when tabbing back to a field. The focus
        // mark stays inside this clipped control and clear of the text.
        Rectangle {
            objectName: "focusMark"
            visible: field.activeFocus && (field.invalid || field.highContrast)
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 4
            width: Math.min(36, Math.max(0, parent.width - 2 * Tokens.spaceMd))
            height: 2
            radius: 1
            color: Tokens.colorFocus
        }
        Behavior on border.color { enabled: !field.reducedMotion; ColorAnimation { duration: Tokens.motionHover } }
    }
}
