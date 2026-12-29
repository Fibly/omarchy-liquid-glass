// Omarchy loads bar widgets by looking in its six named sections. Store
// both popout lists in tray with a destination tag. Split them only while
// drawing or editing, so every control stays a normal registered widget.
var main = ["left","centerBegin","center","centerEnd","right"]
var sections = main.concat(["quick","tray"])
var order = ["left","quick","centerBegin","center","centerEnd","right","tray"]
var controls = ["Tailscale","StayAwake","Dnd","NightLight","Reminder","RemoteSession","ScreenRecording","PasswordlessLogin","PasswordlessSudo"]
var labels = {
    Tailscale: "Tailscale", StayAwake: "Stay awake", Dnd: "Do not disturb", NightLight: "Night light",
    Reminder: "Reminders", RemoteSession: "Remote session", ScreenRecording: "Screen recording",
    PasswordlessLogin: "Passwordless login", PasswordlessSudo: "Passwordless sudo",
    "fibly.menu":"Omarchy menu","fibly.indicators":"Controls popout","fibly.workspaces":"Workspaces",
    "fibly.media-preview":"Now playing","fibly.resources":"System resources","fibly.proton-pass":"Proton Pass",
    "fibly.sidecast":"Sidecast","omarchy.tray":"System tray","omarchy.power":"Battery",
    "omarchy.audio":"Volume","omarchy.keyboard-layout":"Keyboard layout","omarchy.elsewhen":"World clocks",
    "omarchy.monitor":"Display","omarchy.mv7plus":"Shure MV7+","omarchy.system-update":"System update",
    "omarchy.tailscale":"Tailscale panel","omarchy.media":"Media controls","omarchy.agents":"AI agents","omarchy.active-window":"Active window"
}
var names = {left:"Left", centerBegin:"Before center", center:"Center",centerEnd:"After center",right:"Right",quick:"Controls",tray:"Tray"}
function copy(x) { return JSON.parse(JSON.stringify(x)) }
function id(x) { return typeof x === "string" ? x : x && x.id || "" }
function control(x) {
    if (id(x) !== "fibly.indicators" || !x.single || !x.items || x.items.length!==1) return ""
    return id(x.items[0])
}
function token(x) { return control(x) || id(x) }
function host(x) {
    const t=token(x)
    return t==="fibly.indicators" ? "quick" : t==="omarchy.tray" ? "tray" : ""
}
function single(key) { return {id:"fibly.indicators", single:true, items:[key], alwaysShow:true} }
function heading(entry, catalog) {
    const t=token(entry)
    const name=catalog[t] && catalog[t].name
    return labels[t] || (name && name!==t ? name : t.replace(/^.*\./,"").replace(/[-_]/g," ")).replace(/^My /,"").replace(/^./,c=>c.toUpperCase())
}
function decode(raw) {
    const x=copy(raw || {})
    for (const k of main) if(!Array.isArray(x[k])) x[k]=[]
    const tray=x.tray || []
    x.tray=[]
    x.quick=[]
    for (const e of tray) {
        if (e && e.popout==="controls") {
            delete e.popout
            x.quick.push(e)
        } else x.tray.push(e)
    }
    return x
}
function encode(layout) {
    const x=copy(layout)
    x.tray=x.tray.concat(x.quick.map(e=>Object.assign({},typeof e==="string"?{id:e}:e,{popout:"controls"})))
    delete x.quick
    return x
}
function find(layout,key) {
    for (const k of sections) {
        const i=layout[k].findIndex(e=>token(e)===key)
        if (i>=0) return {region:k,index:i}
    }
    return null
}
function allowed(entry,k,catalog) {
    if (sections.indexOf(k)<0) return false
    if (catalog && k==="quick" && !catalog["fibly.indicators"]) return false
    if (catalog && k==="tray" && !catalog["omarchy.tray"]) return false
    if (host(entry) && main.indexOf(k)<0) return false
    return true
}
function record(store,entry,k,i) {
    store.unshift({entry:copy(entry),region:k,index:i})
    if (store.length>96) store.length=96
}
function remove(layout,store,k,i) {
    const list=layout[k]
    if (!list || i<0 || i>=list.length) return false
    const entry=list.splice(i,1)[0]
    const inside=host(entry)
    if (inside) {
        // Preserve child order when removing and restoring a whole group.
        const contents=layout[inside].splice(0)
        for (let j=contents.length-1;j>=0;--j) record(store,contents[j],inside,j)
        record(store,entry,k,i)
        store[0].members=contents.map(token)
    } else record(store,entry,k,i)
    return true
}
function insert(list,entry,i) {
    list.splice(i>=0 && i<=list.length ? i : list.length,0,entry)
}
// Adding a popout destination to a legacy string changes its JSON shape.
// Keep the history snapshot identical to what the shell will read back.
function inSection(entry,section) {
    return section==="quick" && typeof entry==="string" ? {id:entry} : entry
}
function ensure(layout,store,k) {
    if (k!=="quick" && k!=="tray") return
    const key=k==="quick"?"fibly.indicators":"omarchy.tray"
    if (find(layout,key)) return
    const i=store.findIndex(r=>token(r.entry)===key)
    const prev=i>=0 ? store.splice(i,1)[0] : null
    const target=prev && main.includes(prev.region)?prev.region:k==="quick"?"left":"right"
    insert(layout[target],prev ? prev.entry : k==="quick"?{id:key,modular:true}:{id:key},prev ? prev.index : -1)
}
function add(layout,store,item,k,index) {
    const at=item.saved
    const rec=at>=0 ? store[at] : null
    const entry=rec?rec.entry:item.entry
    if(!entry || !allowed(entry,k) || (at>=0 && (!rec || !equal(rec.entry,item.entry))))return false
    if(!item.repeatable && find(layout,token(entry)))return false
    if(rec)store.splice(at,1)
    ensure(layout,store,k)
    insert(layout[k],inSection(copy(entry),k),index)
    const inside=host(entry)
    if(inside && rec && rec.members) {
        for(const key of rec.members) {
            const j=store.findIndex(r=>r.region===inside && token(r.entry)===key)
            if (j>=0) layout[inside].push(store.splice(j,1)[0].entry)
        }
    }
    return true
}
function move(layout,store,k,i,to,index) {
    const list=layout[k],entry=list && list[i]
    if (!entry || !allowed(entry,to))return false
    list.splice(i,1)
    ensure(layout,store,to)
    insert(layout[to],inSection(entry,to),index)
    return true
}
function recommended(t) {
    if(controls.includes(t))return "quick"
    if(["fibly.menu","omarchy.clock","omarchy.elsewhen","omarchy.weather","fibly.indicators","omarchy.active-window"].includes(t))return "left"
    if(["fibly.workspaces","omarchy.workspaces"].includes(t))return "center"
    if(["omarchy.bluetooth","fibly.proton-pass","omarchy.monitor","fibly.sidecast"].includes(t))return "tray"
    return "right"
}
function catalogue(plugins,registry,store) {
    const items={}, saved=store.map(row=>id(row.entry))
    for (const p of plugins) {
        if (!(p.kinds || []).includes("bar-widget")) continue
        // listPlugins reports a local widget as disabled just because it
        // isn't on the bar. Keep installed, explicitly removed widgets
        // available across editor and shell restarts.
        if (!p.enabled && !p.id.startsWith("fibly.") && !saved.includes(p.id)) continue
        items[p.id]={name:p.name}
    }
    for (const k of Object.keys(registry)) {
        const meta=registry[k].metadata || {}
        items[k]={name:meta.displayName, defaults:meta.defaults, repeatable:meta.allowMultiple}
    }
    return items
}
function available(layout,store,catalog) {
    const choices=[], seen=Object.create(null)
    function candidate(e,saved,region,index) {
        const key=token(e)
        const meta=catalog[id(e)]
        const canRepeat=key==="omarchy.spacer" || !!(meta && meta.repeatable && id(e)!=="fibly.indicators" && !host(e))
        if(!key || (seen[key] && (!canRepeat || saved<0)) || (!canRepeat && find(layout,key)))return
        if(!meta && !e.exec && !e.source && !e.type)return
        seen[key]=true
        if (!allowed(e,region,catalog)) { region="right"; index=-1 }
        choices.push({key,entry:e,saved,region,index,repeatable:canRepeat,title:heading(e,catalog)})
    }
    store.forEach((v,i)=>candidate(v.entry,i,v.region,v.index))
    for(const key of controls)candidate(single(key),-1,"quick",-1)
    for(const key of Object.keys(catalog).sort()) {
        if(["omarchy.indicators","omarchy.workspaces","omarchy.menu"].includes(key) &&
           catalog[key.replace(/^omarchy\./,"fibly.")])continue
        const e=Object.assign({},catalog[key].defaults||{},{id:key})
        if(key==="fibly.indicators") e.modular=true
        candidate(e,-1,recommended(key),-1)
    }
    return choices
}
if(typeof module!=="undefined")module.exports={decode,encode,move,remove,add,find,available,catalogue,heading,token,host,allowed,sections,controls,single,record,equal}

// The shell may reorder JSON keys when it saves. Reject stale undo snapshots
// without treating a harmless key reorder as an intervening layout edit.
function equal(a,b) {
    if (a===b) return true
    if (!a || !b || typeof a!=="object" || typeof b!=="object" || Array.isArray(a)!==Array.isArray(b)) return false
    const keys=Object.keys(a)
    return keys.length===Object.keys(b).length && keys.every(k=>Object.prototype.hasOwnProperty.call(b,k) && equal(a[k],b[k]))
}
