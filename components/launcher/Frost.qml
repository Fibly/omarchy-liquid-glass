pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.Commons as Commons

Item {
    id: pane
    required property color rim
    required property color glow
    required property color flash
    required property color reflection
    required property bool pointed
    property real focal: .16
    onPointerXChanged: if (open && pointed) focal = pointerX
    onPointedChanged: if (open && pointed) focal = pointerX
    Behavior on focal { NumberAnimation { duration: Commons.Style.duration(125); easing.type: Easing.OutCubic } }
    property real intensity: pointed ? 1 : 0
    Behavior on intensity { NumberAnimation { duration: Commons.Style.duration(pointed ? 165 : 330); easing.type: Easing.OutCubic } }
    required property bool open
    required property bool home
    required property real radius
    required property real pointerX

    function tint(c: color, a: real): color { return Qt.rgba(c.r, c.g, c.b, a) }
    readonly property color ice: Qt.tint("#c0deff", tint(rim, .28))
    readonly property color pearl: Qt.tint("#ffffff", tint(glow, .34))
    property real sheen: home ? 1 : .68
    Behavior on sheen { NumberAnimation { duration: Commons.Style.duration(145) } }

    // Build the face and bevel from the same animated contour, including
    // while the card is changing height between searches.
    component Contour: PathRectangle {
        property real inset: 0
        x: inset; y: inset
        width: Math.max(0, pane.width - 2*inset)
        height: Math.max(0, pane.height - 2*inset)
        radius: Math.max(0, pane.radius - inset)
    }
    component Face: ShapePath {
        strokeWidth: -1
        Contour { inset: 1 }
    }
    component Edge: ShapePath {
        required property real outer
        required property real inner
        id: edge
        strokeWidth: -1
        fillRule: ShapePath.OddEvenFill
        Contour { inset: edge.outer }
        Contour { inset: edge.inner }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        opacity: pane.sheen
        Face {
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: 0; y2: pane.height
                GradientStop { position: 0; color: pane.tint(pane.ice,.22) }
                GradientStop { position: .032; color: pane.tint(pane.ice,.13) }
                GradientStop { position: .29; color: pane.tint(pane.ice,.035) }
                GradientStop { position: .71; color: pane.tint(pane.rim,0) }
                GradientStop { position: .94; color: pane.tint(pane.rim,.035) }
                GradientStop { position: 1; color: pane.tint(pane.pearl,.16) }
            }
        }
        Face {
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: pane.width*.78; y2: pane.width*.39
                GradientStop { position: 0; color: pane.tint(pane.ice,.17) }
                GradientStop { position: .22; color: pane.tint(pane.ice,.055) }
                GradientStop { position: .43; color: pane.tint(pane.rim,.015) }
                GradientStop { position: .53; color: pane.tint(pane.rim,.075) }
                GradientStop { position: .7; color: pane.tint(pane.rim,0) }
                GradientStop { position: 1; color: pane.tint(pane.glow,.025) }
            }
        }
        Face {
            fillGradient: RadialGradient {
                centerX: pane.width*.94; centerY: pane.height + 20
                focalX: centerX; focalY: centerY; centerRadius: pane.width*.41
                GradientStop { position: 0; color: pane.tint(pane.glow,.202) }
                GradientStop { position: .5; color: pane.tint(pane.glow,.095) }
                GradientStop { position: 1; color: pane.tint(pane.glow,0) }
            }
        }
        Face {
            fillGradient: RadialGradient {
                centerX: -15; centerY: pane.height*.9
                focalX: centerX; focalY: centerY; centerRadius: pane.width*.32
                GradientStop { position: 0; color: pane.tint(pane.reflection,.114) }
                GradientStop { position: 1; color: pane.tint(pane.reflection,0) }
            }
        }
        Face {
            fillGradient: RadialGradient {
                centerX: pane.width*pane.focal; centerY: -16
                focalX: centerX; focalY: centerY; centerRadius: Math.min(170,pane.width*.32)
                GradientStop { position: 0; color: pane.tint(pane.rim,.215*pane.intensity) }
                GradientStop { position: .43; color: pane.tint(pane.flash,.088*pane.intensity) }
                GradientStop { position: 1; color: pane.tint(pane.reflection,0) }
            }
        }
    }

    component Bevel: Edge {
        id: bevel
        property real strength: 1
        fillGradient: LinearGradient {
            x1: 0; y1: 0; x2: pane.width*.67; y2: pane.height
            GradientStop { position: 0; color: pane.tint(pane.ice,bevel.strength*.19) }
            GradientStop { position: .21; color: pane.tint(pane.ice,bevel.strength*.045) }
            GradientStop { position: .54; color: pane.tint("black", bevel.strength*.075) }
            GradientStop { position: .85; color: pane.tint(pane.pearl,bevel.strength*.045) }
            GradientStop { position: 1; color: pane.tint(pane.pearl,bevel.strength*.15) }
        }
    }

    // The brightest two reflections meet the top left and bottom right
    // corners. A wider, dimmer band immediately inside gives the rim depth.
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        Bevel { outer: 1; inner: 3.25 }
        Bevel { outer: 3.25; inner: 6; strength: .36 }
        Edge {
            outer: 0; inner: 1.35
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: pane.width; y2: pane.height
                GradientStop { position: 0; color: "#ffffffff" }
                GradientStop { position: .09; color: pane.tint(pane.ice,.82) }
                GradientStop { position: .26; color: pane.tint(pane.ice,.28) }
                GradientStop { position: .48; color: pane.tint(pane.rim,.52) }
                GradientStop { position: .69; color: pane.tint(pane.rim,.17) }
                GradientStop { position: .88; color: pane.tint(pane.pearl,.44) }
                GradientStop { position: 1; color: "#f5ffffff" }
            }
        }
    }

    // Keep the rim in place as the whole panel fades away.
    Rectangle {
        height: 1.5; radius: .75
        width: Math.min(185,parent.width*.29)
        x: pane.radius + (pane.width-2*pane.radius-width)*pane.focal
        y: 0
        opacity: pane.pointed ? .97 : .72
        Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(180) } }
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: .32; color: pane.ice }
            GradientStop { position: .53; color: "white" }
            GradientStop { position: .68; color: pane.pearl }
            GradientStop { position: 1; color: "transparent" }
        }
    }
}
