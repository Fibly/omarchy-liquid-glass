import QtQuick
import "../qml" as FG

Window {
    id: frame
    visible: true
    width: 360
    height: 340
    color: "#433061"
    FG.GlassPanel {
        id: capsule
        visible: false
        capsule: true
    }
    FG.GlassPanel {
        id: panel
        anchors.fill: parent
        anchors.margins: 18
        Column {
            anchors.fill: parent
            anchors.margins: panel.inset
            spacing: FG.Tokens.spaceLg
            FG.GlassField { id: field; width: parent.width; placeholderText: "Search"; Accessible.name: "Search" }
            FG.GlassSwitch { id: dim; text: "Reduce transparency"; width: parent.width }
            FG.GlassMeter { id: meter; width: parent.width; label: "Memory"; detail: "8.6 GiB of 16 GiB"; value: .54 }
            FG.GlassButton { id: action; text: "Apply"; primary: true; width: parent.width }
        }
        opaque: dim.checked
    }
    Timer {
        interval: 140
        repeat: true
        running: true
        property int count: 0
        onTriggered: {
            if (count++ === 0) {
                const tones = { base: "#181324", deep: "#100919", rim: "#fef1df", glow: "#fab49c",
                                flash: "#ffa678", accent: "#ffcd97", reflection: "#cfabfe" }
                if (!Qt.colorEqual(capsule.accent, FG.Tokens.colorAccent)) { Qt.exit(1); return }
                capsule.tones = tones
                for (const key of Object.keys(tones)) {
                    if (!Qt.colorEqual(capsule[key], tones[key])) { Qt.exit(1); return }
                }
                capsule.tones = { accent: "#87dfc4" }
                if (!Qt.colorEqual(capsule.glow, "#87dfc4")) { Qt.exit(1); return }
                capsule.tones = {}
                for (const key of Object.keys(tones)) {
                    if (!Qt.colorEqual(capsule[key], panel[key])) { Qt.exit(1); return }
                }
                if (capsule.density !== FG.Tokens.alphaPortable) { Qt.exit(1); return }
                capsule.stripLightness = 0
                if (capsule.density !== FG.Tokens.alphaBar) { Qt.exit(1); return }
                capsule.stripLightness = 1
                if (capsule.density !== FG.Tokens.alphaBar + FG.Tokens.alphaBarBoost) { Qt.exit(1); return }
                capsule.bright = true
                if (capsule.density !== FG.Tokens.alphaBright) { Qt.exit(1); return }
                if (!meter.available || meter.amount !== .54 || panel.opaque || !action.width || field.height < 36
                        || !meter.Accessible.name.includes(meter.detail)) {
                    Qt.exit(1)
                    return
                }
                dim.toggle()
                meter.value = -1
                field.text = "Fibly"
            } else {
                if (meter.available || meter.Accessible.name.includes(meter.detail) || !panel.opaque || field.text !== "Fibly") Qt.exit(1)
                else Qt.quit()
            }
        }
    }
}
