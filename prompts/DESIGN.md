# Design with Fibly Liquid Glass

Use this prompt when building a screen or adapting an existing app. Include the [style guide](../docs/STYLE.md), [component reference](../docs/COMPONENTS.md), [layout rules](../docs/PATTERNS.md), [tokens](../library/tokens.json) and [interactive reference](../examples/index.html) with the task. For a complete implementation, consult the [browser](../library/examples/focus.html) or [Qt Quick](../library/examples/FocusView.qml) focus timer.

---

Apply the Fibly Liquid Glass design system to the requested interface. Preserve the app's actions, platform conventions, data and navigation. Identify the main task, the primary action and the information that must stay visible at the smallest supported size.

**Start with layout.** Establish one alignment grid for headings, icons, values and controls. Use 18 logical pixels of panel padding, 8–12 between related items and 16–24 between groups. Aim for 36 px desktop rows and 44 px touch targets. Reserve trailing action slots so hovering never shifts a shortcut. Give scrollable content a bounded viewport and a reachable exit.

**Choose a material for each surface.** Use a continuous rounded contour with a thin pearl rim and soft inner edge. Light the top left and bottom right. Leave the center quiet for text. Blur the background once. Use one panel for related rows and let gaps show through. Match the reference against flat black and a bright image. Check all four corners for diagonal joins.

**Match the backdrop.** Apply density once. For a regular field on an existing pane, use the nested field token. For a standalone control on a known image, follow the [wallpaper lens guide](../docs/MATERIAL.md). Sample only that image. Keep text, focus, caret and icons separate from the optics. Restore the backing on missing art or software rendering. Check that detail is visible through the center, a diagonal bends only near the rim and no duplicate border remains. Do not add the authorization panel's density to a darkened wallpaper.

**Adapt color with restraint.** Use the provided wallpaper palette when available. The dominant hue tints the body. A separate vivid accent marks the active item, focus and filled meters. Start with Lavender Afterglow for an unknown backdrop. Use a more opaque body on bright scenes and a solid fallback when blur is unavailable. Keep status meanings stable and pair color with an icon or label.

**Connect the desktop palette only when the host opts in.** Follow the [integration guide](../docs/STYLE.md#follow-the-desktop-palette). In Qt, call `installGlassPalette(engine)` before loading QML and bind the panel's `tones` to `desktopGlass.tones`. For a local web view, pass host-validated colors to `FiblyGlass.setPalette`. Keep file access in the host. Check the result with the palette present, changed and absent.

**Use [regular app icons](../docs/STYLE.md#use-regular-app-icons).** Preserve the app or system artwork in the launcher, app grid, dock, menus, tray, Files and notifications. Use a stock system icon if the app icon is missing. Never generate replacements, add glass plates or alter the artwork. Reserve the 24-unit grid and rounded strokes for UI glyphs such as search and back.

**Use the shared controls.** Prefer the packaged CSS or Qt Quick components. For another toolkit, map the source tokens to its native style API. Align numbers using tabular figures. Show unavailable readings explicitly and keep zero distinct.

**Make every state work.** Support pointer, keyboard and touch where applicable. Show focus, hover, press, selected, disabled, empty and error states. Use the app's existing shortcuts. Make drag operations possible with the keyboard. Keep focus and scroll position during reordering. Include recovery for removable items.

**Use motion for feedback.** Start with 156 ms entry, 96 ms exit and the library easing curves. Use the panel timings when a bar control opens a popup. Move a reflection along the edge without moving text. Reserve the larger bounds during a resize so the lower corners stay visible. Reverse animations from their current value. Stop decorative motion in reduced-motion mode. Keep pointer hit regions aligned throughout.

**Verify the result.** Render small and large views. Try light and dark images, long labels, increased text size, right-to-left text, keyboard-only operation, solid mode and rapid input. Measure actual content edges, center lines, glyph insets and baseline alignment at 1×, fractional and 2× scale. Verify the tightest font and locale without truncation. Measure contrast after composition, including a bright window over dark wallpaper. Include small details such as neighboring dates, menu arrows and drag handles. Check that every control does what its label says, including undo and dismissal. Fix visible issues and repeat the checks.

Deliver the finished interface with its reusable components. Summarize the specific choices, show what you tested and flag any unverified platform behavior or sample data. Keep application-specific overrides local to the app. If a shared token must change, regenerate the exports and verify the other examples.
