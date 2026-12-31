# Layout and interaction patterns

Use this guide to lay out an app with the [Fibly Liquid Glass kit](../library/). The [style guide](STYLE.md) covers setup, material, palette and motion. The dimensions below use logical pixels at the default text size. **Kit defaults** come from [tokens.json](../library/tokens.json) and the controls. **Recipes** describe choices for the host app.

## Decide what the user should see first

Open the [interactive reference](../examples/index.html) and choose workspace **2** for Resources. Read the panel without looking at the meters. The heading identifies the view, the right column reports usage and the smaller text explains each number. Choose **Refresh sample**. The changing values should end on the same vertical line.

| Task | Give priority to | Keep secondary | When space runs out |
| --- | --- | --- | --- |
| Find an app | Query and first match | Shortcut, category | Drop the category, then elide the label and expose its full name |
| Check a resource | Name and live value | Capacity, trend | Shorten the detail first. Keep the value and unit together |
| Change a setting | Label and current state | Explanation | Wrap the explanation below the label. Keep the switch reachable |
| Confirm a change | A specific verb and its object | Context and cancel action | Wrap the question, then stack actions in reading order |

Give each group one visual priority. Emphasize a reading with weight or a decision with one filled action. An immediate toggle needs no confirmation button. Use a new surface when the task changes, such as opening a blocking dialog. Separate related settings with space or one inset divider.

## Build the grid from the content edges

### Recipe · A responsive settings panel

