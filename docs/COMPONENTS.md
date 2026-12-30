# Component reference

[Working examples](../examples/index.html#components) · [Design foundations](STYLE.md) · [Layouts and handoff](PATTERNS.md) · [Wallpaper lens](MATERIAL.md)

The 1.1 kit contains web components, six Qt Quick types and a shared token set. Copy the [web package](../library/web/) or the [QML module](../library/qml/) as a unit. The desktop modules have their own installation steps. A portable app can use the kit without running Omarchy.

## Decide what to use

| Need | Web | Qt Quick | Host responsibility |
| --- | --- | --- | --- |
| A group on a moving background | `fg-glass fg-panel` | `GlassPanel` | Supply the backdrop once and choose the appropriate density |
| A single control on a known photo | `fg-lens` + `FiblyLens` | `GlassLens` | Supply a decorative image, fallback, label and input behavior |
| A command | `button.fg-button` | `GlassButton` | Name the result and handle activation once |
| A setting that changes immediately | Labeled checkbox inside `fg-switch` | `GlassSwitch` | Store the value, reflect failures and explain restrictions |
| A short editable value | Labeled `input.fg-field` | `GlassField` | Supply label, constraint, validation and recovery |
| A proportion with a known total | `label.fg-meter` and `progress` | `GlassMeter` | Supply the value, total and an unavailable state |
| Navigation or an action list | `a.fg-row` or `button.fg-row` | Native list delegate in `GlassPanel` | Own navigation, focus order, shortcuts and selection |
| A transient update | `fg-glass fg-toast` with `showToast` | Host status region | Preserve important messages until acknowledged |

The toolkit intentionally keeps dialog ownership, data, routing, hardware access and authentication in the application. Match the host's established keyboard behavior. A painted layer cannot replace an interactive control.

## Web API

Load `tokens.css` first, then `glass.css`. The two scripts are independent. Classic script globals are `FiblyGlass` and `FiblyLens`. CommonJS consumers can require the package root and `omarchy-liquid-glass/lens.js`. Both have [TypeScript](../library/web/glass.d.ts) [declarations](../library/web/lens.d.ts).

### Classes and states

| Class | Structure and modifiers | Interaction and fallback |
| --- | --- | --- |
| `fg-glass` | A surface with one of `fg-panel`, `fg-launcher`, `fg-bar` or `fg-toast` | Body tint and directional lighting. Keep interactive descendants above the paint. Use `data-fg-solid` for an opaque face |
| `fg-stack` | Use on `fg-panel` or within it | A full-width grid column with a 16 px gap. Direct h2 and h3 headings use the 19 px title. Direct paragraphs use muted ink. Override `gap` for related items |
| `fg-button` | Native button. Add `fg-primary` for the principal action | Use `type="button"` outside submit actions. Use `disabled` for real disabled buttons and `aria-pressed` for toggles. A selected primary action uses dark ink for the leading marker |
| `fg-row` | A link for navigation or button for an action. An optional trailing `small` or `kbd` describes it | `aria-current="page"` marks current navigation. Use `aria-selected` only in a widget that supports selection. A 3 px leading marker survives keyboard focus |
| `fg-field` | Label plus input, optional hint and error | Attach hint and error IDs using `aria-describedby`. An invalid border accompanies the message. The 11 px inline padding plus a 1 px edge aligns text at 12 px |
| `fg-switch` | A `label` containing text and a direct child checkbox with `role="switch"` | The entire label toggles. Keep the label stable between states. Use the native `checked` property |
| `fg-meter` | First span for the label with optional `small`, second span for the value, then native `progress` | The detail yields first. For missing data, put “Unavailable” in the value slot and omit progress. A reading of zero is valid |
| `fg-workspaces` | Native button group in an `fg-bar` | One `aria-pressed="true"` button, optional `data-fg-occupied` on others. Keep each digit visible |
| `fg-lens` | Host with a direct decorative canvas and a separate foreground | Pair with [the image renderer](MATERIAL.md#web). Solid mode suppresses image sampling. Use `data-fg-tinted` only on a verified darkened background |

### Functions

| Call | Result | Lifecycle and errors |
| --- | --- | --- |
| `FiblyGlass.colors({width, height, data})` | An sRGB palette, `stripLightness` and `bright` | Supply RGBA bytes. Invalid dimensions or length throw. Fully transparent samples have no palette |
| `FiblyGlass.sample(image)` | The same result from a center-cropped 156 × 104 sample | Use a decoded image or a readable canvas. Catch load and access errors and retain a known palette |
| `FiblyGlass.setPalette(element, colors)` | Updates the element's CSS variables and supplied brightness values | Omitted or rejected roles keep their old values. Use a new scope or explicitly restore the original declarations to reset an old theme |
| `FiblyGlass.bind(root)` | A disposer function | Bind once per root. The default is `document`. Call the disposer on unmount. Touch and reduced-motion input skip pointer lighting |
| `FiblyGlass.showToast(element, ms)` | An idempotent dismissal function | Defaults to 5000 ms. Use a finite positive value up to 2147483647. A new call replaces the old timer. Pointer hover and focus pause expiry |
| `FiblyLens.paint(canvas, image)` | Boolean indicating that a refracted frame was painted | Use for a one-shot update. An unavailable renderer or source leaves CSS fallback paint in place |
| `FiblyLens.bind(canvas, image)` | A handle with `refresh()` and `destroy()` | Refresh after moving the source or changing canvas pixels. Destroy on unmount. Binding again to the same canvas retires its previous observers |

Use `role="status"` for a passive confirmation. Arrange for an explicit exit on messages with actions. Pause expiry while a user is interacting. Keep a durable record of anything they must act on. Avoid updating a live region on every clock tick, pointer movement or sensor sample.

## Qt Quick API

Import the local module as `FG`. Instantiate the interactive types inside a layout with a known width. The panel itself is an item, so the host supplies its size. Bind preferences explicitly. Setting a parent panel's `reducedMotion` or `highContrast` does not configure child controls automatically.

| Type | Inputs | Outputs and behavior |
| --- | --- | --- |
| [GlassPanel](../library/qml/GlassPanel.qml) | `tones`, `base`, `deep`, `accent`, `glow`, `reflection`, `rim`, `flash`, `radius`, `inset`, `density`, `capsule`, `stripLightness`, `bright`, `opaque`, `highContrast`, `reducedMotion` | Child coordinates begin at the outer edge. Apply `inset` once. `curve` clamps to the available size. `strength` reaches 1 in opaque or high-contrast mode |
| [GlassButton](../library/qml/GlassButton.qml) | `text`, `primary`, `checkable`, `checked`, `enabled`, `accent`, `touch`, `highContrast`, `reducedMotion` | Connect `onClicked` for commands. The leading mark stays visible for primary and high-contrast toggles. Let the host supply a shortcut where appropriate |
| [GlassField](../library/qml/GlassField.qml) | `text`, `placeholderText`, `invalid`, `readOnly`, `accent`, `touch`, `highContrast`, `reducedMotion` | Set `Accessible.name`. Validate on `onEditingFinished` or `onAccepted` as appropriate. Keep the user's value on error. When an error or high contrast already occupies the outline, a short inner mark shows focus |
| [GlassSwitch](../library/qml/GlassSwitch.qml) | `text`, `checked`, `enabled`, `accent`, `touch`, `highContrast`, `reducedMotion` | Respond to `onToggled` for a user change. Keep the model binding authoritative. Mirroring reverses the thumb's travel |
| [GlassMeter](../library/qml/GlassMeter.qml) | Required `label` and `value`. Optional `detail`, `accent`, `highContrast`, `reducedMotion` | Supply a ratio. Values above 1 clamp to full. A negative or nonfinite value is unavailable. `amount`, `available` and `display` report the result |
| [GlassLens](../library/qml/GlassLens.qml) | `wallpaper` as a displayed Image, `sampleCenter`, `radius`, `accent`, `invalid`, `solid` | `available` tests the source and backend. Hide the alternate face only when `ready` is true. Keep focus and all input in a separate native control |

The [Qt palette bridge](../library/qt/glasspalette.h) is optional. Use `installGlassPalette(engine)` before QML loads or `watchGlassPalette(owner, callback)` for an existing native client. Give the watcher a stable lifetime. The initial palette can arrive synchronously. See [palette integration](STYLE.md#follow-the-desktop-palette) for how to handle defaults and recovery.

## Adapting a component

1. Identify the semantic role, the named action and the states that can coincide. Sketch the smallest width first. Reserve space for icons, values, focus marks and long translations.
2. Bind the shared roles from [tokens.json](../library/tokens.json). Use local scope for a product-specific accent. Keep the focus, warning and error roles independently recognizable.
3. Pick the surface using [the layer guide](MATERIAL.md#choose-the-layer-first). Draw the label at full opacity. Check a white patch under the label before tuning the highlight.
4. Provide the working control with one input owner. Keep platform navigation, accessibility names, keyboard operation and reduced-motion behavior intact.
5. Exercise [the handoff checklist](PATTERNS.md) and [release checks](VALIDATION.md). Record the tested size, scale, density, input methods, expected fallback and any host-specific exceptions.

## Change and release policy

- Additive component APIs and tokens belong in a minor version. A removed name, changed unit or incompatible behavior requires a migration note and a major version. Keep compatible visual corrections in patch releases.
- Edit source tokens and rebuild generated outputs together. Ship the CSS, QML singleton, declarations and examples from one revision. Read [the release history](../CHANGELOG.md) before mixing versions.
- For every new component, include a usage example, keyboard contract, accessibility name and role, empty or unavailable state where relevant, fallback, size limits and an automated check. Include a cleanup example for listeners, timers and graphics resources.
- Keep brand assets, application data, account-specific icons and private wallpaper out of reusable source packages. Credit the original work under [MIT](../LICENSE) and retain [upstream notices](../licenses/).
