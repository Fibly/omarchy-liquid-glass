# Fibly Liquid Glass

**Kit 1.1** · [Layout, type and handoff](PATTERNS.md) · [Component reference](COMPONENTS.md) · [Wallpaper optics](MATERIAL.md) · [Version changes](../CHANGELOG.md)

Open the [interactive reference](../examples/index.html) directly in a browser. Switch from Iris to Dawn. The ink behind the clock should get darker while the text stays light. Move the pointer across the launcher. A narrow reflection follows the pointer and the search field stays still.

Choose the three small meters beside the battery, then select **Refresh sample**. Each miniature bar follows the corresponding reading. The percentages stay on one vertical axis while the details change. Use Escape to return to the launcher.

In the launcher, type a name, use the arrow keys to browse matches and press Enter to open one. Select **Focus** for a sample reminder. Hover over it to pause the clockwise edge or press Escape to dismiss it.

This guide describes the Fibly desktop and the portable controls in [omarchy-liquid-glass](../library/). Desktop panels use compositor refraction. Ordinary web panels combine backdrop blur with surface light. Qt Quick panels rely on the host for backdrop blur. For a standalone control on a known image, the web and Qt kits share a wallpaper lens shader. All three share the same visual priorities.

1. **Protect the task.** Set the text, reading order and hit areas before tuning transparency.
2. **Keep one surface per group.** The horizontal bar uses three capsules when space allows and one continuous strip on narrow displays. A settings panel has one outer pane, quiet rows and one primary action. Keep the gaps between surfaces clear.
3. **Give color a job.** The background sets the tint. Its brightest distinct detail lights the rim, active marker and meters. The button label remains legible when either color changes.
4. **Move the material with the content.** A panel closes with its reflection, blur and input region. No bright rectangle should linger after the last label fades.

## Use regular app icons

In the launcher, app grid, dock, menus, system tray, Files and notifications, use the icon supplied by the app or the user's icon theme. If it's missing, use the system's stock application icon and keep the app name available.

Keep the artwork's colors, silhouette, transparency and aspect ratio intact. Never generate a replacement or add a glass plate, rim or reflection to an icon. Apply glass to the panel. Show focus and selection on the row or with a separate marker below the icon.

