pragma ComponentBehavior: Bound
import QtQuick 6.11

// A local, image-only material. Give it the Image already displaying the
// wallpaper, never a window or a control. The host keeps its own foreground.
Item {
    id: lens
    property Image wallpaper: null
    property real radius: 25
    property color accent: "#cbb6fa"
    property bool invalid: false
    property bool solid: false
    // Map the center into the source Image's logical coordinates. Pass an
    // explicit center if the field slides within a transformed container.
    property point sampleCenter: wallpaper && parent
        ? parent.mapToItem(wallpaper, x + width / 2, y + height / 2) : Qt.point(0, 0)
    // Qt 6.12 can keep Uncompiled on an instance that reuses an already
    // prepared QSB. Wait for a presented frame before accepting that case.
    // Never suppress the fallback on a load error or unsupported backend.
    readonly property bool ready: effect.visible && (effect.status === ShaderEffect.Compiled
        || (effect.presented && effect.status === ShaderEffect.Uncompiled && effect.log === ""))
    readonly property bool available: !solid && visible && wallpaper !== null
        && wallpaper.status === Image.Ready && wallpaper.width > 0 && wallpaper.height > 0
        && width > 0 && height > 0 && GraphicsInfo.api !== GraphicsInfo.Software
        && GraphicsInfo.api !== GraphicsInfo.Unknown
    enabled: false

    ShaderEffectSource {
        id: crop
        visible: false
        sourceItem: lens.available ? lens.wallpaper : null
        // A small overscan region gives the curved edge a real environment
        // to reflect. The texture only updates when the image or crop changes.
        readonly property real lensCrop: 40
        sourceRect: Qt.rect(lens.sampleCenter.x - lens.width / 2 - lensCrop,
                            lens.sampleCenter.y - lens.height / 2 - lensCrop,
                            lens.width + 2 * lensCrop, lens.height + 2 * lensCrop)
        textureSize: Qt.size(Math.ceil(sourceRect.width * .6), Math.ceil(sourceRect.height * .6))
        smooth: true
        live: true
        hideSource: false
    }
    ShaderEffect {
        id: effect
        anchors.fill: parent
        visible: lens.available
        property bool presented: false
        onWindowChanged: presented = false
        Connections {
            target: effect.visible && !effect.presented && effect.status === ShaderEffect.Uncompiled
                ? effect.Window.window : null
            function onFrameSwapped() { effect.presented = true }
        }
        readonly property variant source: crop
        readonly property vector2d extent: Qt.vector2d(width, height)
        readonly property real curve: Math.max(0, Math.min(lens.radius, width / 2, height / 2))
        readonly property real alert: lens.invalid ? 1 : 0
        readonly property color highlight: lens.accent
        fragmentShader: String(Qt.resolvedUrl("GlassLens.frag.qsb")).replace(/^qs:/, "file:")
    }
}
