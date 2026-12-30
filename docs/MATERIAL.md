# A field that shows the wallpaper

[Interactive comparison](../examples/index.html#material) · [Qt example](../library/examples/Lens.qml) · [Controls](COMPONENTS.md) · [Layout](PATTERNS.md)

Use a wallpaper lens for a single control on an image you own or can display. The background supplies the light. The renderer bends its pixels around the inside edge. Text, status marks and hit areas remain in the original coordinate system. The [Omarchy lock extension](../components/plugins/fibly.lock/LockLens.qml) and the browser comparison share [one optical calculation](../library/qml/GlassLens.frag).

![The clock above a wallpaper lens with the native reader indicator](images/lock.webp)

## Choose the layer first

| What is behind the control | Use | Check |
| --- | --- | --- |
| A tinted settings pane or dialog | `fg-field` or `FG.GlassField` with the field tint of .23 | The parent supplies the blur. Preserve its detail and use a visible focus indicator |
| A readable photo or wallpaper | `fg-lens` with `FiblyLens`, or `FG.GlassLens` | Sample the original image in local coordinates. Keep labels outside the sampled layer |
| A known darkened image with no shader | A directional rim with .23 additional ink | Set `data-fg-tinted` only after checking the brightest part under the text |
| A raw image without a usable renderer | A dark backing starting at .66 or the solid preset | Check white, dark and high-frequency patches. Use solid when the result is uncertain |
| A surface with reduced transparency or high contrast enabled | The solid preset and a keyline | Keep the control operable, with clear focus, status and selected states |

**Assign density once.** Two dark overlays with alpha `a` and `b` transmit only `(1 − a) × (1 − b)` of the original scene. An .80 field over a .76 veil admits about 5% of the image. Subtle changes to the border cannot recover that lost detail. Reuse the existing backing for a nested field. For a lens, sample the original art and replace the fallback paint once a valid frame exists.

The `alpha.sensitive` value of .84 belongs to the desktop authorization panel over unknown application content. Keep it out of a wallpaper lens. A dense Files preview or a menu over paragraphs has different readability requirements from a single short label on a controlled image.

## Optical anatomy

All measurements are logical pixels. CSS pixels and Qt Quick coordinates already account for display scale. Only the drawing buffer uses physical pixels.

| Layer | Reference | Reason |
| --- | --- | --- |
| Image | An existing still image, or a still poster for a video | Avoid decoding a second full-screen image or sampling a window |
| Local crop | 40 px beyond each edge at 60% resolution | Give the rim room to reflect nearby shapes. A 381 × 67 field uses a 277 × 89 texture |
| Face | A monotonic brightness curve, nine diffuse samples and a quiet diagonal sheen | Retain local hue and broad changes in lightness without showing fine detail behind labels |
| Contour | Radius 25, clamped to half the shorter dimension | Use a single curve for coverage, light and refraction |
| Edge | A 1.24 px pearl line, strongest toward top left and bottom right | Let light taper along the sides. Avoid another border around the same edge |
| Bend | Up to 14 px in the outer 15 px, eased to zero at the inner boundary | A stripe should curve at its ends and stay legible in the middle |
| Dispersion | Red and blue sample offsets up to .78 px on either side, blended at .42 strength | Keep color separation below a pixel and off the foreground |
| Foreground | Full-opacity native text and icons | Never apply a blur, shader or group opacity to the input, caret, label or reader |

![The striped inspection scene shows the direction of the bend and the unfiltered button label](images/lens.webp)

The face uses a slight center magnification. An offset of the field center must change the sampled location, including during an error shake. Clip the rim to the same rounded distance field as the face. On plain black the bevel should still describe the perimeter. Plain white should retain contrast without turning the label gray.

## Web

Copy [the web kit](../library/web/). Use a real HTML control and an empty decorative canvas. This complete example assumes `web` and a readable `landscape.jpg` next to the page. The image and lens share a positioned parent. The surface itself stays clear of any other translucent panel.

```html
<link rel="stylesheet" href="web/tokens.css">
<link rel="stylesheet" href="web/glass.css">
<style>
  .landscape {
    position: relative;
    isolation: isolate;
    display: grid;
    place-items: center;
    min-height: 300px;
    background: #101321;
  }
  .landscape img {
    position: absolute;
    inset: 0;
    width: 100%;
    height: 100%;
    object-fit: cover;
    z-index: -1;
  }
  .landscape .fg-lens {
    width: min(381px, calc(100% - 32px));
    min-height: 67px;
  }
</style>
<div class="landscape">
  <img id="art" alt="" src="landscape.jpg">
  <button type="button" class="fg-lens" aria-pressed="false">
    <canvas aria-hidden="true"></canvas>
    <span>Solid surface</span>
  </button>
</div>
<script src="web/lens.js"></script>
<script>
  const button = document.querySelector(".landscape button")
  const lens = FiblyLens.bind(button.querySelector("canvas"), document.querySelector("#art"))
  button.addEventListener("click", () => {
    button.setAttribute("aria-pressed", String(button.toggleAttribute("data-fg-solid")))
  })
</script>
```

The CSS supplies the initial face. A successful frame replaces that backing. WebGL 2 must be available, and the browser must allow the source image to be read. Use a same-origin image, a correctly configured CORS image or a decorative canvas. The [single-file reference](../examples/index.html#material) uses local canvas artwork and works offline. Keep the source element untransformed and borderless. The renderer supports centered `object-fit: cover` and `fill`. Keep the field inside the image. A control wider than 1600 or taller than 600 CSS px falls back to the backing.

- `FiblyLens.bind(canvas, image)` paints once and watches size, image load, solid and alert attributes and display preferences. It returns `refresh()` and `destroy()`.
- Call `refresh()` after repainting a source canvas, changing the accent or moving the field independently of the image. It returns whether a frame was drawn. Use `destroy()` on unmount to disconnect observers and restore the backing.
- `FiblyLens.paint(canvas, image)` is the one-shot alternative. The canvas belongs directly inside the `fg-lens` host. Leave `data-fg-painted` to the renderer.
- For errors, pair `data-fg-alert` with a readable reason. On a form control set `aria-invalid` and connect the message with `aria-describedby`. The lens supplies appearance only.
- Respect the user's transparency preference. Apply `data-fg-solid` to the face or any ancestor. A solid mode takes priority over the lens. Reduced motion can retain this static effect.

## Qt Quick

Copy [the QML module](../library/qml/) with its `qmldir` and adjacent `GlassLens.frag.qsb`. The lens imports Qt Quick 6.11. Open `qml6 library/examples/Lens.qml` from the repository root. Space toggles the switch when it has focus. Escape closes the example.

1. Display a single `Image` with `Image.PreserveAspectCrop`. Pass the actual image item to `wallpaper`.
2. Place the fallback rectangle, the lens and the foreground in that order. Bind the rectangle's visibility to `!lens.ready`. Leave the lens visible so the graphics backend can prepare it.
3. Bind `solid` to the host's transparency or high-contrast preference. An unavailable image, missing shader or software renderer must leave a readable surface.
4. For an independently moving parent, bind `sampleCenter` to the field center in the image's local coordinates. Include translation while the field moves. Avoid continuous timers for stationary controls.
5. Place the actual control above the lens. Set a visible focus treatment and an accessible name in the host. The lens is disabled for input and has no interactive semantics.

## Native lock geometry

The normal field is 381 × 67 with a 25 px lens radius. On a narrow output, field width is limited to the available width minus 32 px. The native view reserves equal leading and trailing space even with a single fingerprint glyph. Its trailing slot follows layout direction. A locale-specific date sits above centered tabular digits. The period aligns near the digits' baseline and does not shift their center. Short screens lose the small lock symbol first. Below the clock's minimum space the system field remains available.

An unusually long prompt can wrap to two lines after measuring the translation at 13 px. The reader explanation starts 18 px below the field and can wrap separately. The native password text, selection handling, focus, submission, fingerprint integration and error motion stay with Omarchy. The installer preserves the system service, view and reader helper byte for byte in a versioned local copy. The accessory reads the wallpaper image and styles the visible surface and passive labels.

## Maintaining the renderers

The `size.lensCrop`, `size.lensBand`, `size.lensBend`, `size.lensSplit` and `size.lensEdge` values in [tokens.json](../library/tokens.json) describe the compiled effect. Changing a CSS variable cannot change the distance an image is sampled inside a compiled shader.

1. For an optical change, edit the named constants in [GlassLens.frag](../library/qml/GlassLens.frag) and their reference tokens together. A crop change also updates `lensCrop` in [GlassLens.qml](../library/qml/GlassLens.qml) and the [browser source](../library/src/lens.js). Keep the default Qt radius in step with `radius.lens`.
2. Rebuild the Qt binary with `python3 scripts/shaders.py`. Run `python3 library/build.py` to check those dimensions and regenerate the browser renderer, exported tokens and offline reference. Both commands run from the repository root.
3. Run [the release checks](VALIDATION.md#automated-checks). Compare a second instance in the same window with the first. A cached shader must keep a single rim. A missing shader must restore the native face. Include both states in the handoff.

## Sign off a material

1. Switch the [interactive lens](../examples/index.html#material) to Stripes using **Next scene**. Verify continuity across the center and curvature around the edge. Check the renderer name. A tinted fallback is a separate test result.
2. Try Error and Solid. Check all four corners, the icon inset and the text baseline. Return to Normal. Ensure the edge returns exactly once. Tab through the sample and use it with the keyboard.
3. Inspect the same area over white, black, a bright edge and an actual photo. Measure the brightest composite under each text run. Aim for 4.5 to 1 for text and 3 to 1 for meaningful symbols. Check selected text separately.
4. Switch the image while the control is visible. Test absent, unreadable and restored art. Confirm the fallback remains usable and the previous palette does not persist.
5. Run `python3 tests/lens.py` and both [browser checks](VALIDATION.md#automated-checks). The native test assembles the installer's actual lens on a passive surface. It checks pixels, layout and restoration without opening a real lock or accepting credentials.
