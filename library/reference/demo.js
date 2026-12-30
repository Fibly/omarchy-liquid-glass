const $ = s => document.querySelector(s);
const all = s => [...document.querySelectorAll(s)];
const tokens = JSON.parse($("#defaults").textContent);
const systemMotion = matchMedia("(prefers-reduced-motion: reduce)");
const still = () => document.body.hasAttribute("data-fg-still") || systemMotion.matches;
const arrow = '<svg aria-hidden="true"><use href="#arrow"/></svg>';
const paintIcon = (path) => '<svg aria-hidden="true" viewBox="0 0 64 64">' + path + '</svg>';
const kit = window.FiblyGlass;
kit.bind(document.body);
let currentStudy = 0, currentSpace = 0, activePalette, dismiss, timer2;
function announce(text) {
  $("#live").textContent = text;
  clearTimeout(timer2);
  timer2 = setTimeout(()=>$("#live").textContent="",1800);
}
function pop(text) {
  $("#message span").textContent=text;
  dismiss=kit.showToast($("#message"),4500);
}
function choose(index) {
  currentStudy=index;
  const art=$("#scene");
  paint(art,index);
  for(const specimen of [$("#sample-art"),$("#layout-art")])
    specimen.getContext("2d").drawImage(art,0,0,specimen.width,specimen.height);
  activePalette = kit.sample(art);
  kit.setPalette(document.body,activePalette);
  all(".studies button").forEach((b,i)=>b.setAttribute("aria-pressed",i===index));
  $("#swatches").replaceChildren(...["base","glow","flash","reflection","accent","rim"].map(k=>{
    const el=document.createElement("span");
    el.title = k + " " + activePalette[k];
    el.style.setProperty("--color",activePalette[k]);
    return el;
  }));
}
studies.forEach(({name},i)=>{
  const b=document.createElement("button");
  const c=document.createElement("canvas");
  c.width=96; c.height=72;
  paint(c,i);
  b.append(c,name);
  b.onclick=()=>choose(i);
  $(".studies").append(b);
});
choose(0);
const names=["Launcher","Resources","Controls"];
const panels=[$("#launcher"),$("#resources"),$("#controls")];
let opening;
systemMotion.addEventListener("change",()=>{ if(still()) opening?.cancel(); });
function space(index) {
  currentSpace=(index+3)%3;
  opening?.cancel();
  const lost=panels.some(p=>p.contains(document.activeElement));
  dismiss?.();
  panels.forEach((panel,i)=>{
    panel.hidden=i!==currentSpace;
    if (!panel.hidden && !still() && panel.animate) {
      const {scale,motion,ease}=tokens.tokens;
      const start=i===0 ? scale.launcher : scale.open;
      opening=panel.animate(
        [{opacity:.38,transform:"translateY(4px) scale("+start+")"},{opacity:1,transform:"none"}],
        {duration:i===0 ? motion.enter : motion.panelEnter,easing:"cubic-bezier("+ease.settle.join(",")+")"});
    }
  });
  all(".spaces button").forEach((b,i)=>b.setAttribute("aria-pressed",i===currentSpace));
  all(".spaces button")[currentSpace].setAttribute("data-fg-occupied", "");
  $("#usage").setAttribute("aria-expanded",currentSpace===1);
  $("#current").textContent=names[currentSpace];
  $("#tip").textContent=["Search the preview apps or switch workspaces.","Refresh to see the meters respond to new data.","Adjust the preview settings or press Escape to return."][currentSpace];
  if (lost) panels[currentSpace].querySelector("input,button")?.focus({preventScroll:true});
}
all("[data-space]").forEach(b=>b.onclick=()=>space(Number(b.dataset.space)));
$("#usage").onclick=()=>space(currentSpace===1 ? 0 : 1);
$("#prev").onclick=()=>space(currentSpace-1);
$("#next").onclick=()=>space(currentSpace+1);
const actions = [
  ["Monitor",paintIcon('<rect x="3" y="3" width="58" height="58" rx="15" fill="#143841"/><rect x="8" y="8" width="48" height="48" rx="11" fill="#09222e"/><path stroke="#204954" d="M9 22h46M9 42h46M22 9v46M42 9v46"/><path d="M8 35h11l6-15 9 26 8-19 5 8h9" stroke="#7ff8d6" stroke-width="3"/>'),()=>space(1)],
  ["Display",paintIcon('<rect x="3" y="3" width="58" height="58" rx="16" fill="url(#pearl)"/><path fill="#483987" d="M3 37 19 21 50 61H19Q3 61 3 45Z"/><path fill="#281c53" d="M9 57 42 25 61 43V46Q61 61 45 61H19Q12 61 9 57Z"/><circle fill="#fffbe9" cx="32" cy="18" r="7"/>'),()=>{ choose((currentStudy+1)%3); pop(studies[currentStudy].name+" wallpaper"); }],
  ["Focus",paintIcon('<rect x="3" y="3" width="58" height="58" rx="17" fill="#f77663"/><rect x="3" y="3" width="58" height="30" rx="17" fill="#ff9480"/><circle cx="32" cy="32" r="20" stroke="#fff6e4" stroke-width="5"/><path d="M32 20v13l8 6" stroke="#fff6e4" stroke-width="4"/>'),()=>pop("Focus reminder · Take a break")],
  ["Controls",paintIcon('<rect x="3" y="3" width="58" height="58" rx="15" fill="#5682ed"/><path d="M15 21h34M15 43h34" stroke="#18275b" stroke-width="8"/><g stroke="white" stroke-width="4"><path d="M15 21h10m-10 22h23"/></g><circle fill="white" cx="24" cy="21" r="8"/><circle fill="white" cx="40" cy="43" r="8"/>'),()=>space(2)],
  ["Palette",paintIcon('<circle cx="32" cy="32" r="29" fill="#fffaec"/><path d="M12 31a20 20 0 0 1 40 0Z" fill="#fec35f"/><path d="M31 12a20 20 0 0 1 0 40Z" fill="#ef689e"/><path d="M51 33a20 20 0 0 1-39 0Z" fill="#8963c9"/><circle cx="32" cy="32" r="8" fill="#fffaec"/>'),()=>{ location.hash="tokens"; $("#group").value="color"; $("#token-query").value=""; drawTokens(); $("#group").focus({preventScroll:true}); }]
];
function tile(action, row=false) {
  const b=document.createElement("button");
  if (row) b.className="fg-row";
  b.type="button"; b.innerHTML=action[1]+"<span>"+action[0]+"</span>"+(row?arrow:"");
  b.onclick=action[2];
  return b;
}
$("#icons").append(...actions.map(a=>tile(a)));
function matches() {
  const t=$("#term").value.trim().toLowerCase();
  return actions.filter(([name])=>name.toLowerCase().includes(t));
}
function search() {
  const results=$("#results");
  results.hidden=!$("#term").value.trim();
  $("#icons").hidden=!results.hidden;
  results.replaceChildren(...matches().map(a=>tile(a,true)));
  if (!results.children.length) results.innerHTML="<p>No matching apps</p>";
}
$("#term").oninput=search;
$("#query").onsubmit=e=>{e.preventDefault(); matches()[0]?.[2]();};
$("#launcher").addEventListener("keydown",e=>{
  if(e.isComposing || e.altKey || e.ctrlKey || e.metaKey || e.shiftKey) return;
  const field=$("#term");
  const items=all("#launcher > div:not([hidden]) button");
  const index=items.indexOf(e.target);
  if (!items.length || (index===-1 && e.target!==field)) return;
  if (index===-1 && !["ArrowDown","ArrowUp"].includes(e.key)) return;
  const horizontal=$("#results").hidden;
  if (e.key==="ArrowDown" || (horizontal && e.key==="ArrowRight")) {
    e.preventDefault();
    items[(index+1)%items.length].focus();
  } else if(e.key==="ArrowUp" || (horizontal && e.key==="ArrowLeft")) {
    e.preventDefault();
    (index===0 ? field : index===-1 ? items.at(-1) : items[index-1]).focus();
  }
});
$("#desktop").addEventListener("keydown",e=>{
  if(e.key==="Escape" && !e.isComposing) {
    e.preventDefault();
    if (!$("#message").hidden) { dismiss(); return; }
    if(currentSpace) space(0);
    else { $("#term").value=""; search(); $("#term").focus(); }
  }
});
for(const [key,name] of [["solid","Solid panels"],["still","Reduce motion"]]) {
  const b=$("#"+key), input=$("#"+key+"-switch");
  b.setAttribute("aria-label",name);
  function update(yes) {
    input.checked=yes;
    b.setAttribute("aria-pressed",yes);
    document.body.toggleAttribute("data-fg-"+key,yes);
    if (still()) opening?.cancel();
  }
  input.onchange=()=>update(input.checked);
  b.onclick=()=>update(!input.checked);
}
function clock() {
  const short=matchMedia("(max-width:700px)").matches;
  $("#clock").textContent=new Date().toLocaleString("en-US",short ?
    {hour:"2-digit",minute:"2-digit",hour12:false} :
    {weekday:"short",day:"numeric",month:"short",hour:"numeric",minute:"2-digit"});
}
clock();
setInterval(clock,15000);
matchMedia("(max-width:700px)").addEventListener("change",clock);
let cycle=0;
function readings(values) {
  const bars=all("#usage span");
  all("#resources progress").forEach((p,i)=>{
    p.value=values[i]; p.textContent=p.previousElementSibling.textContent=values[i]+"%";
    bars[i].style.setProperty("--reading",values[i]+"%");
    if (i>0) {
      const total=i===1 ? 16 : 512;
      const used=(total*values[i]/100).toFixed(i===1 ? 1 : 0);
      p.parentElement.querySelector("small").textContent=used+" GiB of "+total+" GiB";
    }
  });
}
readings([28,54,72]);
$("#refresh").onclick=()=>readings([[47,56,72],[83,65,73],[14,41,71],[28,54,72]][cycle++%4]);
$("#volume").oninput=e=>$(".range output").textContent=e.target.value+"%";

