"use strict";
const assert = require("node:assert/strict");
const { test } = require("node:test");
const { bind, colors, setPalette } = require("../web/glass.js");
const { tokens } = require("../tokens.json");

function luminance(hex) {
  const v = hex.slice(1).match(/../g).map(c => parseInt(c, 16) / 255)
    .map(c => c <= .04045 ? c / 12.92 : ((c + .055) / 1.055) ** 2.4);
  return .2126*v[0] + .7152*v[1] + .0722*v[2];
}
function contrast(fg, bg) {
  const [a, b] = [fg, bg].map(luminance).sort((x,y) => y-x);
  return (a + .05) / (b + .05);
}
function frame(fn) {
  const data = new Uint8ClampedArray(1024 * 4);
  for (let i = 0; i < 1024; i++) data.set([...fn(i), 255], 4 * i);
  return {width: 32, height: 32, data};
}
test("reject malformed or empty images", () => {
  assert.throws(() => colors({width:1, height:2, data:[]}), TypeError);
  assert.throws(() => colors({width:1, height:1, data:[0,0,0,0]}), RangeError);
});
test("both solid and sampled palettes maintain high text contrast", () => {
  const fixtures = [[0,0,0], [255,255,255], [128,128,128], [255,0,0], [0,255,0], [0,0,255], [0,255,255]];
  for (const v of fixtures) {
    const p = colors(frame(() => v));
    assert.equal(p.bright, v[1] === 255);
    assert.ok(contrast(p.text, p.base) >= 7);
    assert.ok(contrast(p.accent, tokens.color.onAccent) >= 4.5);
    for (const k of ["base","deep","text","glow","flash","rim","accent","reflection"])
      assert.match(p[k], /^#[a-f0-9]{6}$/);
  }
  assert.ok(contrast(tokens.color.muted, tokens.color.raised) >= 4.5);
  assert.ok(contrast(tokens.color.onAccent, tokens.color.accent) >= 4.5);
});
test("a small vivid highlight does not dominate the base", () => {
  const p = colors(frame(i => i < 70 ? [255,35,14] : [84,94,133]));
  assert.ok(parseInt(p.glow.slice(5), 16) > parseInt(p.glow.slice(1,3), 16));
  assert.ok(parseInt(p.flash.slice(1,3), 16) > parseInt(p.flash.slice(5), 16));
});
test("palette application filters keys, values and low contrast", () => {
  const set = {};
  const el = {style: {setProperty: (k,v) => set[k]=v}, toggleAttribute: (k,v) => set[k]=v};
  setPalette(el, {text:"#111111",base:"#eeeeee",accent:"#112211",rim:"invalid",other:"#000000",glow:"#ccddff",bright:true});
  assert.deepEqual(set, {"--fg-color-glow":"#ccddff","data-fg-bright":true});
});
test("brightness follows the 90th percentile and ignores transparent pixels", () => {
  const patch = n => frame(i => i < n ? [255,255,255] : [12,12,21]);
  assert.equal(colors(patch(102)).bright, false);
  const bright = patch(103);
  assert.equal(colors(bright).bright, true);
  assert.equal(colors(bright).stripLightness, 1);
  for (let i=0; i<103; i++) bright.data[4*i + 3]=0;
  assert.equal(colors(bright).bright, false);
});
test("white under a dark wallpaper keeps even empty workspace numbers legible", () => {
  // Baseline face only. Inspect white.html for the composited rim and highlights.
  const { color, alpha, optics } = tokens;
  const rgb = hex => hex.slice(1).match(/../g).map(c => parseInt(c, 16));
  const hex = values => "#" + values.map(x => Math.round(x).toString(16).padStart(2, "0")).join("");
  const over = (ink, bg, a) => ink.map((x,i) => x * a + bg[i] * (1-a));
  const white = 255 * ((optics.brightness - .5) * optics.contrast + .5);
  const base = over(rgb(color.base), [white,white,white], alpha.bar);
  for (const state of [alpha.workspaceActive, alpha.workspaceOccupied, alpha.workspaceEmpty])
    assert.ok(contrast(hex(over(rgb(color.text), base, state)), hex(base)) >= 4.5);
});
test("tracking respects reduced motion, cancels queued work and releases listeners", () => {
  const prefs = new EventTarget(), root = new EventTarget();
  const original = new Map();
  let pending, position, still = false;
  const pane = {
    style: {
      setProperty: (key,value) => { position=value; },
      removeProperty: () => { position=undefined; }
    },
    closest: () => still,
    getBoundingClientRect: () => ({ left: 100, width: 200 })
  };
  root.closest = () => pane;
  root.contains = el => el === pane;
  const move = () => root.dispatchEvent(Object.assign(new Event("pointermove"),
    { pointerType: "mouse", clientX: 150 }));
  const shims = {
    matchMedia: () => prefs,
    requestAnimationFrame: fn => { pending=fn; return 1; },
    cancelAnimationFrame: () => { pending=undefined; }
  };
  try {
    for (const key in shims) {
      original.set(key, Object.getOwnPropertyDescriptor(globalThis,key));
      globalThis[key] = shims[key];
    }
    const dispose = bind(root);
    move(); pending();
    assert.equal(position, "25.0%");
    move();
    prefs.matches = true;
    prefs.dispatchEvent(new Event("change"));
    move();
    assert.equal(pending, undefined);
    assert.equal(position, undefined);
    prefs.matches = false;
    still = true;
    move();
    assert.equal(pending, undefined);
    still = false;
    move();
    assert.ok(pending);
    dispose();
    move();
    assert.equal(pending, undefined);
  } finally {
    for (const [key,descriptor] of original) {
      if (descriptor) Object.defineProperty(globalThis,key,descriptor);
      else delete globalThis[key];
    }
  }
});

const model = {};
require("node:vm").runInNewContext(require("node:fs").readFileSync(
  require.resolve("../examples/timer.js"), "utf8"), model);

test("browser and Qt timer model accepts only whole minutes from 1 through 180", () => {
  for (const text of ["", "0", "-2", "1.5", "181", "1e2", "text"])
    assert.equal(model.initial(text).total, 0);
  assert.equal(model.display(model.initial("1")), "01:00");
  assert.equal(model.display(model.initial("180")), "180:00");
});

test("late ticks, pause, resume and restart use elapsed time", () => {
  const start = model.toggle(model.initial("1"), 1000);
  const paused = model.toggle(start, 13000);
  assert.equal(model.progress(paused), 20);
  assert.equal(model.display(model.tick(paused, 21000)), "00:48");
  const resumed = model.toggle(paused, 25000);
  assert.equal(model.progress(model.tick(resumed, 72999)), 99);
  const finished = model.tick(resumed, 88888);
  assert.equal(finished.phase, "Complete");
  assert.equal(model.progress(finished), 100);
  assert.equal(model.display(model.toggle(finished, 90000)), "01:00");
});
