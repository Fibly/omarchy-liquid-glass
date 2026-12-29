import QtQuick
import QtQuick.Shapes

Item {
    id: glyph
    property string name
    property color ink: "white"
    property real weight: 1.75
    readonly property var paths: ({
        All: "M12 2 Q13 11 22 12 Q13 13 12 22 Q11 13 2 12 Q11 11 12 2 Z M19 2 V7 M16.5 4.5 H21.5",
        Apps: "M5 3 H8 Q10 3 10 5 V8 Q10 10 8 10 H5 Q3 10 3 8 V5 Q3 3 5 3 Z M16 3 H19 Q21 3 21 5 V8 Q21 10 19 10 H16 Q14 10 14 8 V5 Q14 3 16 3 Z M5 14 H8 Q10 14 10 16 V19 Q10 21 8 21 H5 Q3 21 3 19 V16 Q3 14 5 14 Z M16 14 H19 Q21 14 21 16 V19 Q21 21 19 21 H16 Q14 21 14 19 V16 Q14 14 16 14 Z",
        Windows: "M8 3 H21 V16 H17 M3 8 H16 V21 H3 Z M3 12 H16",
        Web: "M21 12 A9 9 0 1 1 3 12 A9 9 0 1 1 21 12 M3 12 H21 M12 3 C7 7 7 17 12 21 C17 17 17 7 12 3 Z",
        Tools: "M3 7 H9 M15 7 H21 M3 17 H13 M19 17 H21 M15 7 A3 3 0 1 1 9 7 A3 3 0 1 1 15 7 M19 17 A3 3 0 1 1 13 17 A3 3 0 1 1 19 17",
        Settings: "M10 2 H14 L15 5 L17 6 L20 5 L22 9 L20 11 V13 L22 15 L20 19 L17 18 L15 19 L14 22 H10 L9 19 L7 18 L4 19 L2 15 L4 13 V11 L2 9 L4 5 L7 6 L9 5 Z M15.5 12 A3.5 3.5 0 1 1 8.5 12 A3.5 3.5 0 1 1 15.5 12",
        Search: "M17.5 10.5 A7 7 0 1 1 3.5 10.5 A7 7 0 1 1 17.5 10.5 M16 16 L21 21",
        Clock: "M21.5 12 A9.5 9.5 0 1 1 2.5 12 A9.5 9.5 0 1 1 21.5 12 M12 6.5 V12 L16 14.5",
        Convert: "M3 7 H21 L16 2 M21 17 H3 L8 22",
        Clipboard: "M8 5 H5 Q4 5 4 7 V20 Q4 22 6 22 H18 Q20 22 20 20 V7 Q20 5 18 5 H16 M8 3 H16 V7 H8 Z M8 12 H16 M8 16 H13",
        Math: "M4 4 Q4 2 6 2 H18 Q20 2 20 4 V20 Q20 22 18 22 H6 Q4 22 4 20 Z M8 7 H16 M8 12 H8.3 M12 12 H12.3 M16 12 H16.3 M8 17 H8.3 M12 17 H12.3 M16 17 H16.3",
        Pi: "M3 7 Q4 5 6 5 H21 M9 5 Q9 16 6 20 M16 5 Q13 24 21 18",
        Color: "M12 2 C9 7 4 11 4 15 A8 8 0 0 0 20 15 C20 11 15 7 12 2 Z M8 15 Q8 18 11 18",
        Arrow: "M4 12 H20 M14 6 L20 12 L14 18",
        Close: "M5 5 L19 19 M5 19 L19 5",
        Help: "M21.5 12 A9.5 9.5 0 1 1 2.5 12 A9.5 9.5 0 1 1 21.5 12 M9 9 C9 5 16 5 15 9 Q15 11 12 12 V13.5 M12 17 V17.3"
    })
    Shape {
        width: 24; height: 24
        transformOrigin: Item.TopLeft
        scale: glyph.width / 24
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: glyph.name === "Arrow" || glyph.name === "Close" || glyph.name === "Convert" || glyph.name === "Pi" ? "transparent" : Qt.alpha(glyph.ink,.105); strokeColor: glyph.ink; strokeWidth: glyph.weight
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            PathSvg { path: glyph.paths[glyph.name] || "" }
        }
    }
}
