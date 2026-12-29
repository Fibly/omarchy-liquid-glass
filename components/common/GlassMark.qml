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
        case "󰀻": case "󰠱": return ["M5 3 H8 A2 2 0 0 1 10 5 V8 A2 2 0 0 1 8 10 H5 A2 2 0 0 1 3 8 V5 Q3 3 5 3 Z M5 14 H8 Q10 14 10 16 V19 Q10 21 8 21 H5 Q3 21 3 19 V16 Q3 14 5 14 Z M16 14 H19 Q21 14 21 16 V19 Q21 21 19 21 H16 Q14 21 14 19 V16 Q14 14 16 14 Z","M17.5 2.5 L21.5 6.5 L17.5 10.5 L13.5 6.5 Z"]
        case "󰏘": case "󰸌": return ["M13 22 A10 10 0 1 1 22 12 Q22 16 18 16 H15 Q12 16 14 19 Q16 22 13 22 Z","M6.4 12 H6.5 M8 7.8 H8.1 M12.6 6 H12.7 M17.3 8 H17.4 M18.3 12 H18.4"]
        case "󱓞": return ["M14 2 L4.5 13 H11 L10 22 L20 10 H13 Z","M3 6 H5 M19 19 H21"]
        case "": return ["M3 5 H8 M13 5 H21 M3 12 H12 M17 12 H21 M3 19 H6 M11 19 H21","M8 5 A2.5 2.5 0 1 1 13 5 A2.5 2.5 0 1 1 8 5 M12 12 A2.5 2.5 0 1 1 17 12 A2.5 2.5 0 1 1 12 12 M6 19 A2.5 2.5 0 1 1 11 19 A2.5 2.5 0 1 1 6 19"]
        case "󰉉": return ["M3 15 V18 Q3 21 6 21 H18 Q21 21 21 18 V15","M12 3 V15 M6.5 10 L12 15.5 L17.5 10"]
        case "󰭌": case "󰆴": return ["M3 6 H21 M9 6 V3 H15 V6 M6 6 L7 19 Q7 21 9 21 H15 Q17 21 17 19 L18 6","M10 10 V17 M14 10 V17"]
        case "": case "󰜉": return ["M21 9 A9.4 9.4 0 0 0 4 7 L3 9 M3 15 A9.4 9.4 0 0 0 20 17 L21 15","M3 4 V9 H8 M21 20 V15 H16"]
        case "󰧑": return ["M12 6 Q8 3 2 5 V19 Q8 17 12 20 Q16 17 22 19 V5 Q16 3 12 6 Z","M12 6 V20 M16 9 L19 8.5 M5 8.5 L8 9"]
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
        case "": return ["M3 8 H7 L13 3 V21 L7 16 H3 Z","M16 8 Q20 12 16 16 M19 5 Q25 12 19 19"]
        case "": return ["M5 4 H19 Q22 4 22 7 V17 Q22 20 19 20 H5 Q2 20 2 17 V7 Q2 4 5 4 Z M3 17 L8 12 L13 17 L17 13 L21 17","M14 8.5 A1.6 1.6 0 1 0 17.2 8.5 A1.6 1.6 0 1 0 14 8.5"]
        case "󰁹": return ["M4 6 H17 Q20 6 20 9 V15 Q20 18 17 18 H4 Q2 18 2 16 V8 Q2 6 4 6 Z M22.5 10 V14","M6 12 H16"]
        case "✓": return ["M3.5 12.5 L9.5 18.5 L20.5 6",""]
        case "○": return ["M20 12 A8 8 0 1 1 4 12 A8 8 0 1 1 20 12 Z",""]
        default: return []
        }
    }
    Behavior on emphasis { NumberAnimation { duration: Style.duration(106); easing.type: Easing.OutCubic } }
    Rectangle {
        anchors.centerIn: parent
        width: mark.size; height: width
        radius: width*.328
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