Open [Components in the interactive reference](../examples/index.html#components) and expand **Inspect panel spacing**. Adjust **Available width** with the arrow keys. Thin outer lines mark the available width. Dashed lines mark the content edges. The hatched band is the gap between actions. Switch on **Mirror layout** and watch the switch and buttons exchange sides. **Apply** and **Reset** affect only this sample.

![Live spacing view showing a 358 pixel panel inside a 390 pixel viewport](images/spacing.webp)

Start with the 366 px resource panel (`size.resourcePanel`). Leave at least 16 px on each side of the viewport (`space.lg`) and inset the content by 18 px (`space.panel`). The two example actions share the remaining space after a 12 px gap (`space.md`). Measure from the **face** of the panel. Exclude shadows, reflections and focus outlines from the width calculation.

| Available width | Panel | Content | Action widths in whole pixels |
| ---: | ---: | ---: | ---: |
| 320 | 288 | 252 | 120 + 120 |
| 390 | 358 | 322 | 155 + 155 |
| 391 | 359 | 323 | 155 + 156 |
| 398 and wider | 366 | 330 | 159 + 159 |

The inspector reports CSS layout pixels before screen rounding. At 391 px it reports two 155.5 px columns. A toolkit using whole logical pixels needs the 155 and 156 px pair above. The slider stops at the largest whole number of pixels that fits, up to 440 px. With 272.8 px available, the last step is 272 px. The preview stays centered and restores your chosen width when space returns.

At full size the content runs from **18 to 348 px** in panel coordinates. Align the heading, meter tracks, field boxes and action group to these two edges. Leave 16 px between groups, 12 px between related controls and 8 px between a field and its helper text. Count each gap once. Clear default heading and paragraph margins when a parent owns the spacing.

**Web.** Put a `section` with `class="fg-glass fg-panel settings"` in a full-width container. The kit's `.fg-panel` already provides the 18 px inset. Wrap two `.fg-button` elements in a `div` with `class="actions"`. Add these rules after [glass.css](../library/web/glass.css).

```css
.settings {
  inline-size: min(var(--fg-size-resource-panel),
                   calc(100% - 2 * var(--fg-space-lg)));
  margin-inline: auto;
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  gap: var(--fg-space-lg);
}
.settings .actions {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--fg-space-md);
}
.settings .actions.stacked { grid-template-columns: minmax(0, 1fr); }
```

**Qt Quick.** Import the [QML directory](../library/qml/) as `FG`. Place this layout inside a host with a known width. The panel exposes `inset` for its content to apply. Add each group as a child of `body`.

```qml
FG.GlassPanel {
    id: card
    anchors.horizontalCenter: parent.horizontalCenter
    width: Math.max(0, Math.min(FG.Tokens.sizeResourcePanel,
                               parent.width - 2 * FG.Tokens.spaceLg))
    height: body.implicitHeight + 2 * inset
    Column {
        id: body
        x: card.inset
        y: card.inset
        width: Math.max(0, card.width - 2 * card.inset)
        spacing: FG.Tokens.spaceLg
        FG.GlassMeter {
            width: body.width
            label: qsTr("Storage")
            value: 0.72
        }
    }
}
```

For a pair of actions, add a `Row` with `width: body.width` and `spacing: FG.Tokens.spaceMd`. Assign the first button half the remaining width rounded down and give the second the remainder. Rounding both independently can leave a gap or push the last edge out by one pixel.

**When to stack.** Measure the longer translated action with its font, padding and border. If twice that width plus the gap exceeds the content width, stack both actions at full width. Use the web `stacked` class above or a Qt layout that switches to one column. Recheck after a language or text-size change. On a short display, let the content scroll and reveal the focused control with space for its outline. See [FocusView.qml](../library/examples/FocusView.qml) for a working scroll calculation.

### Align rows, values and symbols

| Element | Kit geometry in px | Alignment check |
| --- | --- | --- |
| Field | Minimum height 36, text inset 12, radius 12 | Align the external label with the field box. Align placeholder, entered text and caret inside it |
| Action | Minimum height 36, side padding 16, radius 13 | Keep the label centered when pressed or busy. Give all actions in a row the same height |
| Switch | Track 40 × 22, thumb 16, label gap 10 | Align the track to the trailing edge. Center it against the label line |
| Meter | Track height 6, caption gap 8 | Align the label, detail and value by baseline. Place the track directly below both columns |

**Field inset.** The web field's 1 px border and 11 px padding put its text 12 px from the box edge. The Qt field draws its border inside the background and applies 12 px padding directly. Match the text positions when comparing screenshots.

**Row inset.** In a web navigation list, `.fg-row` has a 1 px border, 12 px inline padding and a 12 px gap. With a 16 px icon and an 18 px panel inset, the first label starts **59 px** from the leading edge (18 + 1 + 12 + 16 + 12). Give iconless siblings the same empty slot. Align column headings with the labels and section titles with the row boxes. Reserve the same trailing slot in each row for a check or submenu arrow, including while idle.

Draw UI glyphs on the 24-unit grid (`size.iconGrid`). Inspect visible ink at 16 px (`size.icon`) next to the actual type. A chevron's bounding box can look centered while its tip looks displaced. Adjust the drawing inside the slot. Keep the slot and hit area fixed.

## Choose type for the reading task

Use Adwaita Sans with a suitable system fallback for labels and filenames. Reserve Adwaita Mono for literal commands, code or editable paths where character positions matter.

| Role | Suggested tokens | Inspect with real content |
| --- | --- | --- |
| Panel heading | `type.panelTitle` 19, `weight.strong` 600 | A long translated title beside a status label |
| Search result | `type.result` 15, `weight.medium` 500 | A two-line name and a trailing shortcut |
| Label or value | `type.body` 14, 400 for labels and 600 for emphasis | Mixed scripts, accents, descenders and a three-digit percentage |
| Action or detail | `type.control` 13 or `type.caption` 12 | A disabled action, unit, date or validation hint |

Let the font determine the line box. Align adjacent text by baseline and center a single line vertically inside its control. If the chosen font lacks a script or tabular figures, check the actual fallback at the largest supported scale. For changing digits use `font-variant-numeric: tabular-nums` on the web or `font.features: ({ "tnum": 1 })` in Qt. Reserve space for the widest formatted value, including its unit. A transition from 9% to 100% should leave the neighboring label still.

In right-to-left layouts mirror the leading and trailing columns, navigation arrows and switch direction. Preserve the internal order of a filename, shortcut or time with bidirectional text isolation where needed. Format the date and time in the user's locale. Keep a day period on its customary side.

## Make simultaneous states legible

| Situation | What stays visible | Implementation check |
| --- | --- | --- |
| Current item receives keyboard focus | Current marker and a separate focus outline | Use `aria-current="page"` on the current page link. Keep the current item stable while focus moves |
| Toggle is pressed | Checked state and immediate press feedback | Use a labeled checkbox with `role="switch"` or `FG.GlassSwitch.checked`. The thumb must still move in reduced motion |
| Field is invalid and focused | Typed value, error cue and corrective text | Pair `aria-invalid` with `aria-describedby`, or `FG.GlassField.invalid` with `Accessible.description`. Show the message under the field |
| Action is pending | Action identity and progress | Prevent a second submission. Keep the same footprint and announce the outcome |
| Reading is unavailable | Label and an explicit unavailable state | `FG.GlassMeter` displays an em dash for a negative or non-finite value. Preserve a real zero. A web progress bar with no value means work is in progress |
| Results are empty | Query and the way back | Distinguish no matches, an empty folder and a failed request. Offer a relevant next step |

Reserve space for focus before clipping a scrolling view. Web buttons and fields use a 2 px outline with a 3 px offset. Qt buttons and switch tracks extend their focus treatment 4 px. Leave at least 8 px of visible clearance at the viewport edge in this recipe. The web kit raises common controls to a 44 px minimum height for a coarse pointer. Set `touch: true` on the corresponding Qt buttons, switches and fields. Check the clickable label and the gaps between neighboring targets.

## Plan the interaction before the animation

Use this table as a contract for the host app. The kit supplies paint, control states and a notification timer. The host owns the screen hierarchy, navigation, focus return and data.

| Surface | Opening and first focus | Escape, dismissal and return |
| --- | --- | --- |
| Search | Focus the query. Keep the current value selected only when replacing it is the expected action. Announce how many results are available after input settles | Let an active input method finish first. Next clear the filter, then close and restore the invoking context |
| Anchored menu | Anchor the first row near its trigger. Set the trigger's expanded state. Move focus to the current item or first enabled action | Escape closes one level and returns focus to that level's trigger. Close other branches before opening a sibling. Preserve the trigger when clicking it a second time |
| Modal decision | Use the host's modal primitive. Label it with the heading, describe the consequence and keep focus inside it. Begin on the safe action for an irreversible operation | Cancel leaves data intact. Restore focus to the invoker or the next row if the original disappeared. Keep a failed submission open with the user's input |
| Side panel | Retain the list context and scroll position. A nonmodal panel can share focus with the list. Give a keyboard path back to the list | Close only the most recent overlay. Keep the active list item in view when the content width changes |
| Confirmation | Announce a completed change once without taking focus. A persistent error belongs beside the action that can resolve it | Let users dismiss a temporary message. Pause its timer while focused or hovered. Keep essential actions available elsewhere |

**Position a popup.** Measure the usable screen after excluding bars and reserved space. Try the preferred side, flip if the opposite side fits better, then constrain the body to a scrollable height. Leave room for its edge, shadow and focused last row. Keep the title and close action reachable. Test all four corners and the seam between monitors at different scales.

**Handle interruptions.** Separate the requested open state from whether the surface is still drawn. On close, move focus and stop accepting input. Keep the visual layers together until the last frame. On a rapid reopen, cancel the pending removal and continue from the current opacity and size. In reduced motion, commit the final geometry immediately. Inspect a recording frame by frame for an empty rim, detached highlight or stale clickable region.

**Give every action an input path.** Use native buttons for commands, links for destinations and a named switch for an immediate binary setting. In a menu, arrow keys move among enabled rows and Enter activates the current one. In forms, keep predictable Tab order. Offer move up, move down and destination controls alongside a drag handle. Expose the same operation on a touch screen without hover or a secondary click.

## Write labels and feedback

Use sentence case and the language of the task. Keep a switch label stable when it changes state. For a menu item that opens a required follow-up choice, use an ellipsis when the host convention calls for it. Use a short label with a clear object when two similar actions share a surface. Give an icon-only action the same accessible name as its text equivalent. Keep tooltips supplementary.

| Case | Example | Layout and behavior |
| --- | --- | --- |
| Empty state | “No widgets in the drawer” | Preserve the add control. Explain where removed widgets will appear |
| No search matches | “No results for ‘screen’” | Keep the query and offer **Clear search**. Escape and isolate interpolated text as plain text |
| Invalid input | “Enter a duration from 1 to 180 minutes.” | Leave the value editable. Reserve a line for the hint when validation is frequent |
| Unavailable data | “Battery information unavailable” | Keep the row position. An unavailable value must never look like an empty battery |
| Recoverable failure | “Couldn't load this folder. Check the connection and try again.” | Keep the path visible and offer **Try again**. Name a cause only when it is known |
| Destructive change | “Delete 3 files?” | Identify the scope and whether recovery is possible. Use **Delete files** and **Cancel** with a predictable safe default |

Use locale-aware number, unit, date and plural formatting. Keep sentences translatable as complete messages. Test at twice the default text size. Allow a second line or stack related controls before reducing the size of essential text. At the smallest width, keep the destructive action's complete label visible.

## Use icons and live readings

**App icons.** Center each [regular app icon](STYLE.md#use-regular-app-icons) in a fixed slot. Fit the whole image with CSS `object-fit: contain` or Qt Quick `Image.PreserveAspectFit`. Keep the same slot for the stock fallback. Test a wide icon and a missing icon. On hover, the label should stay aligned and the artwork should remain free of glass effects.

**UI glyphs.** Related symbols should share a baseline, stroke and optical weight. At 24 units, begin with 2-unit rounded strokes and a 2-unit inset. Test the actual 16 px raster beside text and at fractional scale. Center circles by their diameter, check asymmetrical shapes by visible area, and keep the outer button stable if an icon changes. Mirror a navigation chevron. Preserve artwork whose direction conveys a real property, such as a chart axis or an application logo. Hide decorative symbols from assistive technology when adjacent text already supplies the name.

For a resource list, keep label and value on one baseline, reserve the same width for the value column and respect the measurement's actual range. Use a number and a unit next to the meter. Avoid using a red or green fill as the sole threshold indicator. For multiple series add direct labels, line patterns or different point shapes, and supply a table or text summary. Update the reading when data arrives. If it stops arriving, mark a stale value and expose the last update time. Never announce every intermediate frame of a meter animation.

## Hand off and verify

Give the implementer a compact and a wide example with the content edges marked, the longest real strings, the order in which details disappear and the expected focus destination after each action. Record which layer owns the background, which layer owns input and which fallback appears while the image loads. Link token names and the component source so a later palette change preserves the layout.

| Review | Exercise | Pass condition |
| --- | --- | --- |
| Geometry | Compare widths of 320, 390, 391 and 398 px at 1×, 1.25× and 2× | The outer edges agree, fractional rounding stays inside the group and no divider doubles |
| Input | Tab forward and back, activate, cancel, reopen and repeat with a pointer | No invisible focus stops. Closing an overlay returns focus to its trigger or the next valid item |
| Content | Try enlarged type, a long translation, a right-to-left locale and an input method with composition | Text remains readable. Composition survives navigation keys. Every action is reachable |
| Contrast | Try black, white, a bright edge and fine stripes. Repeat for hover, focus, selection and error | Body text reaches 4.5:1 and essential graphics reach 3:1 against their local composited background |
| Preferences | Try solid surfaces, reduced motion and high contrast. Inspect with an accessibility tool | Names, roles, values and checked states agree with the visible controls. A color or animation is never the only cue |

For a contrast check, render the same frame with only the foreground hidden. Sample the background under the glyphs at multiple points and report the weakest ratio. Use the intended ink color at its actual opacity. A sample from the panel center can miss a reflection crossing the first line.

Run the [kit checks](STYLE.md#rebuild-and-test) and review the [desktop validation notes](VALIDATION.md). Include the failed state, viewport, scale, locale, renderer and backdrop in any visual issue. Reproduce private content with neutral sample data before sharing captures.
