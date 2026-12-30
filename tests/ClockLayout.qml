import QtQuick 6.11
import qs.Commons as Commons

LockView {
    id: fixture
    width: 1280
    height: 720
    readonly property var accessory: children.find(item => item instanceof Loader)

    function requireState(ok, what) {
        if (!ok) throw Error([Commons.I18n.formatLocale, width, height, Commons.Style.fontScale, what].join(" "))
    }

    function check() {
        const face = accessory.item
        requireState(!accessory.enabled && !!face && !face.activeFocus, "passive clock")
        requireState(face.wallpaper === backdrop, "tint on wallpaper")
        const cluster = face.children.find(item => item instanceof Column)
        cluster.forceLayout()
        const [symbol, date, row] = cluster.children
        const [digits, period] = row.children
        requireState(cluster.y >= 0 && cluster.y + cluster.height <= (height - fieldHeight) / 2 - 16, "field clearance")
        requireState(Math.abs(cluster.x + cluster.width / 2 - width / 2) <= 1, "cluster center")
        requireState(Math.abs(digits.x + digits.width / 2 - row.width / 2) <= 1, "digit center")
        requireState(date.text.length && date.paintedWidth <= date.width + 2, "date fit")
        requireState(digits.paintedWidth <= digits.width + 2 && digits.text.length, "time fit")
        requireState((!symbol.visible || symbol.y + symbol.height <= date.y) && date.y + date.height <= row.y, "line overlap")
        if (period.visible) {
            requireState(period.x >= -1 && period.x + period.width <= row.width + 1, "period clipped")
            const left = (row.width - digits.paintedWidth) / 2
            requireState(face.suffixAt === 0 ? period.x + period.width < left : period.x > left + digits.paintedWidth,
                         "period placement")
            requireState(Math.abs(digits.y + digits.baselineOffset - period.y - period.baselineOffset) <= 3, "baseline")
        }
    }

    Component.onCompleted: Qt.callLater(() => {
        try {
            requireState(accessory && accessory.active, "missing clock")
            let count = 0
            for (const size of [[1280,720], [1440,960], [720,1280], [640,360], [320,300], [260,291]]) {
                width = size[0]
                height = size[1]
                for (const scale of [.9, 1, 1.4]) {
                    Commons.Style.fontScale = scale
                    for (const locale of Commons.I18n.formats) {
                        // Emulate a new preview after each language switch.
                        loadBackground = false
                        Commons.I18n.formatLocale = locale
                        loadBackground = true
                        for (const hour of [0, 9, 12, 23]) {
                            accessory.item.instant = new Date(2026, 8, 30, hour, 58)
                            check()
                            ++count
                        }
                    }
                }
            }
            height = 220
            requireState(!accessory.active && !accessory.item, "short screen fallback")
            height = 720
            width = 1280
            requireState(accessory.active && accessory.item, "resize")
            loadBackground = false
            requireState(!accessory.active && !accessory.item, "idle timer retained")
            backdrop.objectName = "unavailable"
            loadBackground = true
            requireState(accessory.item && !accessory.item.wallpaper, "no wallpaper fallback")
            console.info("Clock geometry checks passed", count)
            Qt.exit(0)
        } catch (error) {
            console.error(error)
            Qt.exit(1)
        }
    })
}
