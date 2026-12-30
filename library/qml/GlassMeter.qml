pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: meter
    required property string label
    required property real value
    property string detail: ""
    property color accent: Tokens.colorAccent
    property bool reducedMotion: false
    property bool highContrast: false
    readonly property bool available: Number.isFinite(value) && value >= 0
    readonly property real amount: available ? Math.min(1, value) : 0
    readonly property string display: available ? Math.round(amount * 100).toLocaleString(Qt.locale(), "f", 0) + "%" : "—"
    implicitWidth: 240
    implicitHeight: Math.max(caption.implicitHeight, reading.implicitHeight) + Tokens.spaceSm + rail.height
    Accessible.role: Accessible.ProgressBar
    Accessible.name: label + " " + display + (detail && available ? ", " + detail : "")
    Text {
        id: caption
        anchors.left: parent.left
        width: Math.max(0, Math.min(implicitWidth, meter.width - reading.width - Tokens.spaceSm))
        anchors.baseline: reading.baseline
        text: meter.label
        textFormat: Text.PlainText
        font.family: Tokens.fontSans
        font.pixelSize: Tokens.typeBody
        font.weight: Tokens.weightStrong
        color: Tokens.colorText
        elide: Text.ElideRight
    }
    Text {
        anchors.left: caption.right
        anchors.leftMargin: Tokens.spaceSm
        anchors.baseline: reading.baseline
        width: Math.max(0, meter.width - caption.width - reading.width - 2 * Tokens.spaceSm)
        visible: meter.available && text.length > 0 && width > Tokens.spaceXl
        text: meter.detail
        textFormat: Text.PlainText
        font.family: Tokens.fontSans
        font.pixelSize: Tokens.typeCaption
        color: meter.highContrast ? Tokens.colorText : Tokens.colorMuted
        elide: Text.ElideRight
    }
    Text {
        id: reading
        anchors.right: parent.right
        text: meter.display
        font.family: Tokens.fontSans
        font.pixelSize: Tokens.typeBody
        font.weight: Tokens.weightStrong
        font.features: ({ "tnum": 1 })
        color: Tokens.colorText
    }
    Rectangle {
        id: rail
        width: parent.width
        anchors.bottom: parent.bottom
        radius: height / 2
        height: Tokens.sizeMeter
        color: meter.highContrast ? "#595a68" : "#42ffffff"
        Rectangle {
            anchors.left: parent.left
            width: meter.amount * rail.width
            height: rail.height
            radius: Math.min(width, height) / 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: meter.accent }
                GradientStop { position: 1; color: Qt.tint(meter.accent, "#8cffffff") }
            }
            Behavior on width {
                enabled: !meter.reducedMotion
                NumberAnimation { duration: Tokens.motionMeter; easing.type: Easing.OutCubic }
            }
        }
    }
}
