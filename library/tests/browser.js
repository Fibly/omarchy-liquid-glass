// Run against the actual app and single-file reference, including their CSS.
const qtExamples=[];
let measurements=0;
function panelWidths(samples, max=440) {
  if (!sweep) return samples;
  return Array.from({length:max-260+1}, (_,i)=>260+i);
}
async function verify(page, width) {
  const frame = document.createElement("iframe");
  frame.width=width;
  frame.height=640;
  const loaded=new Promise(resolve => frame.onload=resolve);
  frame.srcdoc=pages[page];
  document.body.append(frame);
  await loaded;
  const win=frame.contentWindow;
  const doc=frame.contentDocument;
  const one=s=>doc.querySelector(s);
  const all=s=>[...doc.querySelectorAll(s)];
  function check(ok, message) {
    if (!ok) throw Error((page ? "Reference" : "Focus")+" "+width+"px "+message);
  }
  const ids = all("[id]").map(el=>el.id);
  check(new Set(ids).size===ids.length,"duplicate element IDs");
  // Chromium snaps outline dimensions down to whole device pixels. Compare
  // against the exact expected stroke at this scale, including fractional zoom.
  function focusGeometry(style) {
    const dpr=win.devicePixelRatio;
    const snapped=(value,px)=>Math.abs(parseFloat(value)*dpr - Math.floor(px*dpr))<.001;
    return style.outlineStyle==="solid" && snapped(style.outlineWidth,2) && snapped(style.outlineOffset,3);
  }
  function fits() {
    check(doc.documentElement.scrollWidth <= width+1, "horizontal overflow");
    for(const el of all("main, nav, #lens-stage, #layout-stage, #layout-panel, .layout-measures, #layout-actions, .lens-study, .lens-notes, #next-scene, .tabs, #desktop, #piece, #launcher, #resources, #controls, .workbench, .fg-meter, #remaining, #message")) {
      if (el.getBoundingClientRect().width)
        check(el.scrollWidth <= el.clientWidth+1, "overflow in "+(el.id || el.className || el.nodeName));
    }
  }
  function input(field, value) {
    field.focus();
    field.value=value;
    field.dispatchEvent(new win.Event("input", {bubbles:true}));
  }
  function key(name) {
    doc.activeElement.dispatchEvent(new win.KeyboardEvent("keydown", {key:name, bubbles:true, cancelable:true}));
  }
  function clean() {
    check(win.issues && !win.issues.length, "page warning or error "+win.issues?.join(" | "));
  }
  function patterns() {
    const sample=doc.createElement("div");
    sample.style.cssText="position:fixed;left:0;top:0";
    sample.innerHTML='<style>'+layout+'</style><section class="fg-glass fg-panel settings">'+
      '<div class="actions"><button class="fg-button">Cancel</button><button class="fg-button">Save</button></div>'+
      '<a class="fg-row" href="#components" aria-current="page">Components</a></section>';
    doc.body.append(sample);
    const card=sample.querySelector("section"), row=sample.querySelector("a");
    const [a,b]=sample.querySelectorAll("button");
    for (const n of panelWidths([320,390,391,398])) {
      sample.style.width=n+"px";
      const panel=card.getBoundingClientRect(), left=a.getBoundingClientRect(), right=b.getBoundingClientRect();
      check(panel.width===Math.min(n-32,366) && left.left-panel.left===18 && panel.right-right.right===18,
        "guide panel width or inset at "+n);
      check(right.left-left.right===12 && Math.abs(left.width-right.width)<=1,"guide action alignment");
    }
    for (const dir of ["ltr","rtl"]) {
      row.dir=dir;
      row.focus();
      const style=win.getComputedStyle(row);
      check(style.boxShadow.includes("inset") && style.boxShadow.includes(dir==="rtl"?"-3px":" 3px"),
        "selected "+dir+" row lost its marker");
      if(row.matches(":focus-visible"))
        check(focusGeometry(style) && style.boxShadow.includes("0px 0px 0px 3px"),`focus clearance, width ${style.outlineWidth} offset ${style.outlineOffset} backing ${style.boxShadow}`);
      row.blur();
    }
    const button=a;
    button.classList.add("fg-primary");
    button.setAttribute("aria-pressed","true");
    button.focus();
    const active=win.getComputedStyle(button);
    check(active.boxShadow.includes(active.color) && active.color!==active.backgroundColor,
      "primary selection marker has no contrast");
    if (button.matches(":focus-visible"))
      check(focusGeometry(active) && active.boxShadow.includes("0px 0px 0px 3px"),
        "primary marker displaced focus");
    // Exercise the identical markup a reader copies out of STYLE.md.
    sample.innerHTML=starter;
    const view=sample.firstElementChild;
    const [title,control,meter,apply]=[...view.children];
    const rect=e=>e.getBoundingClientRect();
    for(const n of panelWidths([260,320,366,390])){
      sample.style.width=n+"px";
      const panel=rect(view);
      check(panel.width===Math.min(n,366) && rect(title).top-panel.top===18 &&
        panel.bottom-rect(apply).bottom===18,"starter panel inset");
      for(const e of view.children){
        const box=rect(e);
        check(box.left-panel.left===18 && panel.right-box.right===18,"starter panel edge "+n);
        if(e!==title) check(Math.abs(box.top-rect(e.previousElementSibling).bottom-16)<.05,"stack gap "+n);
      }
      check(rect(control.querySelector("input")).right===rect(apply).right &&
        rect(meter.querySelector("progress")).right===rect(apply).right,"unaligned control axis");
    }
    sample.remove();
  }
  function inspectSpacing() {
    const inspector=one("#spacing");
    const range=one("#layout-width"), panel=one("#layout-panel"), size=one("#layout-stage");
    inspector.open=true;
    inspector.dispatchEvent(new win.Event("toggle"));
    const bounds=e=>e.getBoundingClientRect();
    // Force a fractional stage even at 1×. The slider uses whole pixels
    // and should preserve the requested width while the stage is narrow.
    size.style.width="269.75px";
    inspector.dispatchEvent(new win.Event("toggle"));
    check(range.max==="269" && range.value==="269" && one("#measure-panel").textContent==="237 px" &&
          one("#measure-actions").textContent==="94.5 + 94.5 px","fractional stage limit");
    size.style.removeProperty("width");
    inspector.dispatchEvent(new win.Event("toggle"));
    const limit=Math.min(440,Math.floor(bounds(size).width));
    check(+range.max===limit && +range.value===Math.min(limit,390),"restore preferred width");
    for (const n of panelWidths(new Set([260,320,390,391,398,440,limit]),limit)) {
      if (n>limit) continue;
      input(range,String(n));
      for (const rtl of [false,true]) {
        const toggle=one("#layout-rtl");
        if (toggle.checked!==rtl) toggle.click();
        const card=bounds(panel), group=bounds(one("#layout-actions"));
        const [a,b]=all("#layout-actions button").map(bounds);
        const track=bounds(one("#layout-dim"));
        const label=bounds(one("#layout-title"));
        const meter=bounds(one("#layout-panel progress"));
        check(Math.abs(card.width-Math.min(n-32,366))<.05 && Math.abs(label.left-card.left-18)<.05 &&
          Math.abs(group.left-label.left)<.05 && Math.abs(card.right-group.right-18)<.05 &&
          Math.abs(meter.left-label.left)<.05 && Math.abs(meter.right-label.right)<.05,
          "panel columns at "+n);
        check(Math.abs(rtl?track.left-label.left:track.right-label.right)<.05 &&
              Math.abs((rtl?a.left-b.right:b.left-a.right)-12)<.05,"mirrored layout at "+n);
        check(one("#measure-panel").textContent===Math.min(n-32,366)+" px" &&
              one("#measure-content").textContent===Math.min(n-68,330)+" px" &&
              one("#measure-insets").textContent==="18 + 18 px" &&
              one("#measure-gap").textContent==="12 px" &&
              one("#layout-value").textContent===n+" px", "measurement values at "+n);
        const cell=(Math.min(n-32,366)-36-12)/2;
        check(Math.abs(a.width-cell)<.05 && Math.abs(b.width-cell)<.05 &&
              Math.abs(a.top-b.top)<.05 && Math.abs(a.bottom-b.bottom)<.05 &&
              one("#measure-actions").textContent===cell+" + "+cell+" px","action alignment at "+n);
        const stage=bounds(size);
        check(Math.abs((card.left+card.right-stage.left-stage.right)/2)<.51,"off-center panel at "+n);
        for (const el of all("#layout-panel, #layout-panel button, #layout-panel label, #layout-title, #layout-actions"))
          check(el.scrollWidth<=el.clientWidth+1,"panel overflow in "+el.tagName+" at "+n);
        measurements++;
        fits();
      }
    }
    one("#layout-guides").click();
    check(!one("#layout-window").hasAttribute("data-guides"), "clear layout marks");
    one("#layout-dim").click();
    one("#layout-actions button[type=submit]").click();
    check(one("#layout-art").style.opacity==="0.55" && one("#layout-panel progress").value===55,"apply layout preview");
    one("#layout-actions button[type=reset]").click();
    check(one("#layout-art").style.opacity==="1" && !one("#layout-dim").checked &&
          one("#layout-panel progress").value===100, "reset layout preview");
    inspector.open=false;
  }
  function material() {
    const image=one("#glass-image"), stage=one("#lens-stage"), face=one("#next-scene");
    const area=stage.getBoundingClientRect(), box=face.getBoundingClientRect();
    const arrow=one("#next-scene svg").getBoundingClientRect();
    const center=(r,k)=>k==="x"?r.left+r.width/2:r.top+r.height/2;
    check(Math.abs(center(area,"x")-center(box,"x"))<.6 &&
          Math.abs(center(area,"y")-center(box,"y"))<.6 &&
          Math.abs(center(box,"y")-center(arrow,"y"))<.6, "lens center");
    check(box.width<=381 && box.height>=67 && box.left-area.left>=15.9 &&
          Math.abs(box.right-arrow.right-20)<.6,"lens edge or inset");
    for(let i=0;i<3;i++) face.click();
    check(one("#lens-name").textContent==="Stripes","lens scene");
    check(image.hasAttribute("data-fg-painted")===webgl,"unexpected image renderer");
    if(webgl) {
      const ctx=image.getContext("2d",{willReadFrequently:true});
      const row=ctx.getImageData(0,Math.floor(image.height/2),image.width,1).data;
      const values=[];
      for(let x=20;x<image.width-20;x++) values.push(row[x*4+1]);
      check(Math.max(...values)-Math.min(...values)>36,"flat web lens");
      check(ctx.getImageData(0,0,1,1).data[3]===0,"square web lens corner");
    } else {
      check(win.getComputedStyle(face).getPropertyValue("--fg-lens-density").trim()==="0.23",
        "stacked tint in fallback");
    }
    one('[data-material="alert"]').click();
    check(face.hasAttribute("data-fg-alert") && face.textContent.includes("Try"),"error feedback");
    const errorRim=win.getComputedStyle(face).boxShadow;
    check(webgl ? errorRim==="none" : errorRim.includes("1.5px"),"error lens must have one rim");
    fits();
    one('[data-material="solid"]').click();
    check(!image.hasAttribute("data-fg-painted") && one("#lens-finish").textContent==="Solid","solid mode");
    one('[data-material="normal"]').click();
    check(image.hasAttribute("data-fg-painted")===webgl,"lens restore");
    // The static one-shot API should obey solid mode even without an observer.
    stage.setAttribute("data-fg-solid","");
    check(win.getComputedStyle(image).visibility==="hidden" &&
      win.getComputedStyle(face).backgroundColor!=="rgba(0, 0, 0, 0)", "one-shot solid underlay");
    stage.removeAttribute("data-fg-solid");
    const white=doc.createElement("div");
    white.style.cssText="background:white;position:fixed;inset:0;padding:32px";
    white.innerHTML='<button type="button" class="fg-lens">Focus</button>';
    doc.body.append(white);
    const focus=white.querySelector("button");
    focus.focus();
    const ring=win.getComputedStyle(focus);
    const base=win.getComputedStyle(focus,"::after");
    check(focus.matches(":focus-visible") && focusGeometry(ring)
        && base.boxShadow.includes("0px 0px 0px 3px") && base.pointerEvents==="none",`lens focus on white, width ${ring.outlineWidth} offset ${ring.outlineOffset} backing ${base.boxShadow}`);
    white.remove();
    const demo=win.FiblyLens.bind(image,one("#lens-art"));
    demo.destroy();
    check(!image.hasAttribute("data-fg-painted") && demo.refresh()===false,"lens cleanup");
  }
  clean();
  fits();
  if (!page) {
    const minutes=one("#minutes");
    input(minutes,"181");
    check(one("#start").disabled && !one("#error").hidden,"invalid input");
    fits();
    input(minutes,"180");
    check(one("#remaining").textContent==="180:00","long time");
    fits();
    one("#start").click();
    check(minutes.readOnly && one("#state").textContent==="Running","start");
    key("Escape");
    check(one("#state").textContent==="Paused","pause");
    one("#start").click();
    check(one("#state").textContent==="Running","resume");
    one("#reset").click();
    check(!minutes.readOnly && doc.activeElement===minutes,"reset focus");
    one("#solid").click();
    one("#still").click();
    check(doc.body.hasAttribute("data-fg-solid") && doc.body.hasAttribute("data-fg-still"),"preferences");
  } else {
    check(one(".date").getBoundingClientRect().right < one(".spaces").getBoundingClientRect().left,"clock overlaps workspaces");
    check(one(".spaces").getBoundingClientRect().right < one(".indicators").getBoundingClientRect().left,"workspace overlap");
    const appArt=all("#icons button > svg:first-child");
    function checkArtwork(node) {
      const paint=win.getComputedStyle(node);
      check(paint.filter==="none" && paint.boxShadow==="none" && paint.opacity==="1" &&
            paint.backgroundImage==="none" && paint.backgroundColor==="rgba(0, 0, 0, 0)",
            "app artwork must keep its original appearance");
    }
    check(appArt.length===5,"missing preview artwork");
    appArt.forEach(checkArtwork);
    input(one("#term"),"mo");
    const resultIcon=one("#results button > svg:first-child");
    checkArtwork(resultIcon);
    check(resultIcon.isEqualNode(appArt[0]),"search replaced the app icon");
    key("ArrowDown");
    check(doc.activeElement===one("#results button"),"search navigation");
    doc.activeElement.click();
    check(!one("#resources").hidden && doc.activeElement===one("#refresh"),"resource focus");
    one("#refresh").click();
    check(one("#resources progress").value===47,"meter refresh");
    fits();
    key("Escape");
    key("Escape");
    check(one("#term").value==="" && one("#icons").hidden===false,"clear");
    one("#icons button:nth-child(3)").click();
    const toast=one("#message");
    const edge=one("#message .fg-lifetime rect");
    check(!toast.hidden && edge.getBBox().width > 100,"reminder outline");
    toast.tabIndex=-1;
    toast.focus();
    check(edge.style.animationPlayState==="paused","focus pauses reminder");
    toast.dispatchEvent(new win.PointerEvent("pointerenter",{pointerType:"mouse"}));
    toast.blur();
    check(edge.style.animationPlayState==="paused","pointer keeps reminder paused");
    toast.dispatchEvent(new win.PointerEvent("pointerleave"));
    check(edge.style.animationPlayState==="running","reminder resumes");
    fits();
    one("#still").click();
    check(win.getComputedStyle(one("#still-switch")).transitionDuration==="0s","switch still mode");
    check(win.getComputedStyle(edge).animationName==="none","static reminder");
    const dismiss=win.FiblyGlass.showToast(toast,10);
    check(toast.querySelectorAll(".fg-lifetime").length===1,"replace reminder");
    await new Promise(resolve=>setTimeout(resolve,30));
    check(toast.hidden && !toast.querySelector(".fg-lifetime"),"reminder expired");
    dismiss();
    one("#usage").click();
    check(one("#resources").hidden===false,"shortcut");
    const mini=one("#usage span");
    const saved=mini.style.getPropertyValue("--reading");
    for (const percent of [0, 8, 100]) {
      mini.style.setProperty("--reading",percent+"%");
      const fill=parseFloat(win.getComputedStyle(mini,"::before").width);
      check(Math.abs(fill - mini.clientWidth * percent / 100) < .05, "mini meter "+percent+"%");
    }
    mini.style.setProperty("--reading",saved);
    one("#next").click();
    check(!one("#controls").hidden,"controls");
    one("#solid-switch").click();
    fits();
    one("#solid").click();
    patterns();
    inspectSpacing();
    material();
    if (width===768) {
      for (const entry of all(".studies button")) entry.click();
      check(doc.body.hasAttribute("data-fg-bright"),"bright palette");
    }
    let copied;
    Object.defineProperty(win.navigator,"clipboard",{value:{writeText:async text=>{copied=text;}}});
    for (const lang of all("[data-language]")) {
      lang.click();
      for (const choice of all("#component-list button")) {
        choice.click();
        check(one("#code").textContent.length > 0,"empty snippet");
        copied=null;
        one("button#copy-snippet span").click();
        await Promise.resolve();
        check(copied===one("#code").textContent,"Copy button did not copy the current example");
        if (lang.dataset.language==="qml" && width===320) qtExamples.push(copied);
        fits();
      }
    }
    // Verify every public naming pair, the actual copy target and search aliases.
    const defaults=JSON.parse(one("#defaults").textContent).tokens;
    const entries=Object.entries(defaults).flatMap(([group,values])=>
      Object.keys(values).map(k=>group+k[0].toUpperCase()+k.slice(1)));
    for (const naming of ["css","qml"]) {
      one('[data-naming="'+naming+'"]').click();
      const rows=all("#token-list .token");
      check(rows.length===entries.length,"missing token entries");
      rows.forEach((row,i)=>{
        const key=entries[i], css="--fg-"+key.replace(/[A-Z]/g,c=>"-"+c.toLowerCase());
        const expr=naming==="css"?"var("+css+")":"FG.Tokens."+key;
        const button=row.querySelector("button");
        copied=null;
        button.click();
        check(copied===expr && button.getAttribute("aria-label")==="Copy "+expr, "incorrect token "+expr);
        check(row.scrollWidth<=row.clientWidth+1, "overflow in "+expr);
      });
      await Promise.resolve();
      for (const value of ["size.lensBend","--fg-size-lens-bend","FG.Tokens.sizeLensBend"]) {
        input(one("#token-query"),value);
        check(all(".token").length===1 && one(".token small").textContent==="size.lensBend · 14px","find "+value);
      }
      input(one("#token-query"),"unknown_token");
      check(!one(".token") && one("#token-count").textContent.includes("No matching"), "empty search");
      input(one("#token-query"),"");
    }
    for (const option of all("#group option")) {
      one("#group").value=option.value;
      one("#group").dispatchEvent(new win.Event("change"));
      check(one(".token"),"empty tokens");
      fits();
    }
  }
  fits();
  clean();
  frame.remove();
}
(async()=>{
  try {
    for (const width of viewports) {
      await verify(0,width);
      await verify(1,width);
    }
    const result=document.createElement("pre");
    result.id="copied-qml";
    result.textContent=JSON.stringify(qtExamples);
    document.body.append(result);
    document.title="PASS Focus, guide grid, "+(webgl?"WebGL lens":"tinted fallback")+
      " and reference at "+viewports.length+" viewport widths, "+measurements+" inspector layouts";
  } catch (err) {
    document.title="FAIL "+err.message;
  }
})();
