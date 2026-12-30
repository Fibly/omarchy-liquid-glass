// No lock process or input. Test the actual packaged accessory on a blank
// surface with Omarchy's geometry. Avoid sampling text in the pixel checks.
import QtQuick 6.11
import qs.Commons as Commons

Window {
    id: root
    width: 640
    height: 360
    visible: true
    color: "#101321"
    Loader {
        id: host
        sourceComponent: LockView { width: 640; height: 360 }
    }
    readonly property Item preview: host.item
    readonly property bool absent: Qt.application.arguments.includes("absent")
    property bool software: Qt.application.arguments.indexOf("software") >= 0
    readonly property var phases: absent ? ["bands"] : software ? ["bands","narrow","tiny","solid","missing"] :
        ["bands","white","black","failure","move","narrow","tiny","solid","restore","missing","return","cached"]
    property int step: 0

    function fail(message) {
        console.error("Lens test", phases[step], message)
        Qt.exit(1)
    }
    function render() {
        const phase = phases[step]
        if (phase === "cached") {
            // A fresh instance in the same window reuses Qt's shader information.
            host.active = false
            host.active = true
        }
        preview.width = phase === "narrow" ? 320 : phase === "tiny" ? 260 : 640
        preview.errorState = phase === "failure"
        preview.travel = phase === "move" ? -14 : 0
        Commons.Color.solid = phase === "solid"
        preview.loadBackground = phase !== "missing"
        const plain = ["black","white","failure"].includes(phase)
        preview.picture = "in-" + (plain ? (phase === "black" ? "black" : "white") : "bands") + ".ppm"
        settle.restart()
    }
    Timer {
        id: settle
        interval: 135
        onTriggered: {
            const phase = root.phases[root.step]
            const fallback = root.software || root.absent || phase === "solid" || phase === "missing"
            const panel = preview.panel
            if (!panel || panel.activeFocus || panel.borderSpec.native !== fallback
                    || (panel.color.a > 0) !== fallback) return root.fail("native fallback")
            if ((root.software || root.absent) && phase === "bands" && Math.abs(panel.color.a - .23) > .01)
                return root.fail("tint applied twice")
            if (Math.abs(panel.x + panel.width / 2 - preview.width / 2) > .51 ||
                Math.abs(panel.y + panel.height / 2 - preview.height / 2) > .51 ||
                panel.width !== Math.min(381,preview.width - 32) ||
                preview.prompt.truncated || preview.prompt.paintedWidth > preview.prompt.width + 1 ||
                preview.prompt.paintedHeight > preview.prompt.height - 10 || preview.reader.truncated ||
                preview.reader.paintedWidth > preview.reader.width + 1 ||
                preview.reader.paintedHeight > preview.reader.height + 1 ||
                preview.reader.width !== preview.width - 32 || preview.reader.wrapMode !== Text.WordWrap ||
                preview.reader.y + preview.reader.height > preview.height)
                return root.fail("field center")
            if (!fallback) {
                const lens = panel.children.find(item => item.ready === true)
                if (!lens || lens.enabled || lens.z >= 0 || lens.activeFocus
                        || lens.width !== panel.width || lens.height !== panel.height
                        || lens.wallpaper !== preview.photo || lens.invalid !== preview.errorState
                        || Math.abs(lens.sampleCenter.x - preview.width / 2 - preview.travel) > .51)
                    return root.fail("image, stacking or state")
            }
            if (!preview.grabToImage(result => {
                if (!result.saveToFile(phase + ".ppm")) return root.fail("pixel export")
                if (++root.step >= root.phases.length) Qt.quit()
                else root.render()
            }, Qt.size(640,360))) root.fail("scene not ready")
        }
    }
    Component.onCompleted: Qt.callLater(render)
}