const components = [
  ["Button",'<button type="button" class="fg-button fg-primary">\n  Apply changes\n</button>',
   'FG.GlassButton {\n    text: "Apply changes"\n    primary: true\n}',piece=>piece.querySelector("button").onclick=()=>announce("Changes applied in the preview")],
  ["Switch",'<label class="fg-switch">\n  Stay awake\n  <input type="checkbox" role="switch" checked>\n</label>',
   'FG.GlassSwitch {\n    text: "Stay awake"\n    checked: true\n}'],
  ["Input",'<input class="fg-field" type="search"\n  aria-label="Find a widget"\n  placeholder="Find a widget">',
   'FG.GlassField {\n    Accessible.name: "Find a widget"\n    placeholderText: "Find a widget"\n}'],
  ["Meter",'<label class="fg-meter">\n  <span>Memory</span><span>54%</span>\n  <progress max="100" value="54">54%</progress>\n</label>',
   'FG.GlassMeter {\n    label: "Memory"\n    value: 0.54\n}'],
  ["Panel",'<section class="fg-glass fg-panel fg-stack">\n  <h3>Night light</h3>\n  <p>Until sunrise</p>\n</section>',
   `FG.GlassPanel {
    width: 280
    height: body.implicitHeight + 2 * inset
    Column {
        id: body
        x: parent.inset
        y: parent.inset
        width: parent.width - 2 * x
        spacing: FG.Tokens.spaceLg
        Text {
            text: "Night light"
            color: FG.Tokens.colorText
            font.family: FG.Tokens.fontSans
            font.pixelSize: FG.Tokens.typePanelTitle
            font.weight: FG.Tokens.weightStrong
        }
        Text {
            text: "Until sunrise"
            color: FG.Tokens.colorMuted
            font.family: FG.Tokens.fontSans
            font.pixelSize: FG.Tokens.typeBody
        }
    }
}`],
  ["Bar",'<div class="fg-glass fg-bar">\n  <span>Mon 28 Dec · 9:30 PM</span>\n</div>',
   'FG.GlassPanel {\n    width: 200\n    capsule: true\n    Text {\n        anchors.centerIn: parent\n        color: FG.Tokens.colorText\n        text: "Mon 28 Dec · 9:30 PM"\n    }\n}']
];
let selected=0,language="web";
function render() {
  const [name,web,qml,wire]=components[selected];
  const piece=$("#piece");
  piece.className=name==="Bar"?"fg-glass fg-bar":"fg-glass fg-panel fg-stack";
  piece.innerHTML=web;
  if (["Panel","Bar"].includes(name)) piece.replaceChildren(...piece.firstElementChild.children);
  if(wire) wire(piece);
  $("#snippet-title").textContent=name;
  $("#code").textContent=language==="web"?web:qml;
  $("#requirements").textContent=language==="web" ?
    "Link tokens.css, then glass.css. Add glass.js for pointer tracking." :
    'Import the qml directory as FG. The preview uses the matching web control.';
  all("[data-language]").forEach(b=>b.setAttribute("aria-pressed",b.dataset.language===language));
  all("#component-list button").forEach((b,i)=>b.setAttribute("aria-pressed",i===selected));
}
components.forEach(([label],i)=>{
  const b=document.createElement("button"); b.textContent=label;
  b.onclick=()=>{selected=i; render();};
  $("#component-list").append(b);
});
all("[data-language]").forEach(b=>b.onclick=()=>{language=b.dataset.language;render();});
render();
async function copy(text) {
  try { await navigator.clipboard.writeText(text); }
  catch {
    const field=document.createElement("textarea");
    field.value=text;
    field.setAttribute("aria-label","Copy text");
    field.style="position:fixed;inset:20% 15%;width:70%;height:60%;z-index:20";
    const prev=document.activeElement;
    document.body.append(field); field.select();
    let copied=false;
    try { copied=document.execCommand("copy"); } catch { /* Keep the selection for manual copy. */ }
    if(!copied) {
      announce("Copy the selection. Press Escape to close.");
      field.onblur=()=>field.remove();
      field.onkeydown=e=>{ if(e.key==="Escape"){field.remove();prev.focus();} };
      return;
    }
    field.remove();
    prev.focus({preventScroll:true});
  }
  announce("Copied");
}
$("#copy-snippet").onclick=()=>copy($("#code").textContent);
const unitNames={px:"px",ms:"ms"};
Object.keys(tokens.tokens).forEach(k=>{
  const name=k==="ease"?"Easing":k==="alpha"?"Opacity":k[0].toUpperCase()+k.substring(1);
  $("#group").add(new Option(name,k));
});
let naming="css";
all("[data-naming]").forEach(b=>b.onclick=()=>{
  naming=b.dataset.naming;
  all("[data-naming]").forEach(option=>option.setAttribute("aria-pressed",option===b));
  drawTokens();
});
function drawTokens() {
  const category=$("#group").value, query=$("#token-query").value.trim().toLowerCase();
  $("#token-list").replaceChildren();
  const groups=category==="all" ? Object.keys(tokens.tokens) : [category];
  for(const group of groups) for(const [k,v] of Object.entries(tokens.tokens[group])) {
    const key=group+k[0].toUpperCase()+k.slice(1);
    const css="--fg-"+key.replace(/[A-Z]/g,c=>"-"+c.toLowerCase());
    const display=Array.isArray(v)?"cubic-bezier("+v.join(", ")+")":v+(unitNames[tokens.units[group]]||"");
    const alias="FG.Tokens."+key, variable="var("+css+")";
    const expression=naming==="css"?variable:alias;
    if(![group+"."+k,variable,alias,display].some(s=>s.toLowerCase().includes(query)))continue;
    const row=document.createElement("div");
    row.className="token";
    const sample=document.createElement("span");
    if(group==="color") sample.style.setProperty("--color",v);
    else if(group==="alpha") sample.style.setProperty("--color","rgba(203,182,250,"+v+")");
    else if(group==="radius") sample.style.setProperty("--curve",v+"px");
    else sample.textContent=group==="font"?"Aa":group==="ease"?"↗":v;
    const spec=document.createElement("span");
    const label=document.createElement("code");
    label.textContent=naming==="css"?css:alias;
    const value=document.createElement("small");
    value.textContent=group+"."+k+" · "+display;
    spec.append(label,value);
    const button=document.createElement("button");
    button.className="copy"; button.innerHTML='<svg aria-hidden="true"><use href="#copy"/></svg>';
    button.setAttribute("aria-label","Copy "+expression);
    button.title="Copy "+expression;
    button.onclick=()=>copy(expression);
    row.append(sample,spec,button);
    $("#token-list").append(row);
  }
  const count=$("#token-list").childElementCount;
  $("#token-count").textContent=count?count+(count===1?" token":" tokens"):"No matching tokens. Try another name, value or category.";
}
$("#group").onchange=drawTokens;
$("#token-query").oninput=drawTokens;
drawTokens();
function save(object,name) {
  const url=URL.createObjectURL(new Blob([JSON.stringify(object,null,2)+"\n"],{type:"application/json"}));
  const a=document.createElement("a"); a.href=url; a.download=name;
  document.body.append(a); a.click(); a.remove();
  setTimeout(()=>URL.revokeObjectURL(url),1000);
}
$("#palette").onclick=()=>save(activePalette,"fibly-"+studies[currentStudy].name.toLowerCase()+".json");
$("#json").onclick=()=>save(tokens,"tokens.json");

