import QtQuick 6.11
import QtQuick.Shapes
import "ControlPaths.js" as Controls

Item {
    id: symbol
    required property string name
    property color ink: "#e9eeff"
    property color accent: ink
    readonly property var paths: {
        const control = Controls.paths(name)
        if (control) return control
        switch (name) {
        case "done": return ["M4 12 L10 18 L20 6"]
        case "undo": return ["M9 4 L3 10 L9 16 M4 10 H14 C20 10 21 14 21 19"]
        case "add": return ["M4 12 H20 M12 4 V20"]
        case "remove": return ["M22 12 A10 10 0 1 1 2 12 A10 10 0 1 1 22 12 Z M7 12 H17"]
        case "clear": return ["M6 6 L18 18 M6 18 L18 6"]
        case "up": return ["M5 15 L12 8 L19 15"]
        case "down": return ["M5 9 L12 16 L19 9"]
        case "back": return ["M15 5 L8 12 L15 19"]
        case "next": return ["M9 5 L16 12 L9 19"]
        case "find": return ["M17 10 A7 7 0 1 1 3 10 A7 7 0 1 1 17 10 M15 15 L21 21"]
        case "layout": case "omarchy.workspaces": case "fibly.workspaces": return ["M5 4 H19 Q22 4 22 7 V17 Q22 20 19 20 H5 Q2 20 2 17 V7 Q2 4 5 4 Z","M9 4 V20 M9 12 H22"]
        case "drawer": return ["M2 13 L5 4 H19 L22 13 V18 Q22 20 20 20 H4 Q2 20 2 18 Z","M2 13 H8 Q8 16 12 16 Q16 16 16 13 H22"]
        case "omarchy.clock": return ["M22 12 A10 10 0 1 1 2 12 A10 10 0 1 1 22 12 Z","M12 6 V12 L16 14"]
        case "omarchy.elsewhen": return ["M22 12 A10 10 0 1 1 2 12 A10 10 0 1 1 22 12 Z","M2 12 H22 M12 2 C6 7 6 17 12 22 C18 17 18 7 12 2 Z"]
        case "omarchy.weather": return ["M6 19 A4 4 0 0 1 6 11 A7 7 0 0 1 19 11 A4 4 0 0 1 18 19 Z","M3 7 A4 4 0 0 1 9 3"]
        case "omarchy.indicators": case "fibly.indicators": return ["M4 7 H8 M14 7 H20 M4 17 H12 M18 17 H20","M14 7 A3 3 0 1 1 8 7 A3 3 0 1 1 14 7 M18 17 A3 3 0 1 1 12 17 A3 3 0 1 1 18 17"]
        case "fibly.media-preview": return ["M3 10 V14 M8 5 V19 M16 6 V18 M21 10 V14","M12 3 V21"]
        case "fibly.resources": return ["M3 5 H21 M3 12 H15 M3 19 H10","M18 12 H21 M13 19 H21"]
        case "omarchy.tray": return ["M8 6 L2 12 L8 18 M16 6 L22 12 L16 18"]
        case "omarchy.keyboard-layout": return ["M2 5 H22 V19 H2 Z","M6 9 H7 M11 9 H12 M16 9 H17 M8 15 H16"]
        case "omarchy.agents": return ["M7 7 H17 Q21 7 21 11 V16 Q21 20 17 20 H7 Q3 20 3 16 V11 Q3 7 7 7 Z M12 3 V7 M10 3 H14","M8.5 12 V15 M15.5 12 V15"]
        case "omarchy.audio": return ["M3 9 H7 L12 4 V20 L7 15 H3 Z","M16 8 Q20 12 16 16 M19 5 Q26 12 19 19"]
        case "omarchy.network": return ["M2 8 Q12 -1 22 8 M5 12 Q12 5 19 12 M9 16 Q12 13 15 16","M12 19 V20"]
        case "omarchy.mv7plus": case "omarchy.microphone": return ["M5 10 V12 A7 7 0 0 0 19 12 V10 M12 19 V22 M9 22 H15","M9 5 A3 3 0 1 1 15 5 V12 A3 3 0 1 1 9 12 Z"]
        case "omarchy.power": return ["M4 6 H17 Q20 6 20 9 V15 Q20 18 17 18 H4 Q1 18 1 15 V9 Q1 6 4 6 Z M23 10 V14","M5 10 H11 V14 H5 Z"]
        case "omarchy.bluetooth": return ["M6 6 L17 17 L11 22 V2 L17 7 L6 18"]
        case "fibly.proton-pass": return ["M4 11 H20 V21 H4 Z M7 11 V8 A5 5 0 1 1 17 8 V11","M12 15 V17"]
        case "omarchy.monitor": return ["M2 4 H22 V17 H2 Z M12 17 V21 H16 M8 21 H12"]
        case "fibly.sidecast": return ["M2 8 V4 H22 V19 H15","M2 11 A9 9 0 0 1 11 20 M2 16 A4 4 0 0 1 6 20 M2 20 V19.8"]
        case "omarchy.camera": return ["M4 7 H7 L9 4 H15 L17 7 H20 Q22 7 22 9 V17 Q22 20 19 20 H5 Q2 20 2 17 V9 Q2 7 4 7 Z","M16 13 A4 4 0 1 1 8 13 A4 4 0 1 1 16 13 Z"]
        case "omarchy.dropbox": return ["M2 6 L7 3 L17 9 L22 6 L17 3 L7 9 L2 6 M7 9 L2 12 L7 15 L17 9 L22 12 L17 15 L7 9","M7 18 L12 21 L17 18"]
        case "omarchy.media": return ["M5 5 V19 L16 12 Z","M20 5 V19"]
        case "omarchy.tailscale": return ["M4 4 V4.5 M12 4 V4.5 M20 4 V4.5 M4 20 V20.5 M12 20 V20.5 M20 20 V20.5","M4 12 V12.5 M12 12 V12.5 M20 12 V12.5 M12 4 V4.5"]
        case "omarchy.system-update": return ["M20 12 V19 H4 V12","M12 2 V14 M7 9 L12 14 L17 9"]
        case "omarchy.active-window": return ["M2 4 H22 V20 H2 Z","M2 9 H22 M6 6.5 H7"]
        case "omarchy.spacer": return ["M3 5 V19 M21 5 V19","M7 12 H17 M9 10 L7 12 L9 14 M15 10 L17 12 L15 14"]
        case "omarchy.menu": case "fibly.menu": return ["M4 7.5 L12 3 L20 7.5 V16.5 L12 21 L4 16.5 Z","M4 7.5 L12 12 L20 7.5 M12 12 V21"]
        default: return ["M3 4 H10 V11 H3 Z M14 4 H21 V11 H14 Z M3 15 H10 V21 H3 Z","M14 15 H21 V21 H14 Z"]
        }
    }
    Shape {
        anchors.centerIn: parent
        width:24; height:24
        scale: Math.min(symbol.width,symbol.height)/24
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: symbol.ink
            fillColor: "transparent"
            strokeWidth: symbol.name==="Tailscale" ? 1.2 : 1.95
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            PathSvg { path: symbol.paths[0] }
        }
        ShapePath {
            strokeColor: symbol.accent
            fillColor: "transparent"
            strokeWidth: (symbol.name==="Tailscale" || symbol.name==="omarchy.tailscale") ? 4.6 : 1.95
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            PathSvg { path: symbol.paths[1] || "" }
        }
    }
}
