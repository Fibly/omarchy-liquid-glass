# Fibly Liquid Glass

Use the two stylesheets in order. The optional `glass.js` script adds pointer lighting, palette sampling and timed notifications. All files work locally and have no runtime dependencies. The example assumes this directory is served as `web`.

```html
<link rel="stylesheet" href="web/tokens.css">
<link rel="stylesheet" href="web/glass.css">
<section class="fg-glass fg-panel fg-stack" aria-label="Display">
  <label class="fg-switch">
    Solid panel
    <input id="solid" type="checkbox" role="switch">
  </label>
</section>
<script src="web/glass.js"></script>
<script>
  const root = document.querySelector(".fg-panel")
  const dispose = FiblyGlass.bind(root)
  document.getElementById("solid").onchange = event => {
    root.toggleAttribute("data-fg-solid", event.target.checked)
  }
</script>
```

Call `dispose()` when removing the panel. Put `data-fg-still` or `data-fg-bright` on the containing element to stop motion or darken the surface over bright art. Keep the text and controls inside the panel. Use native buttons, fields and labels with the kit's classes.

| Role | Class |
| --- | --- |
| Glass | `fg-glass` with `fg-panel`, `fg-bar`, `fg-toast` or `fg-launcher` |
| Action | `fg-button` with optional `fg-primary` |
| Row | `fg-row` on a button or link |
| Input | `fg-field` |
| Switch | `fg-switch` on the checkbox label |
| Meter | `fg-meter` on a label containing label and value spans, then a progress element |
| Stack | `fg-stack` for a single column of related content |
| Wallpaper lens | `fg-lens` around a decorative canvas and its foreground |

The script also works through CommonJS. Pass a decoded image or canvas to `FiblyGlass.sample`, then pass its output to `FiblyGlass.setPalette(root, palette)`. Use `FiblyGlass.showToast(element, 5000)` on a hidden toast with `role="status"`. It returns a dismissal function. Hover and focus pause the timeout.

## Layout

Use `fg-glass fg-panel fg-stack` on one element for a pane with 18 px of padding and a column of controls 16 px apart. Nested `fg-stack` groups add spacing without additional paint. Set the width on the outer panel. The switch, field and meter stretch to the same content edges. Use `gap: var(--fg-space-sm)` on a nested stack to keep a hint 8 px from its field.

## Optional wallpaper lens

Add `lens.js` for a standalone control on your own image. The script exports `FiblyLens` in a browser and supports CommonJS. It is independent of `glass.js`. Both scripts include TypeScript declarations.

```html
<button class="fg-lens" type="button">
  <canvas aria-hidden="true"></canvas>
  <span>Next scene</span>
</button>
```

Position the button over an existing, readable image or decorative canvas. The source must use centered `object-fit: cover` or `fill`. Call `const lens = FiblyLens.bind(button.querySelector("canvas"), image)` after mounting. Call `lens.refresh()` when repainting the source or changing position, then `lens.destroy()` when removing the control. The renderer samples only the image. `lens.refresh()` returns `true` when the renderer paints the lens. A missing image or unavailable WebGL 2 leaves a tinted face.

Use `data-fg-tinted` only on a lens over a verified darkened backdrop. The additional ink drops to .23. Use `data-fg-solid` for reduced transparency. Pair `data-fg-alert` with a visible explanation. Keep text and input outside the decorative canvas.

MIT © 2026 Fibly. See [LICENSE](LICENSE).
