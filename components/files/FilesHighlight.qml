pragma ComponentBehavior: Bound
import QtQuick
import "liquid"

// Recycled file delegates must never trail a selection through the list.
// Keep keyboard, drag and selection changes immediate. Only hover eases.
Rectangle {
    id: highlight
    property bool active: false
    property bool pointed: false
    property bool ancestor: false
    property bool keyed: false
    property bool dropping: false
    property bool marker: false
    readonly property bool selected: active || dropping
    readonly property color light: theme.glass?.reflection ?? theme.accent
    property real hoverAmount: pointed && !selected ? 1 : 0
    Behavior on hoverAmount {
        enabled: !theme.reducedMotion && !highlight.selected
        NumberAnimation { duration: Tokens.motionHover; easing.type: Easing.OutCubic }
    }
    radius: Math.min(height * .5, Tokens.radiusRow)
    color: selected ? Qt.alpha(light, .20) : Qt.alpha(theme.foreground, (ancestor ? .066 : 0) + hoverAmount * .075)
    border.width: dropping || keyed ? 2 : 1
    border.color: dropping || keyed ? theme.accent
                : selected ? Qt.alpha(theme.accent, .48)
                : Qt.alpha(theme.foreground, hoverAmount * .16)
    Rectangle {
        visible: highlight.marker && highlight.selected
        anchors.left: parent.left
        anchors.leftMargin: 5
        anchors.verticalCenter: parent.verticalCenter
        width: 3
        height: Math.round(parent.height * .46)
        radius: width / 2
        color: theme.accent
    }
}
