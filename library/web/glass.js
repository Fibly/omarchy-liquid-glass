/* Fibly Liquid Glass • MIT. Standalone script or CommonJS, no side effects on the page. */
(function (root, factory) {
  "use strict";
  const api = factory();
  if (typeof module === "object" && module.exports) module.exports = api;
  else root.FiblyGlass = api;
})(globalThis, function () {
  "use strict";
  const clamp = (n, low = 0, high = 1) => Math.min(high, Math.max(low, n));
  const linear = Array.from({ length: 256 }, (_, i) => {
    const c = i / 255;
    return c <= .04045 ? c / 12.92 : Math.pow((c + .055) / 1.055, 2.4);
  });
  function luminance(hex) {
    const rgb = [1, 3, 5].map(i => linear[parseInt(hex.slice(i, i + 2), 16)]);
    return .2126 * rgb[0] + .7152 * rgb[1] + .0722 * rgb[2];
  }

  // Gamut-map OKLCh by reducing only chroma. The two hues stay distinct.
  function srgb(L, chroma, hue) {
    const x = Math.cos(hue), y = Math.sin(hue);
    let low = 0, high = chroma, rgb;
    for (let i = 0; i < 12; i++) {
      const a = x * chroma, b = y * chroma;
      const l = (L + .3963377774 * a + .2158037573 * b) ** 3;
      const m = (L - .1055613458 * a - .0638541728 * b) ** 3;
      const s = (L - .0894841775 * a - 1.291485548 * b) ** 3;
      rgb = [4.0767416621*l - 3.3077115913*m + .2309699292*s,
        -1.2684380046*l + 2.6097574011*m - .3413193965*s, -.0041960863*l - .7034186147*m + 1.707614701*s];
      if (rgb.every(v => v >= 0 && v <= 1)) {
        if (chroma === high) break;
        low = chroma;
      } else high = chroma;
      chroma = (low + high) / 2;
    }
    return "#" + rgb.map(c => Math.round(255 * clamp(c <= .0031308 ? c * 12.92 :
      1.055 * Math.pow(c, 1 / 2.4) - .055)).toString(16).padStart(2, "0")).join("");
  }

  // Reduced-size opaque sRGB ImageData. Ignore transparent pixels.
  function colors({ width, height, data }) {
    const count = width * height;
    if (!Number.isInteger(width) || !Number.isInteger(height) || width < 1 || height < 1 ||
        !data || data.length !== count * 4) throw new TypeError("Expected RGBA ImageData");
    const bins = Array.from({ length: 36 }, () => ({ area: 0, a: 0, b: 0, count: 0, flash: 0, fa: 0, fb: 0 }));
    const histogram = new Uint32Array(101);
    let sum = 0, n = 0;
    for (let i = 0; i < data.length; i += 4) {
      if (data[i + 3] < 128) continue;
      const r = linear[data[i]], g = linear[data[i+1]], b = linear[data[i+2]];
      const l = Math.cbrt(.4122214708*r + .5363325363*g + .0514459929*b);
      const m = Math.cbrt(.2119034982*r + .6806995451*g + .1073969566*b);
      const s = Math.cbrt(.0883024619*r + .2817188376*g + .6299787005*b);
      const light = .2104542553*l + .793617785*m - .0040720468*s;
      const a = 1.9779984951*l - 2.428592205*m + .4505937099*s;
      const z = .0259040371*l + .7827717662*m - .808675766*s;
      sum += light;
      histogram[Math.round(light * 100)]++;
      n++;
      const c = Math.hypot(a, z);
      if (c < .009 || light < .1) continue;
      const bucket = Math.atan2(z, a) * 18 / Math.PI;
      const mass = clamp((c - .008) / .018) ** .66 * clamp((light - .07) / .21) * (.86 + .46 * clamp(c / .10));
      const peak = (Math.max(0, c - .021) * 10) ** 2.1 * clamp((light - .10) / .54) ** 1.35;
      for (let j = Math.round(bucket) - 3; j <= Math.round(bucket) + 3; j++) {
        const t = (j - bucket) ** 2, weight = mass * clamp(1 - t / 12.25) ** 2;
        const bin = bins[(j + 36) % 36];
        bin.area += weight;
        bin.a += weight * a;
        bin.b += weight * z;
        if (peak && t < 5.76) {
          const q = (1 - t / 5.76) ** 2;
          bin.count += q;
          bin.flash += q * peak;
          bin.fa += q * peak * a;
          bin.fb += q * peak * z;
        }
      }
    }
    if (!n) throw new RangeError("No opaque pixels to sample");
    const field = bins.reduce((best, b) => b.area > best.area ? b : best);
    const area = field.area / n;
    const h = area < .012 ? 260 * Math.PI / 180 : Math.atan2(field.b, field.a);
    const c = area < .012 ? 0 : Math.hypot(field.a, field.b) / field.area;
    const peaks = bins.filter(b => b.count >= Math.max(5, n * .00085))
      .map(b => ({ score: b.flash / (b.count + 16) ** .61, hue: Math.atan2(b.fb, b.fa),
        chroma: Math.hypot(b.fa, b.fb) / b.flash, count: b.count }))
      .sort((x, y) => y.score - x.score);
    const flash = peaks[0] || { hue: h, chroma: c };
    const alt = peaks.find(b => Math.cos(b.hue - h) < .829 && b.score > .065 * flash.score && b.count > n * .004) || flash;
    const neutral = !c && !flash.chroma;
    const body = neutral ? .017 : clamp(c * 1.67 + .012, .027, .22) * clamp(area / .29, .31, 1);
    const sharp = neutral ? .025 : clamp(.036 + flash.chroma * 1.62, .039, .245);
    const lit = hue => .68 + .134 * Math.max(0, Math.cos(hue - 2.426)) - .027 * Math.max(0, Math.cos(hue - .436));
    let p90 = 0, total = histogram[0];
    while (p90 < 100 && total < n * .9) total += histogram[++p90];
    return {
      base: srgb(.168 + sum / n * .078, clamp(body * .255, .007, .043), h),
      deep: srgb(.133 + sum / n * .043, clamp(body * .195, .006, .032), h),
      text: srgb(.987, .004, h), rim: srgb(.947, clamp(body * .245, .008, .026), h),
      glow: srgb(lit(h), body, h), flash: srgb(lit(flash.hue), sharp, flash.hue),
      accent: srgb(.816, Math.min(.16, sharp * .81), flash.hue),
      reflection: srgb(lit(alt.hue) + .052, clamp(alt.chroma * 1.38 + .013, .025, .185), alt.hue),
      stripLightness: p90 / 100, bright: p90 >= 78
    };
  }

  function sample(source) {
    const canvas = document.createElement("canvas");
    const w = canvas.width = 156, h = canvas.height = 104;
    const ctx = canvas.getContext("2d", { willReadFrequently: true });
    if (!ctx) throw new Error("Canvas unavailable");
    const sw = source.naturalWidth || source.videoWidth || source.width;
    const sh = source.naturalHeight || source.videoHeight || source.height;
    if (!sw || !sh) throw new Error("Use a decoded image or canvas");
    const scale = Math.max(w / sw, h / sh);
    ctx.drawImage(source, (w - sw * scale) / 2, (h - sh * scale) / 2, sw * scale, sh * scale);
    return colors(ctx.getImageData(0, 0, w, h));
  }

  function setPalette(element, palette) {
    for (const key of ["base", "deep", "text", "rim", "glow", "flash", "accent", "reflection"]) {
      const value = palette[key];
      if (!/^#[0-9a-f]{6}$/i.test(value)) continue;
      if (["base", "deep"].includes(key) && luminance(value) > .06) continue;
      if (key === "text" && luminance(value) < .85) continue;
      if (key === "accent" && luminance(value) < .42) continue;
      element.style.setProperty("--fg-color-" + key, value);
    }
    if (Number.isFinite(palette.stripLightness))
      element.style.setProperty("--fg-strip-lightness", String(clamp(palette.stripLightness)));
    if (typeof palette.bright === "boolean") element.toggleAttribute("data-fg-bright", palette.bright);
  }

  // One listener per root. Newly inserted panels work without rebinding.
  function bind(root = document) {
    const motion = matchMedia("(prefers-reduced-motion: reduce), (prefers-reduced-transparency: reduce)");
    let active = null, frame = 0, x = 0;
    function reset() {
      cancelAnimationFrame(frame);
      frame = 0;
      if (active) active.style.removeProperty("--fg-x");
      active = null;
    }
    function move(event) {
      const pane = event.target.closest(".fg-glass");
      if (event.pointerType === "touch" || motion.matches || !pane || !root.contains(pane) ||
          pane.closest("[data-fg-still],[data-fg-solid]")) return reset();
      if (active !== pane) { reset(); active = pane; }
      x = event.clientX;
      if (!frame) frame = requestAnimationFrame(() => {
        frame = 0;
        const rect = active.getBoundingClientRect();
        active.style.setProperty("--fg-x", (100 * clamp((x - rect.left) / Math.max(1, rect.width), .04, .96)).toFixed(1) + "%");
      });
    }
    root.addEventListener("pointermove", move, { passive: true });
    root.addEventListener("pointerleave", reset);
    motion.addEventListener("change", reset);
    return function dispose() {
      root.removeEventListener("pointermove", move);
      root.removeEventListener("pointerleave", reset);
      motion.removeEventListener("change", reset);
      reset();
    };
  }
  const toasts = new WeakMap();
  // The timeout is independent of CSS animation, including in reduced motion.
  function showToast(element, lifetime = 5000) {
    if (!Number.isFinite(lifetime) || lifetime <= 0 || lifetime > 2147483647)
      throw new RangeError("Expected a positive timeout in milliseconds");
    toasts.get(element)?.();
    element.hidden = false;
    const svg = tag => element.ownerDocument.createElementNS("http://www.w3.org/2000/svg", tag);
    const ring = svg("svg");
    ring.setAttribute("class", "fg-lifetime");
    ring.setAttribute("aria-hidden", "true");
    const edge = svg("rect");
    edge.setAttribute("pathLength", "1");
    edge.style.animationDuration = lifetime + "ms";
    ring.append(edge);
    element.append(ring);
    let remaining = lifetime, started, timer, done = false;
    let hover = element.matches(":hover"), focus = element.matches(":focus-within");
    function sync() {
      if (done) return;
      edge.style.animationPlayState = hover || focus ? "paused" : "running";
      if (hover || focus) {
        if (timer === undefined) return;
        clearTimeout(timer);
        timer = undefined;
        remaining = Math.max(0, remaining - (performance.now() - started));
      } else if (timer === undefined) {
        started = performance.now();
        timer = setTimeout(dismiss, remaining);
      }
    }
    const handlers = {
      pointerenter(event) { if (event.pointerType !== "touch") { hover = true; sync(); } },
      pointerleave() { hover = false; sync(); },
      pointercancel() { hover = false; sync(); },
      focusin() { focus = true; sync(); },
      focusout(event) { focus = element.contains(event.relatedTarget); sync(); }
    };
    function dismiss() {
      if (done) return;
      done = true;
      clearTimeout(timer);
      for (const [type, listener] of Object.entries(handlers)) element.removeEventListener(type, listener);
      toasts.delete(element);
      ring.remove();
      element.hidden = true;
    }
    for (const [type, listener] of Object.entries(handlers)) element.addEventListener(type, listener);
    toasts.set(element, dismiss);
    sync();
    return dismiss;
  }
  return Object.freeze({ colors, sample, setPalette, bind, showToast });
});
