import QtQuick
import "../components/plugins/fibly.bar" as Bar
import "../components/plugins/fibly.bar/BarModel.js" as Model

Item {
    id: surface
    // During plugin replacement the bar surface starts without a width.
    width: 0
    height: 42
    Item {
        id: strip
        width: Math.max(800, surface.width)
        height: surface.height
        transformOrigin: Item.Left
        scale: Model.fitScale(surface.width, width)
        Item {
            id: button
            x: 713
            width: 27
            height: parent.height
            property string text: "\uf054"
            property real textRotation: 0
            property real drawerProgress: 0
            property Component iconComponent: null
            property bool tooltipHovered: false
            property bool active: false
            property color foreground: "#f8f8fb"
            Loader {
                id: icon
                anchors.centerIn: parent
                sourceComponent: button.iconComponent
            }
        }
    }
    Bar.GlassSymbol {
        id: adapter
        control: button
        enabledStyle: true
        tintDuration: 0
        accent: "#65acee"
        rim: "#ecf3ff"
    }

    function closeTo(actual, expected, label) {
        if (!Number.isFinite(actual) || Math.abs(actual - expected) > 0.01)
            throw Error(label + " got " + actual + ", expected " + expected)
    }

    Timer {
        interval: 10
        running: true
        onTriggered: {
            try {
                let count = 0
                for (const pair of [[0, 1], [1440, 1], [640, 0.8], [0, 1], [800, 1]]) {
                    surface.width = pair[0]
                    closeTo(strip.scale, pair[1], "Bar scale")
                    for (const code of ["\uf053", "\uf054"]) {
                        button.text = code
                        for (const progress of [0, 0.2, 0.42, 0.5, 0.8, 1, 0.46, 0]) {
                            button.drawerProgress = progress
                            const shape = icon.item
                            const b = shape.boundingRect
                            const mapped = shape.mapToItem(icon, b.x, b.y, b.width, b.height)
                            closeTo(mapped.x + mapped.width / 2, 12, "Chevron center x")
                            closeTo(mapped.y + mapped.height / 2, 12, "Chevron center y")
                            closeTo(mapped.height, 19, "Optical height")
                            if (progress === 0.5 || progress === 0 || progress === 1)
                                closeTo(mapped.width, progress === 0.5 ? 2.5 : 9.5, "Fold width")
                            closeTo(shape.rotation, 0, "Rotation")
                            count++
                        }
                    }
                }
                button.text = "Custom action"
                if (button.iconComponent !== null) throw Error("Unknown icon was replaced")
                console.info("Bar geometry checks passed", count)
                Qt.exit(0)
            } catch (error) {
                console.error(error)
                Qt.exit(1)
            }
        }
    }
}
