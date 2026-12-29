pragma ComponentBehavior: Bound
import QtQuick 6.11
import QtQuick.Shapes
import qs.Commons
import qs.Ui

// System actions use the same rounded 24-unit strokes as the bar.
// Preserve unknown symbols and custom icon fonts with optical centering.
Item {
    id: mark
    required property string glyph
    required property string family
    required property color ink
    required property color accent
    required property color rim
    property bool hot: false
    property real emphasis: hot ? 1 : 0
    readonly property real size: Math.min(width,height)
    readonly property var paths: {
        switch (glyph) {
        case "󰍹": return ["M16.5 12 A4.5 4.5 0 1 1 7.5 12 A4.5 4.5 0 1 1 16.5 12 Z","M12 2 V4 M12 20 V22 M2 12 H4 M20 12 H22 M5 5 L6.4 6.4 M17.6 17.6 L19 19 M5 19 L6.4 17.6 M17.6 6.4 L19 5"]
        case "": return ["M2.5 8 H6.5 L12 3.5 V20.5 L6.5 16 H2.5 Z","M15.5 8 Q19.5 12 15.5 16 M18.5 5 Q25.5 12 18.5 19"]
        case "": return ["M3 8 H7 L12.5 3.5 V20.5 L7 16 H3 Z","M16.5 8 Q20.5 12 16.5 16"]
        case "": return ["M4 8 H8 L13.5 3.5 V20.5 L8 16 H4 Z","M17.5 11 L17.5 13"]
        case "": return ["M2 8 H6 L11 3.5 V20.5 L6 16 H2 Z","M15.5 9 L21.5 15 M15.5 15 L21.5 9"]
        case "󰋋": return ["M3 14 V12 A9 9 0 1 1 21 12 V14","M3 14 Q3 12 5 12 H7 V20 H5 Q3 20 3 18 Z M21 14 Q21 12 19 12 H17 V20 H19 Q21 20 21 18 Z"]
        case "󰍬": return ["M9 5 A3 3 0 1 1 15 5 V11 A3 3 0 1 1 9 11 Z M12 18 V22","M5 10 V11 A7 7 0 0 0 19 11 V10"]
        case "󰍭": return ["M9 5 A3 3 0 0 1 15 5 V10 M9 9 V11 Q9 14 13 14 M5 10 V11 Q5 18 12 18 L16 17 M19 12 V10 M12 18 V22","M3 3 L21 21"]
        case "󰌌": return ["M4 5 H20 Q22 5 22 7 V17 Q22 19 20 19 H4 Q2 19 2 17 V7 Q2 5 4 5 Z","M6 9 H6.1 M10 9 H10.1 M14 9 H14.1 M18 9 H18.1 M6 12 H6.1 M10 12 H10.1 M14 12 H14.1 M18 12 H18.1 M9 15.5 H15"]
        case "󰝚": return ["M9 17 V5 L20 3 V15 M9 9 L20 7","M9 17 A3 3 0 1 1 3 17 A3 3 0 1 1 9 17 M20 15 A3 3 0 1 1 14 15 A3 3 0 1 1 20 15"]
        case "󰐊": return ["M7 4 L20 12 L7 20 Z",""]
        case "󰏤": return ["M8 5 V19 M16 5 V19",""]
        case "󰒭": return ["M5 5 L15 12 L5 19 Z","M19 5 V19"]
        case "󰒮": return ["M19 5 L9 12 L19 19 Z","M5 5 V19"]
        case "󰟸": return ["M4 4 H20 Q22 4 22 6 V18 Q22 20 20 20 H4 Q2 20 2 18 V6 Q2 4 4 4 Z","M2 15 H22 M12 15 V20"]
        case "": case "󰐥": return ["M6.5 5 A9 9 0 1 0 17.5 5","M12 2 V12"]
        case "󰂚": case "": return ["M5.3 11 Q5.3 5 12 4 Q18.7 5 18.7 11 C18.7 15 22 17 19 17.5 H5 C2 17 5.3 15 5.3 11 Z","M12 2 V4 M9.6 20.5 Q12 23 14.4 20.5"]
        case "󰢌": case "": case "󰥔": return ["M21 12 A9 9 0 1 1 3 12 A9 9 0 1 1 21 12 Z","M12 7 V12 L16 14"]
        case "": case "󰌌": return ["M4 5 H20 Q22 5 22 7 V17 Q22 19 20 19 H4 Q2 19 2 17 V7 Q2 5 4 5 Z","M5.5 9 H5.6 M9.8 9 H9.9 M14.1 9 H14.2 M18.4 9 H18.5 M5.5 12 H5.6 M9.8 12 H9.9 M14.1 12 H14.2 M18.4 12 H18.5 M8 15.5 H16"]
        case "󰒲": case "": return ["M18 16 A10 10 0 0 1 8 3.5 A9.4 9.4 0 1 0 21 15 Z","M17 2 Q17 6 21 6 Q17 6 17 10 Q17 6 13 6 Q17 6 17 2 Z"]
        case "󰖟": return ["M22 12 A10 10 0 1 1 2 12 A10 10 0 1 1 22 12 Z","M2 12 H22 M12 2 C6.6 7 6.6 17 12 22 C17.4 17 17.4 7 12 2 Z"]
        case "": return ["M6 10 H18 Q20 10 20 12 V19 Q20 21 18 21 H6 Q4 21 4 19 V12 Q4 10 6 10 Z M7 10 V7 A5 5 0 0 1 17 7 V10","M12 14 V17"]
        case "": return ["M22 12 A10 10 0 1 1 2 12 A10 10 0 1 1 22 12 Z","M12 7 V7.2 M11 11 H12 V17 M10 17 H14"]
        case "󰂯": return ["M5.5 6 L17 17 L11 22 V2 L17 7 L5.5 18","M20 11 V13"]
        case "󰤨": return ["M2 8.1 Q12 -.7 22 8.1 M5.2 12 Q12 5.8 18.8 12","M8.5 15.8 Q12 12.2 15.5 15.8 M11.8 20 H12.2"]
        default: return []
        }
    }
    Behavior on emphasis { NumberAnimation { duration: Style.duration(106); easing.type: Easing.OutCubic } }
    Rectangle {
        anchors.centerIn: parent
        width: mark.size; height: width
        radius: width/2
        antialiasing: true
        border.width: Style.spacing.hairline
        border.color: Qt.alpha(mark.rim,.22+.18*mark.emphasis)
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(mark.rim,.16+.085*mark.emphasis) }
            GradientStop { position: .46; color: Qt.alpha(mark.accent,.068+.12*mark.emphasis) }
            GradientStop { position: 1; color: Qt.alpha(mark.accent,.18+.12*mark.emphasis) }
        }
        scale: 1 + .038*mark.emphasis
        Loader {
            anchors.centerIn: parent
            active: mark.paths.length>0 && mark.visible
            sourceComponent: Shape {
                width: 24; height: 24
                scale: mark.size*.683/24
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: mark.ink
                    strokeWidth: 1.94
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg { path: mark.paths[0] || "" }
                }
                ShapePath {
                    strokeColor: Qt.tint(mark.ink,Qt.alpha(mark.accent,.52))
                    strokeWidth: 2.1
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg { path: mark.paths[1] || "" }
                }
            }
        }
        Loader {
            anchors.fill: parent
            active: mark.paths.length===0 && !!mark.glyph && mark.visible
            sourceComponent: OpticalGlyph {
                text: mark.glyph
                fontFamily: mark.family
                fontSize: mark.size*.59
                paintedSize: mark.size*.55
                color: mark.ink
            }
        }
    }
}
