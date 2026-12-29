pragma ComponentBehavior: Bound
import QtQuick 6.11
import QtQuick.Shapes

// A single optical finish shared by fitted and system panels.
Item {
    id: face
    required property real curve
    required property color tint
    required property color reflected
    property real shade: .255
    property real focal: .18
    property real hot: 0
    readonly property real corner: Math.min(Math.max(0,curve-1),width/2,height/2)
    readonly property color ice: Qt.tint("#e2f0ff", Qt.alpha(reflected,.41))
    readonly property color shine: Qt.tint("#fdfaff", Qt.alpha(tint,.47))
    Rectangle {
        anchors.fill: parent
        radius: face.corner
        color: Qt.alpha("#100f1a",face.shade)
    }
    component Skin: ShapePath {
        strokeWidth: -1
        PathRectangle {
            x: 0; y: 0
            width: face.width; height: face.height
            radius: face.corner
        }
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        Skin {
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: face.width*.73; y2: face.height
                GradientStop { position: 0; color: Qt.alpha(face.reflected,.28) }
                GradientStop { position: .22; color: Qt.alpha(face.ice,.075) }
                GradientStop { position: .48; color: Qt.alpha(face.ice,0) }
                GradientStop { position: .78; color: Qt.alpha(face.tint,.066) }
                GradientStop { position: 1; color: Qt.alpha(face.tint,.28) }
            }
        }
        Skin {
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: 0; y2: face.height
                GradientStop { position: 0; color: Qt.alpha(face.ice,.32) }
                GradientStop { position: Math.min(.15,8/Math.max(1,face.height)); color: Qt.alpha(face.ice,.026) }
                GradientStop { position: .33; color: Qt.alpha(face.ice,0) }
                GradientStop { position: 1-Math.min(.15,9/Math.max(1,face.height)); color: Qt.alpha(face.shine,.01) }
                GradientStop { position: 1; color: Qt.alpha(face.shine,.21) }
            }
        }
        Skin {
            fillGradient: RadialGradient {
                centerX: face.width*face.focal; centerY: -10
                focalX: centerX; focalY: centerY
                centerRadius: Math.max(1,Math.min(150,face.width*.52))
                GradientStop { position: 0; color: Qt.alpha(face.shine,.13+.17*face.hot) }
                GradientStop { position: 1; color: Qt.alpha(face.ice,0) }
            }
        }
    }
}