// Show actual layout measurements, including the half pixels of odd widths.
function bindLayout() {
  const stage=$("#layout-stage"), sizing=$("#layout-width"), preview=$("#layout-window");
  const grouping=$("#layout-panel"), actions=$("#layout-actions"), space=$("#spacing");
  let preferredWidth=Number(sizing.value);
  function showLayout() {
    if (!space.open) return;
    // clientWidth rounds up at fractional display scales. An integer step
    // must still fit inside the actual stage or CSS will shrink the preview.
    const max=Math.min(440,Math.floor(stage.getBoundingClientRect().width));
    if (!max) return;
    sizing.min=Math.min(260,max);
    sizing.max=max;
    sizing.value=Math.min(preferredWidth,max);
    sizing.setAttribute("aria-valuetext",sizing.value+" pixels");
    preview.style.width=sizing.value+"px";
    preview.toggleAttribute("data-guides",$("#layout-guides").checked);
    grouping.dir=$("#layout-rtl").checked?"rtl":"ltr";
    const box=node=>node.getBoundingClientRect();
    const outer=box(grouping), inner=box(actions);
    const [first,last]=[...actions.children].map(box);
    const num=n=>Math.round(n*100)/100;
    const pair=(a,b)=>num(a)+" + "+num(b)+" px";
    $("#layout-value").textContent=sizing.value+" px";
    $("#measure-panel").textContent=num(outer.width)+" px";
    $("#measure-content").textContent=num(inner.width)+" px";
    $("#measure-insets").textContent=pair(inner.left-outer.left,outer.right-inner.right);
    $("#measure-gap").textContent=num(inner.width-first.width-last.width)+" px";
    $("#measure-actions").textContent=pair(first.width,last.width);
  }
  space.ontoggle=showLayout;
  sizing.oninput=()=>{ preferredWidth=Number(sizing.value); showLayout(); };
  $("#layout-guides").onchange=$("#layout-rtl").onchange=showLayout;
  new ResizeObserver(showLayout).observe(stage);
  function setLevel(dim) {
    const level=dim?55:100;
    $("#layout-level").textContent=level+"%";
    const meter=$("#layout-panel progress");
    meter.value=level;
    meter.textContent=level+"%";
  }
  $("#layout-dim").onchange=e=>setLevel(e.target.checked);
  grouping.onsubmit=e=>{
    e.preventDefault();
    $("#layout-art").style.opacity=$("#layout-dim").checked?".55":"1";
    announce("Display preview updated");
  };
  grouping.onreset=()=>{
    setLevel(false);
    $("#layout-art").style.opacity="1";
    announce("Display preview reset");
  };
}
bindLayout();

