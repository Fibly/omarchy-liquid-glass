pragma ComponentBehavior: Bound
import QtQuick 6.11
import "clock" as GlassClock
import Quickshell
import Quickshell.Wayland
import qs.Commons

// A small, focus-free backdrop for cards painted on a monitor-sized host.
// Keep the substrate a pixel inside the card, clear of its antialiased edge.
PanelWindow {
    id: plate
    required property rect geometry
    property rect viewport: geometry
    required property real curve
    required property color tint
    required property color reflected
    required property bool present
    property real strength: 1
    property real shade: .14
    property real focal: .18
    property real hot: 0
    property bool rendered: present && geometry.width > 5 && geometry.height > 5
    visible: rendered
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "fibly-card-lens"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    anchors.left: true
    anchors.top: true
    margins.left: Math.round(viewport.x)+1
    margins.top: Math.round(viewport.y)+1
    implicitWidth: Math.max(1,Math.round(viewport.width)-2)
    implicitHeight: Math.max(1,Math.round(viewport.height)-2)
    color: "transparent"
    mask: Region {}
    GlassClock.PanelFinish {
        x: plate.geometry.x - plate.viewport.x
        y: plate.geometry.y - plate.viewport.y
        width: Math.max(0,plate.geometry.width-2)
        height: Math.max(0,plate.geometry.height-2)
        opacity: Math.max(0,Math.min(1,plate.strength))
        curve: plate.curve
        tint: plate.tint
        reflected: plate.reflected
        shade: plate.shade
        focal: plate.focal
        hot: plate.hot
    }
}
