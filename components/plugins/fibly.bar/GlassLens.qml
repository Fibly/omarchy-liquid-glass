pragma ComponentBehavior: Bound
import QtQuick 6.11
import QtQuick.Shapes
import qs.Commons

// A compact version of the palette's glass. The two edge paths draw a
// specular rim and a soft bevel, leaving the center clear for the widgets.
Item {
    id: lens
    required property color base
    required property color rim
    required property color glow
    required property color flash
    required property color reflection
    required property int regionIndex
    required property bool hot
    required property bool held
    required property real pointer
    required property real brightness
    required property real strength
    readonly property real target: hot ? Math.max(0, Math.min(1,pointer)) : .20 + .12*regionIndex
    property real spot: target
    property real heat: hot ? 1 : 0
    property real pressure: held ? 1 : 0
    // A bright window can fill the strip even on the darkest wallpaper.
    property real density: .61 + Math.min(.06,Math.max(0,brightness-.39)*.125)
    Behavior on density { NumberAnimation { duration: Style.duration(300) } }
    Behavior on spot {
        enabled: !Style.reduceMotion
        SmoothedAnimation { duration: lens.hot ? 92 : 295; velocity: -1; maximumEasingTime: 47 }
    }
    Behavior on heat { NumberAnimation { duration: Style.duration(lens.hot ? 115 : 235); easing.type: Easing.OutCubic } }
    Behavior on pressure {
        NumberAnimation { duration: Style.duration(lens.held ? 58 : 180)
                          easing.type: lens.held ? Easing.OutQuad : Easing.OutCubic }
    }
    readonly property color ice: Qt.tint("#e2efff", Qt.alpha(glow, .29))
    readonly property color pearl: Qt.tint("#ffffff", Qt.alpha(reflection, .40))
    readonly property real curve: Math.min(width / 2, height / 2)

    component Contour: PathRectangle {
        property real inset: 0
        x: inset; y: inset
        width: Math.max(0, lens.width - 2 * inset)
        height: Math.max(0, lens.height - 2 * inset)
        radius: Math.max(0, lens.curve - inset)
    }

    // One layer and one frame for the tint, highlights and input. Acrylic
    // follows the alpha contour even while a drawer reverses direction.
    Item {
        anchors.fill: parent
        opacity: lens.strength
        Rectangle {
            anchors.fill: parent
            radius: lens.curve
            color: Qt.alpha(lens.base, lens.density)
        }
        Rectangle {
            anchors.fill: parent
            radius: lens.curve
            color: Qt.alpha(lens.base, .085*lens.heat + .12*lens.pressure)
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                Contour { inset: 1 }
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: 0; y2: lens.height
                    GradientStop { position: 0; color: Qt.alpha(lens.ice,.245) }
                    GradientStop { position: .09; color: Qt.alpha(lens.ice,.092) }
                    GradientStop { position: .44; color: Qt.alpha(lens.ice,.025) }
                    GradientStop { position: .75; color: Qt.alpha(lens.rim,0) }
                    GradientStop { position: 1; color: Qt.alpha(lens.pearl,.12) }
                }
            }
            ShapePath {
                strokeWidth: -1
                Contour { inset: 1 }
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: lens.width*.85; y2: lens.width*.34
                    GradientStop { position: 0; color: Qt.alpha(lens.glow,.23) }
                    GradientStop { position: .18; color: Qt.alpha(lens.ice,.08) }
                    GradientStop { position: .39; color: Qt.alpha(lens.rim,0) }
                    GradientStop { position: .53; color: Qt.alpha(lens.rim,.04) }
                    GradientStop { position: .68; color: Qt.alpha(lens.rim,0) }
                    GradientStop { position: 1; color: Qt.alpha(lens.reflection,.14) }
                }
            }
            // A moving caustic on the inside of the bevel, masked by the
            // exact glass contour. It never brightens the whole text region.
            ShapePath {
                strokeWidth: -1
                Contour { inset: 1 }
                fillGradient: RadialGradient {
                    centerX: lens.spot*lens.width; centerY: -5 + 11*lens.pressure
                    focalX: centerX; focalY: centerY
                    centerRadius: Math.max(1,Math.min(lens.width*.48, 58 + 12*lens.pressure))
                    GradientStop { position: 0; color: Qt.alpha(lens.rim,.21*lens.heat) }
                    GradientStop { position: .44; color: Qt.alpha(lens.flash,.115*lens.heat) }
                    GradientStop { position: 1; color: Qt.alpha(lens.flash,0) }
                }
            }
            ShapePath {
                strokeWidth: -1
                fillRule: ShapePath.OddEvenFill
                Contour { inset: 1 }
                Contour { inset: 2.75 }
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: lens.width; y2: lens.height
                    GradientStop { position: 0; color: Qt.alpha(lens.ice,.19) }
                    GradientStop { position: .25; color: Qt.alpha(lens.ice,.04) }
                    GradientStop { position: .62; color: "#12000000" }
                    GradientStop { position: 1; color: Qt.alpha(lens.pearl,.17) }
                }
            }
            ShapePath {
                strokeWidth: -1
                fillRule: ShapePath.OddEvenFill
                Contour {}
                Contour { inset: 1.1 }
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: lens.width; y2: lens.height*1.6
                    GradientStop { position: 0; color: "#f7ffffff" }
                    GradientStop { position: .11; color: Qt.alpha(lens.ice,.78) }
                    GradientStop { position: .3; color: Qt.alpha(lens.ice,.28) }
                    GradientStop { position: .5; color: Qt.alpha(lens.rim,.51) }
                    GradientStop { position: .68; color: Qt.alpha(lens.rim,.19) }
                    GradientStop { position: .86; color: Qt.alpha(lens.pearl,.47) }
                    GradientStop { position: 1; color: "#eeffffff" }
                }
            }
        }

        component Glint: Rectangle {
            id: shine
            property bool lower: false
            height: lower ? 1.0 : 1.4
            radius: height/2
            width: Math.max(0,Math.min(parent.width-2*lens.curve,
                        (lower ? 48 : 69) + 20*lens.heat - 19*lens.pressure))
            x: lens.curve + Math.max(0,parent.width-2*lens.curve-width) * (lower ? 1-lens.spot : lens.spot)
            y: lower ? parent.height-height : 0
            opacity: (lower ? .26 : .44) + .51*lens.heat
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: .32; color: lens.ice }
                GradientStop { position: .54; color: "white" }
                GradientStop { position: .73; color: lens.pearl }
                GradientStop { position: 1; color: "transparent" }
            }
        }
        Glint {}
        Glint { lower: true }
    }
}
