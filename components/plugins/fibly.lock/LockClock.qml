pragma ComponentBehavior: Bound
import QtQuick 6.11
import QtQuick.Shapes
import QtQuick.Effects
import qs.Commons as Commons

// Passive, minute-resolution accessory. There is no ticker when the
// wallpaper and its lock view are hidden.
Item {
    id: face
    readonly property var locale: Qt.locale(Commons.I18n.formatLocale)
    // Match the installed Noto script faces when Adwaita Sans lacks
    // the OpenType shaping needed by the date or the time marker.
    readonly property string typeface: {
        const script = { bn: "Bengali", hi: "Devanagari", si: "Sinhala", ta: "Tamil" }[locale.name.slice(0, 2)]
        return script ? "Noto Sans " + script : "Adwaita Sans"
    }
    readonly property real textScale: Math.max(.9, Math.min(1.4, Commons.Style.fontScale))
    readonly property bool compact: height < 172
    readonly property int clockSize: Math.round(Math.min(88 * textScale, height * (compact ? .41 : .285), width * .17))
    readonly property int dateSize: Math.max(13, Math.round(Math.min(17 * textScale, height * .12)))
    property date instant: new Date()
    readonly property string timeText: instant.toLocaleTimeString(locale, Locale.ShortFormat)
    readonly property string dayPart: instant.getHours() < 12 ? locale.amText : locale.pmText
    readonly property int suffixAt: dayPart ? timeText.indexOf(dayPart) : -1
    readonly property string digits: suffixAt < 0 ? timeText : timeText.replace(dayPart, "").trim()

    function refresh() {
        instant = new Date()
        // Schedule by epoch time so a repeated daylight-saving hour still
        // advances by a minute. The small offset avoids an early minute tick.
        minute.interval = 60040 - instant.getTime() % 60000
        minute.restart()
    }
    Component.onCompleted: refresh()
    onVisibleChanged: if (visible) refresh(); else minute.stop()
    Timer { id: minute; onTriggered: face.refresh() }

    // Put the tint on the wallpaper before Omarchy blurs it. This keeps
    // labels and the reader status clear on snow as well as dark photos,
    // without a second blur, a halo, or a veil over the native field.
    property Item wallpaper
    // Reuse the existing blur on the chosen wallpaper or video poster.
    // Leave the native ready, visibility and blurEnabled bindings intact.
    onWallpaperChanged: {
        if (!wallpaper || !wallpaper.parent) return
        for (const effect of wallpaper.parent.children) {
            if (effect instanceof MultiEffect && effect.source === wallpaper) {
                effect.blur = .14
                effect.saturation = .52
            }
        }
    }
    Rectangle {
        parent: face.wallpaper || face
        anchors.fill: parent
        enabled: false
        gradient: Gradient {
            GradientStop { position: 0; color: face.compact ? "#940a0f1b" : "#600a0f1b" }
            GradientStop { position: face.compact ? .12 : .165; color: "#b50b1020" }
            GradientStop { position: .53; color: "#c2090f1e" }
            // Keep two lines of reader feedback in the dark area on compact
            // displays. Its offset below the center stays fixed in pixels.
            GradientStop {
                position: face.wallpaper ? Math.max(.67, Math.min(.94, .5 + (58 + 54 * face.textScale) / Math.max(1, face.wallpaper.height))) : .67
                color: face.wallpaper ? "#bd090f1e" : "#99090f1e"
            }
            GradientStop { position: 1; color: face.wallpaper ? "#27090f1e" : "#00090f1e" }
        }
    }

    Column {
        id: cluster
        width: Math.min(face.width - 32, 720)
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round((face.height - height) * .62)
        spacing: face.compact ? 0 : 5

        Shape {
            visible: face.height >= 222
            anchors.horizontalCenter: parent.horizontalCenter
            width: 24
            height: 26
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: 1.9
                strokeColor: "#f7f9ff"
                fillColor: Qt.alpha(Commons.Color.accent, .19)
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: "M7 11V8a5 5 0 0 1 10 0v3 M6.8 11H17.2Q20 11 20 14v6Q20 23 17.2 23H6.8Q4 23 4 20v-6Q4 11 6.8 11Z M12 16v2" }
            }
        }
        Text {
            width: parent.width
            textFormat: Text.PlainText
            text: face.instant.toLocaleDateString(face.locale, Locale.LongFormat)
            horizontalAlignment: Text.AlignHCenter
            font.family: face.typeface
            font.weight: Font.Medium
            font.pixelSize: face.dateSize
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 12
            elide: Text.ElideRight
            color: "#edf3ff"
            style: Text.Raised
            styleColor: "#55070b15"
        }
        Item {
            width: parent.width
            height: face.clockSize * 1.1
            // Respect the locale's marker position. The digits stay on
            // the center line, even if the period changes its width.
            Text {
                id: clock
                anchors.centerIn: parent
                width: parent.width - (period.visible ? 2 * (period.width + 8) : 0)
                horizontalAlignment: Text.AlignHCenter
                textFormat: Text.PlainText
                text: face.digits
                renderType: Text.CurveRendering
                font.family: face.typeface
                font.pixelSize: face.clockSize
                font.weight: Font.DemiBold
                font.features: ({ "tnum": 1 })
                font.letterSpacing: -face.clockSize * .032
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 22
                color: "#f8fbff"
                style: Text.Raised
                styleColor: "#55070b15"
            }
            Text {
                id: period
                visible: face.suffixAt >= 0
                textFormat: Text.PlainText
                text: face.dayPart
                font.family: face.typeface
                font.pixelSize: Math.max(12, Math.round(face.clockSize * .23))
                font.weight: Font.Medium
                color: "#edf3ff"
                elide: Text.ElideRight
                width: Math.min(implicitWidth, parent.width * .20)
                x: (parent.width + (face.suffixAt === 0 ? -1 : 1) * (clock.paintedWidth + 16 + width) - width) / 2
                anchors.baseline: clock.baseline
                anchors.baselineOffset: -2
            }
        }
    }
}
