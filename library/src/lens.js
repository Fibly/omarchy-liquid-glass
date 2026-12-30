/* Fibly Liquid Glass • MIT. Optional local image renderer.
   Run library/build.py to insert the shared Qt fragment shader. */
(function (root, create) {
  "use strict";
  const api = create();
  if (typeof module === "object" && module.exports) module.exports = api;
  else root.FiblyLens = api;
})(globalThis, function () {
  "use strict";
  const vertex = `#version 300 es
out vec2 qt_TexCoord0;
void main() {
  vec2 p = vec2(float((gl_VertexID << 1) & 2),float(gl_VertexID & 2));
  qt_TexCoord0 = vec2(p.x,1.-p.y);
  gl_Position = vec4(p*2.-1.,0.,1.);
}`;
  const fragment = "/*@FRAGMENT*/";
  const lensCrop = 40;
  const media = "(forced-colors: active), (prefers-contrast: more), (prefers-reduced-transparency: reduce)";
  const states = new WeakMap();
  const devices = new WeakMap();

  // Share one drawing surface per document. A finished bitmap survives
  // context loss and does not require an animation or a full-window texture.
  function device(doc) {
    if (devices.has(doc)) return devices.get(doc);
    const out = doc.createElement("canvas");
    const gl = out.getContext("webgl2", {alpha:true, antialias:false, depth:false, stencil:false});
    devices.set(doc, null);
    if (!gl) return null;
    const program = gl.createProgram();
    for (const [type, source] of [[gl.VERTEX_SHADER,vertex],[gl.FRAGMENT_SHADER,fragment]]) {
      const part = gl.createShader(type);
      gl.shaderSource(part,source);
      gl.compileShader(part);
      gl.attachShader(program,part);
      gl.deleteShader(part);
    }
    gl.linkProgram(program);
    if (!gl.getProgramParameter(program,gl.LINK_STATUS)) {
      gl.deleteProgram(program);
      return null;
    }
    gl.useProgram(program);
    const uniforms = {};
    for (const key of ["extent","curve","alert","highlight"]) uniforms[key] = gl.getUniformLocation(program,key);
    const texture = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D,texture);
    for (const p of [gl.TEXTURE_MIN_FILTER,gl.TEXTURE_MAG_FILTER]) gl.texParameteri(gl.TEXTURE_2D,p,gl.LINEAR);
    for (const p of [gl.TEXTURE_WRAP_S,gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D,p,gl.CLAMP_TO_EDGE);
    out.addEventListener("webglcontextlost", e => { e.preventDefault(); devices.delete(doc); });
    const result = {gl, out, uniforms, crop:doc.createElement("canvas")};
    devices.set(doc,result);
    return result;
  }

  function draw(canvas, image) {
    const doc = canvas.ownerDocument, win = doc.defaultView, face = canvas.parentElement;
    if (!face || !face.classList.contains("fg-lens") || !image || image === canvas ||
        !(image instanceof win.HTMLImageElement || image instanceof win.HTMLCanvasElement) ||
        face.closest("[data-fg-solid]") || win.matchMedia(media).matches) return false;
    const box = canvas.getBoundingClientRect(), region = image.getBoundingClientRect();
    const w = box.width, h = box.height;
    const iw = image.naturalWidth ?? image.width, ih = image.naturalHeight ?? image.height;
    if (!w || !h || w > 1600 || h > 600 || !iw || !ih || !region.width || !region.height ||
        box.left < region.left - .5 || box.top < region.top - .5 ||
        box.right > region.right + .5 || box.bottom > region.bottom + .5) return false;
    const engine = device(doc);
    if (!engine || engine.gl.isContextLost()) return false;
    const {gl, out, uniforms, crop} = engine;
    const style = win.getComputedStyle(face);
    const fit = win.getComputedStyle(image).objectFit;
    let x = region.width / iw, y = region.height / ih;
    if (fit === "cover") x = y = Math.max(x,y);
    else if (fit !== "fill") return false;
    const u = (box.left - region.left + (iw*x - region.width)/2 - lensCrop)/x;
    const v = (box.top - region.top + (ih*y - region.height)/2 - lensCrop)/y;
    const cw = w + 2*lensCrop, ch = h + 2*lensCrop;
    crop.width = Math.ceil(cw*.6);
    crop.height = Math.ceil(ch*.6);
    const brush = crop.getContext("2d");
    brush.drawImage(image,u,v,cw/x,ch/y,0,0,crop.width,crop.height);
    const scale = Math.min(3,win.devicePixelRatio || 1);
    const width = Math.round(w*scale), height = Math.round(h*scale);
    if (out.width !== width) out.width = width;
    if (out.height !== height) out.height = height;
    gl.viewport(0,0,width,height);
    gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,crop);
    const accent = style.getPropertyValue("--fg-color-accent").trim();
    const color = /^#[0-9a-f]{6}$/i.test(accent) ? accent : "#cbb6fa";
    const rgb = [1,3,5].map(i => parseInt(color.slice(i,i+2),16)/255);
    gl.uniform4f(uniforms.highlight,...rgb,1);
    gl.uniform1f(uniforms.curve,Math.min(parseFloat(style.borderTopLeftRadius) || 0,w/2,h/2));
    gl.uniform1f(uniforms.alert,face.hasAttribute("data-fg-alert") ? 1 : 0);
    gl.uniform2f(uniforms.extent,w,h);
    gl.drawArrays(gl.TRIANGLES,0,3);
    if (gl.isContextLost() || gl.getError() !== gl.NO_ERROR) return false;
    const context = canvas.getContext("2d");
    if (!context) return false;
    canvas.width = width;
    canvas.height = height;
    context.drawImage(out,0,0);
    return true;
  }

  function paint(canvas,image) {
    let ready = false;
    try { ready = draw(canvas,image); }
    catch (e) {
      // A missing, rejected or cross-origin image uses the CSS backing.
      if (!(e instanceof Error || e instanceof DOMException)) throw e;
    }
    canvas.toggleAttribute("data-fg-painted",ready);
    return ready;
  }

  function bind(canvas,image) {
    states.get(canvas)?.destroy();
    const win = canvas.ownerDocument.defaultView;
    const prefers = win.matchMedia(media);
    let stopped = false;
    function refresh() { return !stopped && paint(canvas,image); }
    const size = new win.ResizeObserver(refresh);
    size.observe(canvas);
    size.observe(image);
    const appearance = new win.MutationObserver(refresh);
    for (let p = canvas.parentElement; p; p = p.parentElement) {
      appearance.observe(p,{attributes:true,attributeFilter:["data-fg-solid","data-fg-alert"]});
    }
    image.addEventListener("load",refresh);
    image.addEventListener("error",refresh);
    prefers.addEventListener("change",refresh);
    win.addEventListener("resize",refresh);
    function destroy() {
      if (stopped) return;
      stopped = true;
      size.disconnect();
      appearance.disconnect();
      image.removeEventListener("load",refresh);
      image.removeEventListener("error",refresh);
      prefers.removeEventListener("change",refresh);
      win.removeEventListener("resize",refresh);
      canvas.removeAttribute("data-fg-painted");
      states.delete(canvas);
    }
    const handle = Object.freeze({refresh,destroy});
    states.set(canvas,handle);
    refresh();
    return handle;
  }
  return Object.freeze({paint,bind});
});
