// Run against the actual app and single-file reference, including their CSS.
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
  function fits() {
    check(doc.documentElement.scrollWidth <= width+1, "horizontal overflow");
    for(const el of all("main, #desktop, #piece, #launcher, #resources, #controls, .workbench, .fg-meter, #remaining, #message")) {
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
    input(one("#term"),"mo");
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
    if (width===768) {
      for (const entry of all(".studies button")) entry.click();
      check(doc.body.hasAttribute("data-fg-bright"),"bright palette");
    }
    for (const lang of all("[data-language]")) {
      lang.click();
      for (const choice of all("#component-list button")) {
        choice.click();
        check(one("#code").textContent.length > 0,"empty snippet");
        fits();
      }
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
    for (const width of [320,390,768,1440]) {
      await verify(0,width);
      await verify(1,width);
    }
    document.title="PASS Focus timer and reference at 320, 390, 768 and 1440 px";
  } catch (err) {
    document.title="FAIL "+err.message;
  }
})();