// Exercise the same image-only material as the native field.
const lensStage = $("#lens-stage"), lensFace = $("#next-scene");
const lensImage = $("#glass-image"), lensArt = $("#lens-art");
let sceneNumber = 0;
function describeLens() {
  const painted=lensImage.hasAttribute("data-fg-painted");
  const solid=lensFace.closest("[data-fg-solid]") ||
    matchMedia("(forced-colors: active), (prefers-contrast: more), (prefers-reduced-transparency: reduce)").matches;
  $("#lens-finish").textContent=solid?"Solid":painted?"Image refraction":"Tint fallback";
  $("#lens-size").textContent=lensFace.offsetWidth+" × "+lensFace.offsetHeight+" px";
  $("#lens-radius").textContent=getComputedStyle(lensFace).borderTopLeftRadius.replace("px"," px");
  $("#lens-bend").textContent=painted && !solid ? "Up to "+tokens.tokens.size.lensBend+" px" : "Off";
  $("#lens-note").textContent=solid ? "A solid base keeps labels clear when transparency is reduced." :
    painted ? "Only the wallpaper bends. Text and icons stay sharp on their own layer." :
    "This browser is using a tinted backing. Image refraction needs WebGL 2 and an accessible image.";
}
function changeScene() {
  if(sceneNumber<studies.length) {
    paint(lensArt,sceneNumber);
    $("#lens-name").textContent=studies[sceneNumber].name;
  } else {
    const ctx=lensArt.getContext("2d");
    ctx.fillStyle="#071830";
    ctx.fillRect(0,0,lensArt.width,lensArt.height);
    ctx.save();
    ctx.transform(1,0,.5,1,0,0);
    for (let x=-600;x<1500;x+=205) {
      ctx.fillStyle="#fff9f7";
      ctx.fillRect(x,0,93,lensArt.height);
      ctx.fillStyle="#d75b87";
      ctx.fillRect(x+93,0,14,lensArt.height);
    }
    ctx.restore();
    $("#lens-name").textContent="Stripes";
  }
  kit.setPalette(lensStage,kit.sample(lensArt));
}
changeScene();
const lens = FiblyLens.bind(lensImage,lensArt);
function updateLens() { lens.refresh(); describeLens(); }
lensFace.onclick=()=>{
  sceneNumber=(sceneNumber+1)%(studies.length+1);
  changeScene();
  updateLens();
};
all("[data-material]").forEach(button=>button.onclick=()=>{
  for (const option of all("[data-material]")) option.setAttribute("aria-pressed",option===button);
  const mode=button.dataset.material;
  lensFace.toggleAttribute("data-fg-alert",mode==="alert");
  lensFace.toggleAttribute("data-fg-solid",mode==="solid");
  lensFace.querySelector("span").textContent=mode==="alert"?"Try another scene":"Next scene";
  updateLens();
});
new ResizeObserver(describeLens).observe(lensFace);
new MutationObserver(describeLens).observe(lensImage,{attributes:true,attributeFilter:["data-fg-painted"]});
new MutationObserver(describeLens).observe(document.body,{attributes:true,attributeFilter:["data-fg-solid"]});
describeLens();