The [24-unit grid](PATTERNS.md#use-icons-and-live-readings) is for UI glyphs such as search, back and close. The offline reference uses sample artwork for its demo apps.

## Start with a working app

The focus timer is a small offline app with browser and Qt Quick versions. Each uses the same [countdown logic](../library/examples/timer.js) and original [lake illustration](../library/examples/horizon.svg). The browser draws a blurred surface. The native example uses a denser body over the illustration so it can run in Qt's software renderer.

| Platform | Run it | Adapt it |
| --- | --- | --- |
| Browser | Open [focus.html](../library/examples/focus.html) in place | Keep `focus.html`, `timer.js` and `horizon.svg` together, with the [web kit](../library/web/) in the neighboring `web` directory |
| Qt Quick | From the repository root, run `qml6 library/examples/Focus.qml` | Embed [FocusView.qml](../library/examples/FocusView.qml) in an existing window or use [Focus.qml](../library/examples/Focus.qml). Keep the same model and illustration beside the view and the [Qt kit](../library/qml/) in the neighboring `qml` directory. Install Qt SVG image support for the illustration |

Set a duration from 1 to 180 whole minutes. Press Enter in the minutes field to start. Escape pauses a running timer. Use Tab and Space to resume, reset or change the display settings. The native view scrolls the focused control into sight when the window is short. Both versions calculate remaining time from a deadline, so an overdue update catches up on the next tick. Changing the system clock can change the remaining time. Sessions end when the window closes.

## Use the library

The [source tokens](../library/tokens.json) are grouped by purpose. Each group has a unit. Color values are opaque sRGB hex strings. Alpha values live separately so Qt and CSS can apply their own channel order. Sizes use logical pixels at the base text scale. CSS variables use kebab case. Qt properties use lower camel case.

| Source | Web | Qt Quick |
| --- | --- | --- |
| `color.accent` | `var(--fg-color-accent)` | `FG.Tokens.colorAccent` |
| `space.panel` | `var(--fg-space-panel)` | `FG.Tokens.spacePanel` |
| `radius.panel` | `var(--fg-radius-panel)` | `FG.Tokens.radiusPanel` |
| `motion.enter` | `var(--fg-motion-enter)` | `FG.Tokens.motionEnter` |
| `ease.settle` | `var(--fg-ease-settle)` | `FG.Tokens.easeSettle` |

Use [Design tokens in the interactive reference](../examples/index.html#tokens) to map names. Choose **All categories**, search for `space.panel`, then copy the CSS or Qt Quick expression. The search also understands the expressions in the table. **Palette** exports the colors sampled from the main preview. **All tokens** exports the versioned defaults in the original JSON structure. Treat the sampled colors as an override in your app.

### Web

Copy [library/web](../library/web/) into the app or install that local directory through your package manager. For example, run `npm install ./library/web` from a project containing this checkout's library directory. Link both stylesheets in order. This example assumes the app serves them from a sibling `web` directory.

```html
<link rel="stylesheet" href="web/tokens.css">
<link rel="stylesheet" href="web/glass.css">

<section class="fg-glass fg-panel fg-stack" aria-labelledby="power-title"
         style="width: min(100%, var(--fg-size-resource-panel))">
  <h2 id="power-title">Power</h2>
  <label class="fg-switch">
    Stay awake
    <input type="checkbox" role="switch">
  </label>
  <label class="fg-meter">
    <span>Battery</span><span>76%</span>
    <progress max="100" value="76">76%</progress>
  </label>
  <button type="button" class="fg-button fg-primary">Apply</button>
</section>

<script src="web/glass.js"></script>
<script>
  const pane = document.querySelector(".fg-panel");
  const dispose = FiblyGlass.bind(pane);
  // Call dispose() when the app removes the pane.
</script>
```

The example caps the face at 366 px. `fg-panel` supplies 18 px insets. The `fg-stack` grid adds 16 px between children, clears default heading and paragraph margins and stretches the switch across the column. At full size the switch track, meter and action align 348 px from the leading edge. In a custom layout, leave 12–16 px between rows. Wire the action to the host's settings. Keep explicit labels on search fields. Set `type="button"` on actions inside forms unless they submit.

| Role | Classes or markup | Behavior |
| --- | --- | --- |
| Surface | `fg-glass` with `fg-panel`, `fg-bar`, `fg-launcher` or `fg-toast` | Adds one rim and a backdrop where supported |
| Content column | `fg-stack` on the panel or a nested group | One grid column with 16 px gaps. Adds no surface, padding or border |
| Workspaces | Add `fg-workspaces` to a bar with numbered buttons | Use `aria-pressed` for the active workspace and `data-fg-occupied` for each workspace with windows |
| Action | `fg-button`, optional `fg-primary` | Use `disabled` and `aria-pressed` for true toggle buttons |
| List item | `fg-row` on a button or link | Mark the current item with `aria-current="true"` |
| Text input | `fg-field` | Pair `aria-invalid="true"` with a visible explanation |
| Switch | `label.fg-switch` with a checkbox | Checked position and color communicate state |
| Meter | `label.fg-meter` with label and value spans, then a progress element | Update visible numbers and progress together |

For a compact reading, put optional units or context inside the first span. The detail shortens first when space is limited.

```html
<label class="fg-meter">
  <span>Memory <small>8.6 GiB of 16 GiB</small></span>
  <span>54%</span>
  <progress value="54" max="100">54%</progress>
</label>
```

The optional [glass.js](../library/web/glass.js) exposes `FiblyGlass` in a classic script or the same API via CommonJS. Bind once per root. It delegates pointer events and handles dynamically inserted panes. A component framework can call the returned disposer in its unmount hook. No helper reads the system wallpaper, persists a file or sends a network request.

Use `showToast` for a brief, nonessential status. It returns a dismissal function. Hover and keyboard focus both pause expiration. Calling it again on the same element replaces the existing timer and outline. Reduced motion uses a static rim. Keep errors that require a decision visible until the user acts.

```html
<div id="saved" class="fg-glass fg-toast" role="status" hidden>Saved</div>
<script>
  const dismiss = FiblyGlass.showToast(document.getElementById("saved"), 5000)
  // Call dismiss() for an early close or before removing the element.
</script>
```

```js
function updateArtwork(root, decodedImage) {
  try {
    const palette = FiblyGlass.sample(decodedImage)
    FiblyGlass.setPalette(root, palette)
    root.removeAttribute("data-fg-solid")
  } catch {
    // Canvas may reject an unreadable image. Keep the controls usable.
    root.setAttribute("data-fg-solid", "")
  }
}
```

Keep user-selected solid mode on an ancestor so an artwork change cannot override it. `sample` accepts a decoded, readable image or canvas. `colors(imageData)` accepts small sRGB RGBA samples. `setPalette(element, palette)` accepts their output or the desktop sampler's colors. It filters known keys and applies lightness guards. It preserves unprovided properties. The web sampler returns `stripLightness` for its whole input. For local readings, sample each capsule's backdrop separately or pass the matching value from the desktop sampler's three-value `strip` array.

| Attribute on a containing element | Effect |
| --- | --- |
| `data-fg-bright` | Increases the body density for bright artwork |
| `data-fg-strip` | Enables the desktop bar density curve with `--fg-strip-lightness` from 0 to 1. The bright preset takes precedence |
| `data-fg-solid` | Uses an opaque face and disables backdrop blur |
| `data-fg-still` | Stops kit transitions and pointer tracking |

These attributes use presence. Remove the attribute to switch a mode off. CSS also responds to reduced motion, reduced transparency, increased contrast and forced colors. Without backdrop-filter support, the pane starts opaque.

### Qt Quick

Copy the entire [qml directory](../library/qml/), including `qmldir` and `Tokens.qml`. This example lives beside the directory. Use Qt 6.8 or newer with Qt Quick, Qt Quick Shapes and Qt Quick Templates for the base controls. The optional [wallpaper lens](MATERIAL.md#qt-quick) imports Qt Quick 6.11 and ships a shader built with Qt Shader Tools 6.12.1. The package works independently of Quickshell.

```qml
import QtQuick
import "qml" as FG

FG.GlassPanel {
    id: pane
    width: 328
    height: body.implicitHeight + 2 * inset
    property bool still: false
    reducedMotion: still
    opaque: solid.checked

    Column {
        id: body
        x: pane.inset
        y: pane.inset
        width: pane.width - 2 * x
        spacing: FG.Tokens.spaceLg

        FG.GlassField {
            width: parent.width
            placeholderText: "Find a widget"
            Accessible.name: "Find a widget"
            reducedMotion: pane.still
        }
        FG.GlassSwitch {
            id: solid
            text: "Solid panels"
            width: parent.width
            reducedMotion: pane.still
        }
        FG.GlassMeter {
            width: parent.width
            label: "Memory"
            detail: "8.6 GiB of 16 GiB"
            value: 0.54
            reducedMotion: pane.still
        }
        FG.GlassButton {
            width: parent.width
            primary: true
            text: "Done"
            reducedMotion: pane.still
            onClicked: pane.visible = false
        }
    }
}
```

`GlassPanel` exposes `base`, `deep`, `accent`, `glow`, `reflection`, `density`, `radius` and `inset`. Child coordinates start at the outer edge. Use `capsule: true` for a bar, `bright: true` for snow or sky, `opaque: true` without a suitable backdrop. Properties on the panel do not cascade. Pass `accent`, `reducedMotion` and `highContrast` to controls. Use `touch: true` on the button, switch and field for larger targets. Bind the field's `invalid` property to validation state and show the reason nearby.

On a capsule over a host-filtered backdrop, set `stripLightness` to the local lightness value from 0 to 1 to use the desktop density curve. Leaving it unset retains the denser portable default. The host must supply the blur and brightness treatment. A plain white rectangle beneath an unfiltered Qt panel needs the bright or opaque preset.

The meter accepts a normalized number. It clamps above one and displays an em dash for negative or non-finite values. Preserve a zero measurement. Optional `detail` text shares the label baseline, stays in the accessible name when truncated and disappears if the reading becomes unavailable. In a native app, bind a central settings object to the panel and its controls, including text scale and accessibility preferences. Multiply type sizes and spacing once at that boundary.

### Follow the desktop palette

Apps can opt in to the same colors as the desktop. The Omarchy wallpaper sampler publishes a small JSON object at `$XDG_RUNTIME_DIR/omarchy-glass-active.json`. The app can follow palette changes without opening the original image. Both kits work independently when the file or the host integration is absent.

**Qt host.** Add [glasspalette.h](../library/qt/glasspalette.h) to the application. Install the bridge once on the QML engine before loading the first view. Keep your existing module and root type in the last line.

```cpp
#include "glasspalette.h"

// Inside main(), after creating the QGuiApplication
QQmlApplicationEngine engine;
installGlassPalette(engine);
engine.loadFromModule("MyApp", "Main");
```

The bridge uses Qt's file watcher and exposes `desktopGlass.tones` as a map of `QColor` values. Bind the panel to it so the view updates when the wallpaper changes. Pass the resolved accent to the controls.

```qml
FG.GlassPanel {
    id: card
    tones: desktopGlass.tones
    FG.GlassMeter {
        anchors.centerIn: parent
        width: card.width - 2 * card.inset
        label: "Memory"
        value: 0.54
        accent: card.accent
    }
}
```

Use that binding only in views loaded by the configured host. In a standalone QML app, omit `tones` or supply your own color map. An empty map restores the defaults. `base` and `deep` tint the body, `glow` and `reflection` color the inner light, `rim` lights the edge and `flash` colors the pointer highlight. You can still set an individual color directly on a panel. The bridge adds no dependency to the QML components.

**Existing Qt theme.** When an app already has a theme object, subscribe on that object once. [Files](../components/files/folio.patch) uses this path. The first callback can run synchronously. The watcher stops when its owner is destroyed. A malformed update leaves the last valid colors alone. A missing palette after publication delivers an empty map. Set the app's local defaults before subscribing so it also works without a runtime directory.

```cpp
// In a QObject-derived host that exposes setGlassTones(QVariantMap).
watchGlassPalette(*this, [this](const QVariantMap &tones) {
    setGlassTones(tones);
});
```

**Web host.** In a trusted app that embeds a local web view, have the host read the same JSON and pass only its seven validated `#RRGGBB` colors to a page callback. Call it after the page loads and after each palette update. Pass `null` if the palette disappears. Keep filesystem access in the host and expose the callback only to your own app content.

```js
function applyDesktopPalette(colors) {
  const root = document.documentElement
  if (colors) {
    FiblyGlass.setPalette(root, colors)
    return
  }
  for (const key of ["base", "deep", "rim", "glow", "flash", "accent", "reflection"]) {
    root.style.removeProperty("--fg-color-" + key)
  }
}
```

For an ordinary website, use the bundled tokens or sample artwork the page already displays. These seven colors describe the wallpaper. Choose density, blur and contrast for the actual backdrop of each window.

## Material recipe

### Color and contrast

Lavender Afterglow is the fallback. Use `#191822` under controls, `#120f19` in deep shadows, `#f8f8fb` for text and `#cbb6fa` for the primary action. Use `#191329` lettering on a filled accent. Keep danger, warning, success and information colors stable. Include a word or a symbol with each status.

| Color roles | Use | What may vary |
| --- | --- | --- |
| `base`, `deep`, `surface`, `raised` | Outer tint, depth, quiet content and raised controls | The sampler changes base and deep. Use the two static roles for predictable opaque fallback layers |
| `text`, `muted`, `onAccent` | Primary text, descriptions, foreground of a filled action | Check contrast again when the active palette or backdrop changes |
| `accent`, `selected`, `focus` | Current action, selection and keyboard focus | Let the accent follow the image. Keep a shape or outline so those states remain distinct when their colors are close |
| `glow`, `rim`, `reflection`, `flash`, `ice` | Material light and edge highlights | Use these in small amounts on the paint layer. Reserve saturated light for the edge and active detail |
| `success`, `warning`, `danger`, `info` | Meaningful status | Keep the meaning stable across wallpapers. Pair the status with a label, shape or icon |

The desktop samples a 156 × 104 frame in OKLab. A broad hue vote sets the body. A separate chroma-weighted vote selects a vivid highlight. A small red object in a largely blue landscape can light the focus line without turning the panel red. Reduce out-of-gamut chroma at fixed lightness and hue. With gray art, keep a faint cool tint. The web sampler uses the same two votes with one whole-image brightness flag. It is an approximation of the position-sensitive desktop sampler.

| Surface | Starting alpha | Treatment |
| --- | ---: | --- |
| Desktop bar | .61 | Add up to .06 using the local 90th percentile of lightness |
| Desktop launcher | .57 | Raise to .688 for detailed results, with .07 extra at the bottom |
| Popup / alert | .58 / .61 | Layer over the optical backing |
| Tooltip / desktop authorization panel | .76 / .84 | These panels can cover arbitrary application content |
| Nested text field | .23 | The panel already supplies the backing |
| Standalone wallpaper lens | Adaptive | Sample the raw image once. Use .23 extra ink on verified tinted art or .66 for a raw-image fallback |
| Portable panel | .72 | Raise to .88 against bright art or 1 for a solid mode |

Use one tint per surface. Overlaying an .80 field on a .76 veil leaves just 4.8% of the original image. Check that the field shows the local hue and luminance change as well as a legible prompt. The [material recipe](MATERIAL.md#optical-anatomy) explains when to replace the backing with a sampled lens.

These are starting values. Measure the rendered text against the composited background. Aim for at least 4.5 to 1 for body text and 3 to 1 for large text and meaningful graphics. Increase density before changing text hue. Try local bright patches as well as white, black and fine stripes. A valid pair of token colors alone cannot guarantee contrast over an arbitrary photograph.

Move a pure white window under the bar while the wallpaper stays dark. The wallpaper sample will miss this change. The desktop keeps a minimum density of .61 and adds `clamp((p90 − .39) × .125, 0, .06)` per capsule. If an app cannot predict the backdrop, start with the bright preset or use solid mode. Check the thinnest clock digits and muted labels over the actual window.

Set workspace number opacity to 1 for the active or hovered workspace, .965 for an occupied one and .89 for an empty one. Underline the active number with a 12 × 2 px accent, 4 px from the lower edge. Open the [white backdrop test](../library/tests/white.html) to compare these states over four densities.

### Edges and refraction

Draw the face and both edges from the same rounded contour. Inset its bounding box by `d` on all sides and use `max(0, radius − d)` for the corresponding inner curve. Clamp the radius to half the shorter side. Continuous nested contours prevent diagonal joins at the corners.

* On a capsule, use a 1.1 px outer reflection. The softer band ends 2.75 px inside the edge. Let the top left and bottom right catch most of the light.
* The desktop launcher has a 1.35 px pearl edge. The first inner band ends at 3.25 px. A much dimmer one ends at 6 px. Keep the clear center available for type.
* For hover, constrain the bright spot to the upper edge. The desktop launcher starts near 16% of the width. Track horizontally over 125 ms. Fade light in over 165 ms and out over 330 ms.
* The Omarchy acrylic profile uses size 6, two passes, brightness .88, contrast 1.02, noise .0015, vibrancy .32, refraction 20, bulb 14, clarity .09 and aberration .06. The client popup alpha threshold of .60 excludes translucent menu shadows. Use these settings only in the matching compositor.
* For an image-backed control, use [GlassLens or FiblyLens](MATERIAL.md). Both read the same shader calculation. The optical content belongs behind the control. Test the solid and missing-image paths as well as the refracted one.
* For an ordinary panel on the web, approximate that treatment with 22 px backdrop blur, 132% saturation, 88% brightness and 102% contrast. Keep descendants sharp. Avoid applying blur to overlapping ancestors. In GTK or another client without reliable backdrop capture, use an opaque tinted body and a fine inset edge.

### Geometry and type

| Element | Logical measurements |
| --- | --- |
| Bar | 32 px capsule, 10 px side gutters, 10 px visible gap to the panel below |
| Popup | 16 px corner, 18 px inner padding on the 366 px resource panel, 380 px power panel, 394 px calendar |
| Layout drawer | 410 px wide, 16 px padding, 36 px rows, 14 px child indentation, 44 px restore rows |
| Menus | 36 px context rows, 50 px main menu rows or 46 px on short displays, 44 px minimum for touch controls |
| Launcher | Maximum 648 px, 30 px radius, 76 px search band, five 62 px app icons at full width |
| Below 490 px | 23 px radius, 15 px gutter, 63 px search band |
| UI glyphs | 24-unit grid, roughly 2-unit strokes, rounded caps and joins, 16 px display size |
| Meter | 6 px high, 8 px under the label, tabular figures aligned at the end |

Use Adwaita Sans or a system sans. A practical scale is 12 px captions, 13 px controls, 14 px body, 15 px results, 18 px titles and 22 px launcher input. The desktop uses 19 px for resource and battery headings and 20 px for a month name. Reserve the boldest weight for a decision or the next line to scan. The portable kit uses 400, 500 and 600. Let language and display settings increase the line box.

Keep primary rows and their corresponding headers on the same grid. Reserve shortcut and arrow slots before hover. Center a symbol by its visible ink. Use an outlined status symbol for availability and a distinct active mark.

On narrow surfaces, hide optional descriptions before moving the label or truncating a value. Keep actions accessible through a menu. Reflow the list into one scrollable region with a reachable close action. Mirror placement and directional chevrons for right-to-left reading.

Keep workspaces at the screen midpoint until an expanding group needs the space. Shift them just enough to leave a 6 px gap between capsules. If opening either the controls or the tray would close that gap, give the groups one shared surface with 4 px between them. Scale the contents together only if they still overflow. Measure both expanded widths before hover so the trigger stays under the pointer. Use the actual widget widths, since adding an item or changing the font can change which layout fits.

In a layout editor, indent grouped children by one step. Keep the grip, label, destination and move buttons in stable columns. Separate the insertion line and drag label by at least 6 px. If the drag label would cover the destination, leave the source highlighted and show just the line. Preserve the group hierarchy when switching to the restore drawer.

### States and motion

| State | Fill / edge alpha | Other cue |
| --- | --- | --- |
| Rest | .055 / .21 | Stable silhouette |
| Hover | .115 / .34 | Small light increase |
| Keyboard focus | .13 / .71 | Visible 2 px outline with separation |
| Selected | .16 / .49 | Leading mark or check |
| Pressed | .22 | Brief scale to .97 |
| Disabled | .55 overall | Native disabled behavior and an explanation where useful |

Use the state values as starting points for quiet desktop controls. Portable controls adapt to the toolkit. A focused web control has a light 2 px outline separated by a dark 3 px backing. On a wallpaper lens this backing appears only with keyboard focus. Qt fields keep the caret and error outline visible together. A focused invalid or high-contrast Qt field adds a short inner mark. The selected marker uses dark ink on a primary fill and mirrors to the leading edge. A solid primary action keeps dark lettering. A checked switch changes thumb position. A temporary alert traces its lifetime clockwise from the upper-left tangent and pauses on hover. When motion is reduced, keep expiration behavior and show a static edge.

Entry starts at .97 scale and settles in 156 ms using `cubic-bezier(.18,.8,.26,1)`. Exit takes 96 ms using `cubic-bezier(.38,0,.68,.94)`. The launcher uses a smaller .988 scale change. Press and release take 58 and 92 ms. Use 245 ms for repeated meter changes. Reverse from the current value on interruption. Keep focus and reading position stable when a panel changes height.

The bar has its own timings. Allow 142 ms to open a panel, 122 ms to close it, 200 ms for content resizing and 220 ms to switch between panels. Reserve the space covering both the starting and final rectangles while resizing. Clip the contents inside the visible surface, keep both lower corners intact and limit input to the visible controls.

Reserve the longer 785 ms reveal for a committed wallpaper change. Keep the old image visible until the new one is decoded. Reveal the new image in one continuous sweep beneath the stationary bar. In reduced motion, swap images directly, stop any pointer tracking and cancel active transitions. A switch must still show its checked position.

### Large windows and wallpaper text

Use the [Files window](../components/files/FilesWindow.qml) as a reference for a workspace with dense content. It uses Folio's theme object and the local `liquid` import assembled by [the Files builder](../scripts/folio.py). Let the compositor draw one outer edge. Give the toolbar, sidebar and panes a continuous ink surface. In the reference, body opacity starts at 82% and increases to 88% at the bottom. An image preview starts at 91%. Use a solid body when blur is unavailable. These values apply to the material alone. Keep type, icons and images at full strength.

For [rows and tiles](../components/files/FilesHighlight.qml), ease the pointer highlight only. Move keyboard focus and drag feedback immediately so a recycled delegate cannot leave a selection behind. Reserve a second signal, such as a small side marker or a stronger outline, for selection. A [dialog](../components/files/FilesSheet.qml) covering text needs a denser face. Files uses 97.5% and one continuous rim. Dim every disabled region, including the sidebar and header. Leave an interactive sibling pane undimmed.

For [a clock over a photo](../components/plugins/fibly.lock/LockClock.qml), tint the wallpaper before blur. Preserve the silhouette of the image. Center tabular digits on their own axis and align the smaller day period to their baseline. Check both marker positions, a 24-hour time, a wide translated date and a white background. Place status text over the same controlled tint. Keep the clock passive so the native field owns focus.

Use the [worked responsive layout](PATTERNS.md#build-the-grid-from-the-content-edges) to check the content edges and focus clearance. Follow the [focus and dismissal patterns](PATTERNS.md#plan-the-interaction-before-the-animation) and [guidance for labels and feedback](PATTERNS.md#write-labels-and-feedback). See the [component reference](COMPONENTS.md) for state combinations and cleanup.

## Production checks

1. At 320, 390, 768 and 1440 logical pixels, inspect the first and last rows. Repeat with larger fonts, long strings and right-to-left content. Check at 1×, fractional scale and 2×. There should be no clipped focus rings, duplicate dividers or horizontal scrolling.
2. Compare each corner over flat black and pale artwork. Inspect the inner edge for diagonal seams. Switch the wallpaper during a hover. Confirm the face stays quiet behind small text.
3. Use Tab, Shift+Tab, Space, Enter and Escape. Verify the action with a screen reader, including its checked or disabled state. Provide a keyboard alternative to dragging.
4. Test solid mode, increased contrast, forced colors, reduced motion and a renderer without blur. Numeric values and selection must remain visible. Hide unavailable live readings with a named state.
5. Open, reverse and dismiss rapidly. Check the final frame for a lingering backdrop or stale input mask. Run on battery power and confirm idle surfaces stop sampling and repainting.
6. In an editor, remove a child, restore it, move its parent and reopen the layout. Verify order, focus and undo. A restored group should retain its members and their settings.
7. At 640 and 800 logical pixels, expand the controls and the tray in turn. Confirm that the trigger stays put, the workspace numbers remain readable and adjacent controls have distinct hit targets. Repeat with a longer clock format.

### Rebuild and test

Edit `library/tokens.json` and [the reference sources](../library/reference/). From the repository root run the applicable checks.

```sh
python3 library/build.py
python3 library/build.py --check
node library/tests/web.test.js
qmllint -i library/qml/qmldir library/qml/*.qml library/examples/*.qml library/tests/*.qml
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software qml6 library/tests/Smoke.qml
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software qmltestrunner -input library/tests/tst_Focus.qml
python3 library/tests/native.py
python3 library/tests/browser.py
python3 library/tests/browser.py --webgl
python3 tests/lens.py
```

The builder requires only Python 3's standard library. It writes `web/tokens.css`, `web/lens.js` and `qml/Tokens.qml` beneath `library`, plus the single-file reference. The script inserts the shared Qt fragment calculation into the browser renderer and checks the [optical dimensions](MATERIAL.md#maintaining-the-renderers) against the public tokens. Run `python3 scripts/shaders.py` when changing a shader and follow the [rebuild instructions](VALIDATION.md#automated-checks). The Node tests cover palette guards, two-color selection, brightness, fallback contrast, reduced motion and countdown behavior. The QML smoke test checks component creation and state changes. The Qt Test suite exercises keyboard navigation in a short window. Tool names vary across Qt distributions. Use your Qt 6 installation's `qml` executable if it does not install `qml6`.

The native check follows both included wallpapers through the desktop sampler, the Qt color reader and a running panel. See [validation](VALIDATION.md#automated-checks) for build dependencies.

The browser check opens the timer and single-file reference in a temporary headless Chromium profile. The default exercises the CSS fallback. The `--webgl` pass checks pixels and the transparent corners of the lens. It checks interactions, overflow and page errors at 320, 390, 768 and 1440 px. Pass the path to a local Chromium executable as the first argument if the script cannot find one. It downloads no browser or dependencies.

The reference includes original Fibly vector artwork and procedural wallpapers. It runs without an account, server, font download or remote asset. Its activity readings are samples. See the [MIT license](../LICENSE) when reusing the library.
