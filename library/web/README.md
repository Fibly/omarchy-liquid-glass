# Fibly Liquid Glass

Use the two stylesheets in order. The optional script adds pointer lighting, palette sampling and timed notifications. All files work locally and have no runtime dependencies. The example assumes this directory is served as `web`.

```html
<link rel="stylesheet" href="web/tokens.css">
<link rel="stylesheet" href="web/glass.css">
<section class="fg-glass fg-panel" aria-label="Display">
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
| Meter | `fg-meter` on a label containing a value span and progress element |

The script also works through CommonJS. Pass a decoded image or canvas to `FiblyGlass.sample`, then pass its output to `FiblyGlass.setPalette(root, palette)`. Use `FiblyGlass.showToast(element, 5000)` on a hidden toast with `role="status"`. It returns a dismissal function. Hover and focus pause the timeout.

MIT © 2026 Fibly. See [LICENSE](LICENSE).
