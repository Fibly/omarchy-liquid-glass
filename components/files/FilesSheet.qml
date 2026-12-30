import QtQuick
import "liquid"

// Overlays share the kit's rounded pearl contour. These live over other
// text in the same window, so the face needs almost full ink coverage.
GlassPanel {
    tones: theme.glass
    density: .975
    radius: Tokens.radiusPanel
    opaque: !!theme.solid || GraphicsInfo.api === GraphicsInfo.Software
    reducedMotion: !!theme.reducedMotion
}
