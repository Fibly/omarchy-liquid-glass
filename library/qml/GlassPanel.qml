pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

// Pure Qt Quick. Supply a blurred backdrop once in the host if available.
// Child coordinates start at the outer edge. Use inset for content margins.
Item {
    id: panel
    // The host can supply a palette without making the kit depend on a
    // desktop service. Explicit per-color bindings still take precedence.
    property var tones: null
    property color base: tones?.base ?? Tokens.colorBase
    property color deep: tones?.deep ?? Tokens.colorDeep
    property color accent: tones?.accent ?? Tokens.colorAccent
    property color glow: tones?.glow ?? accent
    property color reflection: tones?.reflection ?? Tokens.colorReflection
    property color rim: tones?.rim ?? pearl
    property color flash: tones?.flash ?? pearl
    property bool capsule: false
    property bool bright: false
    property bool opaque: false
    property bool highContrast: false
    property bool reducedMotion: false
    property real stripLightness: NaN
    property real density: bright ? Tokens.alphaBright
        : capsule && Number.isFinite(stripLightness) ? Tokens.alphaBar
            + Math.min(Tokens.alphaBarBoost, Math.max(0, stripLightness - Tokens.opticsBarThreshold) * Tokens.opticsBarGain)
        : Tokens.alphaPortable
    property real radius: capsule ? height / 2 : Tokens.radiusPanel
    property real inset: capsule ? Tokens.spaceSm : Tokens.spacePanel
    readonly property real curve: Math.max(0, Math.min(radius, width / 2, height / 2))
    readonly property color ice: Qt.tint(Tokens.colorIce, Qt.alpha(reflection, .28))
    readonly property color pearl: Qt.tint("white", Qt.alpha(glow, .34))
    readonly property real strength: highContrast || opaque ? 1 : Math.min(1, Math.max(0, density))
    readonly property bool engaged: pointer.hovered && !reducedMotion && !highContrast && !opaque
    property real focal: engaged ? Math.max(0, Math.min(1, pointer.point.position.x / Math.max(1, width))) : Tokens.opticsFocal
    property real light: engaged ? 1 : 0
    implicitWidth: 320
    implicitHeight: capsule ? Tokens.sizeBar : 180
    Behavior on focal {
        enabled: !panel.reducedMotion
        NumberAnimation { duration: Tokens.motionTrack; easing.type: Easing.OutCubic }
    }
    Behavior on light {
        enabled: !panel.reducedMotion
        NumberAnimation {
            duration: panel.engaged ? Tokens.motionLightIn : Tokens.motionLightOut
            easing.type: Easing.OutCubic
        }
    }
    HoverHandler { id: pointer; blocking: false }

    Rectangle {
        z: -3
        anchors.fill: parent
        radius: panel.curve
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(panel.base, panel.strength) }
            GradientStop { position: 1; color: Qt.alpha(panel.deep, Math.min(1, panel.strength + .07)) }
        }
        border.width: panel.highContrast ? 2 : panel.opaque ? 1 : 0
        border.color: panel.highContrast ? Tokens.colorText : Qt.alpha(panel.ice, .6)
    }

    // Rings have one outer and one inner rounded path. This keeps the
    // optical thickness constant as the aspect ratio changes.
    component Contour: PathRectangle {
        property real offset: 0
        x: offset
        y: offset
        width: Math.max(0, panel.width - 2 * offset)
        height: Math.max(0, panel.height - 2 * offset)
        radius: Math.max(0, panel.curve - offset)
    }
    component Face: ShapePath {
        strokeWidth: -1
        Contour { offset: Tokens.sizeEdge }
    }
    Shape {
        z: -2
        anchors.fill: parent
        visible: !panel.opaque && !panel.highContrast
        preferredRendererType: Shape.CurveRenderer
        Face {
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: 0; y2: panel.height
                GradientStop { position: 0; color: Qt.alpha(panel.ice, .19) }
                GradientStop { position: .055; color: Qt.alpha(panel.ice, .065) }
                GradientStop { position: .36; color: Qt.alpha(panel.ice, 0) }
                GradientStop { position: .86; color: Qt.alpha(panel.pearl, .012) }
                GradientStop { position: 1; color: Qt.alpha(panel.pearl, .105) }
            }
        }
        Face {
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: panel.width * .78; y2: panel.width * .39
                GradientStop { position: 0; color: Qt.alpha(panel.reflection, .13) }
                GradientStop { position: .36; color: Qt.alpha(panel.ice, 0) }
                GradientStop { position: .72; color: Qt.alpha(panel.glow, .02) }
                GradientStop { position: 1; color: Qt.alpha(panel.glow, .115) }
            }
        }
        Face {
            fillGradient: RadialGradient {
                centerX: panel.width * panel.focal; centerY: -10
                focalX: centerX; focalY: centerY
                centerRadius: panel.capsule ? 19 : Math.max(1, Math.min(170, panel.width * .32))
                GradientStop { position: 0; color: Qt.alpha(panel.flash, Tokens.alphaGlint * panel.light) }
                GradientStop { position: 1; color: Qt.alpha(panel.reflection, 0) }
            }
        }
        ShapePath {
            strokeWidth: -1
            fillRule: ShapePath.OddEvenFill
            Contour { offset: Tokens.sizeEdge }
            Contour { offset: Tokens.sizeBevel }
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: panel.width * .67; y2: panel.height
                GradientStop { position: 0; color: Qt.alpha(panel.ice, .19) }
                GradientStop { position: .42; color: Qt.alpha(panel.ice, .025) }
                GradientStop { position: .66; color: "#12000000" }
                GradientStop { position: 1; color: Qt.alpha(panel.pearl, .17) }
            }
        }
        ShapePath {
            strokeWidth: -1
            fillRule: ShapePath.OddEvenFill
            Contour {}
            Contour { offset: Tokens.sizeEdge }
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: panel.width; y2: panel.height
                GradientStop { position: 0; color: "#f7ffffff" }
                GradientStop { position: .11; color: Qt.alpha(panel.ice, .78) }
                GradientStop { position: .3; color: Qt.alpha(panel.ice, .28) }
                GradientStop { position: .5; color: Qt.alpha(panel.rim, .51) }
                GradientStop { position: .68; color: Qt.alpha(panel.rim, .19) }
                GradientStop { position: .86; color: Qt.alpha(panel.pearl, .47) }
                GradientStop { position: 1; color: "#eeffffff" }
            }
        }
    }
}
