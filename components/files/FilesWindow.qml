pragma ComponentBehavior: Bound
import QtQuick
import "liquid"

// The compositor clips, refracts and frames the *window*. Leave its edge
// alone. A single translucent face spans the header, sidebar and all panes.
Rectangle {
    id: face
    property bool preview: false
    readonly property bool dense: !!theme.solid || GraphicsInfo.api === GraphicsInfo.Software
    readonly property color ink: theme.glass?.base ?? Tokens.colorBase
    readonly property color depth: theme.glass?.deep ?? Tokens.colorDeep
    readonly property color light: theme.glass?.glow ?? Tokens.colorGlow
    readonly property color gleam: theme.glass?.reflection ?? Tokens.colorReflection
    readonly property real body: dense ? 1 : preview ? .91 : .82
    gradient: Gradient {
        GradientStop { position: 0; color: Qt.alpha(Qt.tint(face.ink, Qt.alpha(face.light, .14)), face.body) }
        GradientStop { position: .22; color: Qt.alpha(face.ink, face.body) }
        GradientStop { position: 1; color: Qt.alpha(face.depth, Math.min(1, face.body + .06)) }
    }
    // These are batched rectangles. No wallpaper copy, timer, offscreen
    // texture or pointer tracking over a window full of scrolling rows.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.alpha(face.gleam, .075) }
            GradientStop { position: .33; color: Qt.alpha(face.gleam, 0) }
            GradientStop { position: .78; color: Qt.alpha(face.light, .018) }
            GradientStop { position: 1; color: Qt.alpha(face.light, .08) }
        }
    }
    Rectangle {
        width: parent.width
        height: Math.min(parent.height, 60 * theme.textScale)
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(Tokens.colorIce, .10) }
            GradientStop { position: .15; color: Qt.alpha(Tokens.colorIce, .035) }
            GradientStop { position: 1; color: Qt.alpha(Tokens.colorIce, 0) }
        }
    }
}
