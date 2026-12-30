pragma ComponentBehavior: Bound
import QtQuick 6.11
import qs.Ui as Ui
import qs.Commons as Commons

// This accessory owns paint only. The native field remains in its original
// position with its own focus, input, selection, fingerprint and error UI.
Item {
    id: accessory
    enabled: false
    property Item media
    property bool invalid: false
    property bool useImage: false
    property var nativeBorder
    property string typeface: "Adwaita Sans"
    readonly property Item frame: {
        if (!media || !media.parent) return null
        const fields = media.parent.children.filter(child => child instanceof Ui.BorderSurface)
        return fields.length === 1 ? fields[0] : null
    }
    readonly property Item notice: media && media.parent
        ? media.parent.children.find(child => child.objectName === "fingerprintUnavailableNotice") ?? null : null
    // Only the passive, unnamed label can shrink. TextInput and the named
    // fingerprint glyph keep all their native sizing and focus behavior.
    readonly property Item label: frame
        ? frame.children.find(child => child instanceof Text && !child.objectName) ?? null : null
    readonly property real room: media ? Math.max(0, media.width - 32) : 0
    // Preserve Omarchy's geometry on ordinary displays. On narrow logical
    // screens leave a gutter at both ends, even during the native shake.
    Binding {
        target: accessory.frame
        property: "width"
        when: !!accessory.frame && accessory.room > 0 && accessory.room < 381
        value: accessory.room
        restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: accessory.notice
        property: "width"
        when: !!accessory.notice && accessory.room > 0
        value: accessory.room
        restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: accessory.notice
        property: "wrapMode"
        when: !!accessory.notice
        value: Text.WordWrap
        restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: accessory.notice
        property: "height"
        when: !!accessory.notice
        value: accessory.media ? Math.min(accessory.room < 381 ? 54 : 72, Math.max(18, accessory.media.height / 2 - 68)) : 0
        restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: accessory.notice
        property: "fontSizeMode"
        when: !!accessory.notice
        value: Text.Fit
        restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: accessory.notice
        property: "minimumPixelSize"
        when: !!accessory.notice
        value: 12
        restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: accessory.notice
        property: "font.pixelSize"
        when: !!accessory.notice && accessory.room > 0 && accessory.room < 381
        value: Math.min(Commons.Style.font.heading, Math.max(14, Math.round(accessory.room / 17)))
        restoreMode: Binding.RestoreBindingOrValue
    }
    // Measure the public prompt in the active language. Wrap only when
    // even its minimum one-line size would overflow the reserved space.
    TextMetrics {
        id: prompt
        text: Commons.I18n.t("lock.enterPassword")
        font.family: accessory.typeface
        font.weight: Font.Medium
        font.pixelSize: 13
    }
    readonly property bool compactPrompt: !!label && prompt.advanceWidth > label.width - 2
    Binding {
        target: accessory.label
        property: "wrapMode"
        when: !!accessory.label
        value: accessory.compactPrompt ? Text.WordWrap : Text.NoWrap
        restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: accessory.label
        property: "font.pixelSize"
        when: accessory.compactPrompt
        value: accessory.label ? Math.max(12, Math.min(17, Math.floor(accessory.label.width / 8))) : 13
        restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: accessory.label
        property: "maximumLineCount"
        when: !!accessory.label
        value: 2
        restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: accessory.label
        property: "fontSizeMode"
        when: !!accessory.label
        value: accessory.compactPrompt ? Text.Fit : Text.HorizontalFit
        restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: accessory.label
        property: "minimumPixelSize"
        when: !!accessory.label
        value: 12
        restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: accessory.label
        property: "font.family"
        when: !!accessory.label
        value: accessory.typeface
        restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: accessory.label
        property: "font.weight"
        when: !!accessory.label
        value: Font.Medium
        restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: accessory.notice
        property: "font.family"
        when: !!accessory.notice
        value: accessory.typeface
        restoreMode: Binding.RestoreBindingOrValue
    }
    GlassLens {
        id: glass
        parent: accessory.frame
        anchors.fill: parent
        z: -1
        wallpaper: accessory.useImage && accessory.frame && accessory.media.ready ? accessory.media.current : null
        invalid: accessory.invalid
        accent: Commons.Color.accent
        solid: Commons.Color.lock.background.a >= .999
        radius: 25
        sampleCenter: Qt.point(
            wallpaper ? parent.x + width / 2 - accessory.media.x + accessory.travel : 0,
            wallpaper ? parent.y + height / 2 - accessory.media.y : 0)
    }
    // Track Omarchy's existing short failure shake. No per-frame timer.
    property Translate offset: null
    onFrameChanged: {
        const motion = frame && frame.transform.length ? frame.transform[0] : null
        offset = motion instanceof Translate ? motion : null
    }
    readonly property real travel: offset ? offset.x : 0
    readonly property bool tinted: useImage && !!media && media.ready && !glass.solid

    // Only exchange the native paint once the lens is ready. A missing
    // wallpaper, unsupported renderer or failed shader keeps the native face.
    Binding {
        target: accessory.frame
        property: "color"
        when: !!accessory.frame
        value: glass.ready ? "transparent" : accessory.tinted
            ? Qt.alpha(Commons.Color.lock.background, .23) : Commons.Color.lock.background
        restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: accessory.frame
        property: "radius"
        when: !!accessory.frame && accessory.tinted
        value: glass.radius
        restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: accessory.frame
        property: "borderSpec"
        when: !!accessory.frame
        value: glass.ready ? Commons.Border.flat("transparent", 2) : accessory.nativeBorder
        restoreMode: Binding.RestoreBindingOrValue
    }
}
