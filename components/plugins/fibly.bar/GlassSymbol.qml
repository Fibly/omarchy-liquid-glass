pragma ComponentBehavior: Bound
import QtQuick 6.11
import QtQuick.Shapes
import "ControlPaths.js" as Controls

// Follow the existing button's state. Unknown symbols, labels and supplied
// icon components continue through Omarchy's normal rendering path.
Item {
    id: adapter
    required property var control
    required property bool enabledStyle
    required property int tintDuration
    required property color accent
    required property color rim
    readonly property bool canDraw: !!control && "iconComponent" in control && "text" in control
    readonly property string code: canDraw ? String(control.text) : ""
    readonly property var charging: ["󰢜","󰂆","󰂇","󰂈","󰢝","󰂉","󰢞","󰂊","󰂋","󰂅"]
    readonly property var battery: ["󰁺","󰁻","󰁼","󰁽","󰁾","󰁿","󰂀","󰂁","󰂂","󰁹"]
    readonly property bool plugged: charging.indexOf(code) >= 0
    readonly property int level: (plugged ? charging : battery).indexOf(code)
    readonly property int wifi: ["󰤯","󰤟","󰤢","󰤥","󰤨"].indexOf(code)
    readonly property int volume: ["","","",""].indexOf(code)
    readonly property var drawing: {
        // A 24-unit optical grid. Round joins hold up at small bar sizes.
        if (wifi >= 0) return ["M2 8 Q12 -1 22 8 M5.3 11.9 Q12 5.6 18.7 11.9 M8.5 15.6 Q12 12.2 15.5 15.6",
            (wifi >= 3 ? "M2 8 Q12 -1 22 8 " : "") + (wifi >= 2 ? "M5.3 11.9 Q12 5.6 18.7 11.9 " : "")
             + (wifi >= 1 ? "M8.5 15.6 Q12 12.2 15.5 15.6 " : "") + "M11.8 19.5 H12.2"]
        if (volume >= 0) return ["M10.5 4.5 L5.5 9 H3 Q2 9 2 10 V14 Q2 15 3 15 H5.5 L10.5 19.5 Q12 20.5 12 18.5 V5.5 Q12 3.5 10.5 4.5 Z",
            ["M16.2 9.4 L21.4 14.6 M16.2 14.6 L21.4 9.4","M16 11 V13","M16 8.5 Q19.4 12 16 15.5","M15.4 8.6 Q18.8 12 15.4 15.4 M18.8 5.5 Q25 12 18.8 18.5"][volume]]
        if (level >= 0) return ["M4 5.7 H17 Q20 5.7 20 8.7 V15.3 Q20 18.3 17 18.3 H4 Q1 18.3 1 15.3 V8.7 Q1 5.7 4 5.7 Z M23 10 V14",
            plugged ? "M12.2 8.3 L8.4 12.2 H12.4 L9.2 15.7" : ("M4.6 12 H"+(4.6+(level+1)*1.17))]
        // Use the indicator id first, so a font change never changes the action.
        const icon = canDraw && "indicatorBlock" in control ? Controls.paths(control.moduleName) : null
        if (icon) return icon
        switch(code) {
        case "\uf023": return ["M6 10 H18 Q20 10 20 12 V19 Q20 21 18 21 H6 Q4 21 4 19 V12 Q4 10 6 10 Z M7 10 V7 A5 5 0 0 1 17 7 V10","M12 14 V17"]
        case "󰂯": case "󰂲": case "󰂱": return [
            code === "󰂲" ? "M11 7 V2 L17 7 L14 10 M6 18 L11 13 V22 L15.5 17.5" : "M6 6 L17 17 L11 22 V2 L17 7 L6 18",
            code === "󰂲" ? "M3 3 L21 21" : code === "󰂱" ? "M2 12 H3 M20 12 H21" : ""]
        case "󰍹": return ["M5 4 H19 Q22 4 22 7 V14 Q22 17 19 17 H5 Q2 17 2 14 V7 Q2 4 5 4 Z","M12 17 V21 M8 21 H16"]
        case "󰍺": return ["M7 14 H4 Q2 14 2 12 V5 Q2 3 4 3 H16 Q18 3 18 5 V8","M9 8 H20 Q22 8 22 10 V17 Q22 19 20 19 H9 Q7 19 7 17 V10 Q7 8 9 8 Z M12 22 H17"]
        case "\udb80\udd18": case "\udb80\udd19": return ["M2 8 V6 Q2 4 4 4 H20 Q22 4 22 6 V17 Q22 19 20 19 H15","M2 11 A9 9 0 0 1 11 20 M2 15 A5 5 0 0 1 7 20 M2 19.7 V20" + (code === "\udb80\udd19" ? " M10 8 H18 V14 H15" : "")]

        case "\ue900": return ["M4 7.5 L12 3 L20 7.5 V16.5 L12 21 L4 16.5 Z","M4 7.5 L12 12 L20 7.5 M12 12 V21"]
        case "󰇧": return ["M22 12 A10 10 0 1 1 2 12 A10 10 0 1 1 22 12 Z","M2.6 12 H21.4 M12 2.2 C6.6 7 6.6 17 12 21.8 C17.4 17 17.4 7 12 2.2 Z"]
        case "󱚣": return ["M6.5 7.5 H17.5 Q21 7.5 21 11 V16 Q21 19.5 17.5 19.5 H6.5 Q3 19.5 3 16 V11 Q3 7.5 6.5 7.5 Z M12 7.5 V3.5 M10 3 H14","M8.4 12.3 V14.4 M15.6 12.3 V14.4"]
        case "󰋋": return ["M3 14 V12 A9 9 0 0 1 21 12 V14", "M3 13 H6 Q7 13 7 14 V19 Q7 20 6 20 H5 Q3 20 3 18 Z M21 13 H18 Q17 13 17 14 V19 Q17 20 18 20 H19 Q21 20 21 18 Z"]
        case "󰈀": return ["M5 9 V5 H19 V9 M3 9 H21 V20 H3 Z","M8 13 V16 M12 13 V16 M16 13 V16"]
        case "󰤮": return ["M3 4 L21 21 M3 8 L5 6.5 M10 4.8 Q16 3 22 8 M5.5 12 L9 10 M15.5 10 L18.5 12","M8.4 16 Q12 13 15.6 16 M11.8 20 H12.2"]
        case "\uf053": case "\uf054": {
            // Fold both arms through a line. Keep the stroke and center
            // fixed even when the drawer reverses midway through a frame.
            const p = "drawerProgress" in control ? control.drawerProgress : 0
            const ease = p*p*(3 - 2*p)
            const dx = (code === "\uf054" ? 3.5 : -3.5) * (1 - 2*ease)
            // An empty second path adds (0,0) to Qt's optical bounds and
            // pulls the chevron off-axis. Center its transparent guide on
            // the hinge so the measured height stays fixed through the fold.
            return ["M" + (12-dx) + " 5 L" + (12+dx) + " 12 L" + (12-dx) + " 19", "M12 2.5 V21.5"]
        }
        default: return null
        }
    }
    readonly property bool indicator: canDraw && "indicatorBlock" in control
    readonly property bool dots: indicator && control.moduleName === "Tailscale"
    readonly property bool recording: indicator && control.moduleName === "ScreenRecording"
    readonly property bool arrow: code === "\uf053" || code === "\uf054"
    readonly property bool hot: canDraw && control.tooltipHovered
    readonly property bool urgent: canDraw && control.active && control.useActiveColor
    property color ink: urgent ? control.activeColor : hot || (indicator && control.effectiveActive) ? accent : (canDraw ? control.foreground : rim)
    property color glint: urgent ? ink : Qt.tint(ink,Qt.alpha(accent,hot ? .88 : .38))
    Behavior on ink { ColorAnimation { duration: adapter.tintDuration } }
    Behavior on glint { ColorAnimation { duration: adapter.tintDuration } }

    Binding {
        target: adapter.canDraw ? adapter.control : null
        property: "iconComponent"
        value: art
        when: adapter.canDraw && adapter.enabledStyle && !!adapter.drawing
        restoreMode: Binding.RestoreBindingOrValue
    }
    Component {
        id: art
        Shape {
            width: 24; height: 24
            preferredRendererType: Shape.CurveRenderer
            rotation: adapter.arrow && adapter.canDraw ? adapter.control.textRotation : 0
            ShapePath {
                strokeColor: adapter.dots ? Qt.alpha(adapter.ink,.45) : adapter.wifi >= 0 ? Qt.alpha(adapter.ink,.31) : adapter.ink
                strokeWidth: adapter.code === "\uf053" || adapter.code === "\uf054" ? 2.5 : 1.95
                capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                fillColor: adapter.wifi >= 0 || adapter.code === "\uf053" || adapter.code === "\uf054"
                        ? "transparent" : Qt.alpha(adapter.glint,adapter.hot ? .23 : .13)
                PathSvg { path: adapter.drawing ? adapter.drawing[0] : "" }
            }
            ShapePath {
                strokeColor: adapter.arrow ? "transparent" : adapter.glint
                strokeWidth: adapter.dots ? 4.7 : adapter.level >= 0 && !adapter.plugged ? 5.1 : (adapter.wifi >= 0 ? 2.65 : 2.05)
                capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                fillColor: adapter.recording ? adapter.glint : "transparent"
                PathSvg { path: adapter.drawing ? adapter.drawing[1] : "" }
            }
        }
    }
}
