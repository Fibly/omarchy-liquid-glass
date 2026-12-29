import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick 6.11
import QtQuick.Effects
import QtQuick.Layouts
import QtQml.Models
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "BarModel.js" as BarModel
import "LayoutKit.js" as Kit
import "widgets" as GlassWidgets
import "clock" as GlassClock

Item {
  id: root

  // The omarchy-shell host injects omarchyPath from OMARCHY_PATH.
  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  // Injected by the host shell so bar slots can resolve enabled widgets.
  property var barWidgetRegistry: fallbackBarWidgetRegistry
  // Read-only registry view for third-party full bars; the built-in bar does
  // not otherwise need it, but declaring it keeps clone construction atomic.
  property var pluginRegistry: null
  // Injected by the host shell every time shell.json is reloaded. Holds the
  // `bar:` subtree: position, background, layout. The host owns file IO;
  // the bar just renders whatever it's handed. The bar font follows the
  // OS-level fontconfig monospace binding — it is not stored in shell.json.
  property var barConfig: ({})
  // Injected by the host shell. Used for shell-wide actions such as opening
  // settings and persisting inline widget state.
  property var shell: null
  // Manifest for the active bar option. Present for custom bars and useful for
  // diagnostics; the built-in bar does not otherwise need it.
  property var manifest: null
  QtObject {
    id: fallbackBarWidgetRegistry
    property var widgets: ({})
    property int revision: 0
    function metadataFor(id) { return null }
  }
  // Mirrors the on-disk `bar-off` flag so the user can hide the bar without
  // killing the entire shell. Hidden panels stay mapped but park off-screen
  // without an exclusion zone; updated by the FileView watcher further down.
  property bool barHidden: false
  readonly property bool sessionLocked: !!(root.shell && root.shell.sessionLocked)
  property string home: Quickshell.env("HOME")
  property string stateHome: home + "/.local/state"
  property string omarchyConfigDir: home + "/.config/omarchy"
  property var fallbackBarConfig: ({
    position: "top",
    background: "none",
    layout: { left: [], centerBegin: [], center: [], centerEnd: [], right: [] }
  })
  property var layoutConfig: fallbackBarConfig.layout
  property bool requestedTransparent: false
  property bool useTransparentForeground: false
  property bool transparent: false
  // A soft edge gradient behind a clear bar when the wallpaper strip cannot
  // hold readable contrast on its own, matching the dock's mist.
  property bool barMist: false
  // The shell has just started. A bar going clear at runtime keeps its
  // background until its text color is known, but at startup there is no bar
  // on screen to keep: holding the background there shows a solid bar for the
  // second the color takes, then drops it. So a starting bar goes clear at
  // once, in the theme's text color until its own arrives.
  property bool starting: true
  // A see-through bar that Hyprland blurs behind (the bar-glassy toggle), so
  // its theme background stays faintly. A transparent bar wins over it.
  property bool glassy: false
  // The look the blur behind the bar was last synced for. A background set by
  // editing shell.json skips the CLI, so the bar syncs Hyprland's blur itself.
  property string glassSyncedLook: ""
  property int barConfigSerial: 0
  property string position: "top"
  // Resolves through fontconfig at paint time (Style.font.family defaults
  // to "monospace"), so changing the system font (via `omarchy-font-set`)
  // updates the bar without a reload.
  property string fontFamily: frosted ? "Adwaita Sans" : Style.font.family
  // Bound to the central Color singleton so the bar tracks shell.toml's
  // [bar] section. Property names kept for the rest of this file's bindings.
  property color themeForeground: Commons.Color.bar.text
  property color themeContrastForeground: Commons.Color.background
  property color transparentForeground: Commons.Color.bar.text
  property color foreground: themeForeground
  // While the Quake console is down, a clear or glassy bar fills in with the
  // theme background so it reads as the top of the console panel rather than a
  // strip of dimmed wallpaper, and its text goes back to the theme color. Every
  // screen's bar fills: the text color is one for the whole bar, like the
  // wallpaper-contrast color it replaces, so a screen left clear would show
  // theme text over its wallpaper.
  //
  // The monitor the console is open on, from Hyprland's activespecial events,
  // which land the moment it starts to slide. Moving it between screens can
  // report the open before the close, so a close only counts for its monitor.
  property string consoleMonitor: ""
  readonly property bool consoleShown: consoleMonitor !== ""

  function noteSpecial(workspace, monitorName) {
    if (workspace === "special:qconsole") consoleMonitor = monitorName
    else if (monitorName === consoleMonitor) consoleMonitor = ""
  }

  // 0 with the console up, 1 with it down, on the console's own slide timing
  // (qconsole.lua: specialWorkspaceIn speed 3, Out speed 2, easeOutQuint, which
  // Style.easeOut matches). The fill and the text both follow it, with the
  // bar's and every label's own color fades held off meanwhile: stacked, those
  // chase each other and leave text trailing well behind the icons.
  property real consoleBlend: consoleShown ? 1 : 0
  Behavior on consoleBlend {
    NumberAnimation {
      id: consoleBlendAnimation
      duration: Style.duration(root.consoleShown ? 300 : 200)
      easing.type: Easing.Bezier
      easing.bezierCurve: Style.easeOut
    }
  }
  // A binding, so it is already true when the console flips, before any color
  // moves.
  readonly property bool consoleFading: consoleBlendAnimation.running || consoleBlend !== (consoleShown ? 1 : 0)

  // Alpha is mixed too, so translucent theme text stays translucent.
  property color barForeground: useTransparentForeground ? Util.mix(transparentForeground, themeForeground, consoleBlend) : themeForeground
  property bool foregroundAnimationWanted: true
  readonly property bool foregroundAnimationEnabled: foregroundAnimationWanted && !consoleFading
  property color background: Commons.Color.bar.background
  readonly property color glassBackground: Qt.rgba(background.r, background.g, background.b, Math.min(background.a, 0.35))
  property color urgent: Commons.Color.bar.active

  // A theme change cross-fades the bar's colors. Cycling the background
  // between opaque, glassy and clear jumps, text color included.
  //
  // Everything on the bar that changes color with the theme or the wallpaper
  // moves on this one fade: text, icons, fill and mist. Widgets take
  // barForeground as it comes and add no fade of their own to it, which
  // would chase this one and trail behind.
  readonly property int colorFadeDuration: Style.duration(250)
  readonly property int colorFadeEasing: Easing.OutCubic
  Behavior on barForeground { enabled: root.foregroundAnimationEnabled; ColorAnimation { duration: root.colorFadeDuration; easing.type: root.colorFadeEasing } }
  Behavior on background { ColorAnimation { duration: root.colorFadeDuration; easing.type: root.colorFadeEasing } }
  Behavior on urgent { ColorAnimation { duration: root.colorFadeDuration; easing.type: root.colorFadeEasing } }
  property var tooltipTarget: null
  property var pendingTooltipTarget: null
  property string tooltipText: ""
  property string pendingTooltipText: ""
  property bool tooltipShown: false
  property int tooltipRequest: 0
  property var activePopout: null
  // Where the open panel's card stands, and in which section of the bar, so
  // a panel taking over in the same section can start its card from there.
  property var popoutCard: null
  property var glassOwner: null
  // Keep a panel's optical bounds in step with KeyboardPanel's handoff.
  // PopupCard windows already have their own bounds and never publish here.
  GlassPlate {
    id: panelLens
    readonly property var owner: root.activePopout
    readonly property var box: root.popoutCard
    readonly property bool attached: !!owner && root.glassOwner === owner && !!box && !box.fitted && !root.sessionLocked
    screen: box ? Quickshell.screens.find(s => s.name === box.screen) || null : null
    // The host's card lives through its close fade. Do the same here, so
    // rapid switches reuse the mapped lens instead of flashing two windows.
    present: !box?.fitted && (attached || reveal > 0) && !root.sessionLocked && Commons.Color.popups.background.a < .999
    property rect origin: Qt.rect(0,0,0,0)
    property real progress: 1
    // Only Omarchy panels drawn on a full-screen surface need a separate
    // backdrop. The calendar, media and cast panels own their glass.
    property real reveal: attached ? 1 : 0
    Behavior on reveal {
      enabled: !panelLens.box?.fitted
      id: lensAnimation
      NumberAnimation { duration: Style.duration(lensAnimation.targetValue > 0 ? 180 : 120)
        easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
    }
    function moveFrom(rect) {
      origin = Qt.rect(rect.x,rect.y,rect.width,rect.height)
      morph.restart()
    }
    function mix(a,b) { return a+(b-a)*progress }
    // A panel scales around the edge nearest its button, not its center.
    // Keep the layer fixed and draw the fade and contraction inside it.
    readonly property real inset: .03*(1-reveal)
    viewport: box ? Qt.rect(mix(origin.x,box.x),mix(origin.y,box.y),
                           mix(origin.width,box.width),mix(origin.height,box.height)) : Qt.rect(0,0,0,0)
    geometry: Qt.rect(viewport.x + inset * (box ? box.pivotX : 0),viewport.y + inset * (box ? box.pivotY : 0),
                      viewport.width*(1-inset),viewport.height*(1-inset))
    curve: Style.cornerRadius
    tint: root.glassGlow
    reflected: root.glassReflection
    focal: .23 + .54*(1-reveal)
    strength: reveal
    shade: .255
    NumberAnimation {
      id: morph; target: panelLens; property: "progress"
      from: 0; to: 1; duration: Style.duration(220)
      easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut
    }
  }

  // The section a panel's widget sits in, the center's pieces counted as one,
  // as keyboard switching between panels counts them.
  function popoutSectionOf(owner) {
    for (var i = 0; i < moduleSlots.length; i++) {
      var slot = moduleSlots[i]
      if (slot && slot.activeItem === owner) return BarModel.navigationRegions(slot.region).join(" ")
    }
    return ""
  }

  // Accept the published dimensions. Share the exact bounds of fitted surfaces.
  function notePopoutCard(card) {
    var prior = popoutCard
    var switched = glassOwner !== activePopout && !!glassOwner
    if (switched && prior && card && !hasGlassCard(activePopout) && prior.screen === card.screen && prior.section === popoutSectionOf(activePopout))
      panelLens.moveFrom(prior)
    let px = card ? card.width/2 : 0
    let py = card ? card.height/2 : 0
    if (card) {
      for (const slot of moduleSlots) {
        if (!slot || slot.activeItem !== activePopout) continue
        const middle = slot.mapToItem(null, slot.width/2, slot.height/2)
        px = Math.max(0, Math.min(card.width, middle.x - card.x))
        py = Math.max(0, Math.min(card.height, middle.y - card.y))
        break
      }
      if (position === "top" || position === "bottom") py = position === "top" ? 0 : card.height
      else px = position === "left" ? 0 : card.width
    }
    glassOwner = activePopout
    popoutCard = card ? { fitted: hasGlassCard(activePopout), screen: String(card.screen || ""), pivotX: px, pivotY: py, section: popoutSectionOf(activePopout),
                          x: Number(card.x) || 0, y: Number(card.y) || 0,
                          width: Number(card.width) || 0, height: Number(card.height) || 0 } : null
  }

  // The last card, copied, for a panel taking over in the same section: one
  // switching across the bar opens fresh instead of flying the card over it.
  function popoutCardFor(owner) {
    var card = popoutCard
    if (!card || !card.section || card.section !== popoutSectionOf(owner)) return null
    return { screen: card.screen, x: card.x, y: card.y, width: card.width, height: card.height }
  }
  // A widget is being dragged that could go into the tray section, so the
  // tray's drawer opens to show where.
  readonly property bool traySectionDragActive: !!barDragSource && !barDragSource.hostsTraySection
  // An open panel from a widget in the tray section keeps the tray's drawer
  // open, so the panel's widget stays on screen under it.
  readonly property bool traySectionPopoutOpen: {
    var owner = activePopout
    if (!owner) return false
    for (var i = 0; i < moduleSlots.length; i++) {
      var slot = moduleSlots[i]
      if (slot && slot.activeItem === owner) return slot.region === "tray"
    }
    return false
  }
  property var barDragSource: null
  // Where the dragged widget would land: { slot, after } beside a widget, or
  // { region, after } at an end of a section (see BarModel.centerDropTarget
  // and BarModel.traySectionDropTarget).
  property var barDragTarget: null
  readonly property string barDragRegion: barDragTarget ? (barDragTarget.slot ? barDragTarget.slot.region : barDragTarget.region) : ""
  // Where room is open for the dragged widget (BarModel.dropRoom), and that
  // room's length along the bar.
  property var barDragRoom: null
  property real barDragExtent: 0
  // The room as the dragged widget's ghost draws it: its length along the
  // bar, and across it the widget's own size, as its spacers have.
  readonly property real barDragGhostWidth: vertical ? (barDragSource ? barDragSource.widgetWidth : 0) : barDragExtent
  readonly property real barDragGhostHeight: vertical ? barDragExtent : (barDragSource ? barDragSource.widgetHeight : 0)
  // How much of the room each place holds, keyed "region:index"
  // (BarModel.fadeShares), and so its length there in whole pixels
  // (BarModel.roomLengths). The places holding some of it, as one string,
  // change only as a place opens or closes, so a section's rows aren't worked
  // out again on every frame of a move. The dragged widget's own place is
  // `barDragHome`, where it keeps its room in its slot.
  property var barDragShares: ({})
  readonly property var barDragLengths: BarModel.roomLengths(barDragExtent, barDragShares)
  readonly property string barDragPlaces: Object.keys(barDragShares).filter(function(place) { return barDragShares[place] > 0 }).sort().join(",")
  property string barDragHome: ""
  // The keys each section showed as the drag started (layoutWidgets). They
  // hold while no widget moves about.
  property string barDragKeys: ""
  // The spacers a drag has put in the sections, where a released widget can
  // land (DragSpacer).
  property var dragSpacers: []
  // A released widget's ghost gliding from the pointer to where it lands
  // (settleBarDrag), and how far along it is.
  property var barSettle: null
  property real barSettleProgress: 0
  property var barDragWindow: null
  property var barDragScreen: null
  property url barDragImageUrl: ""
  property real barDragSceneX: 0
  property real barDragSceneY: 0
  property real barDragScreenX: 0
  property real barDragScreenY: 0
  property real barDragOffsetX: 0
  property real barDragOffsetY: 0
  // True once the drag has pulled far enough off the bar that letting go
  // removes the widget instead of moving it. Its room closes meanwhile, as
  // though it were gone already (fadeDragRoom).
  property bool barDragRemoveArmed: false
  // Pulling a widget this far past the bar arms its removal. Generous enough
  // that overshooting a drop keeps reading as a move.
  readonly property real barDragRemoveDistance: Style.spaceReal(48)
  // A widget let go of past that, until its entry is written out of the
  // layout once its poof has played: { key, region, id }.
  property var barRemoval: null
  // The poof a removed widget vanishes in, while it plays: { screen, x, y,
  // width, height, image, seed }, the ghost as it was let go (its center,
  // size and picture) and a seed that lays each poof out a little
  // differently.
  property var barPoof: null
  property bool barMoveActive: false
  property string barMoveCandidate: ""
  property var barMoveWindow: null
  property var barMoveScreen: null
  // This bar receives Omarchy's narrow indicator proxies. Entry widgets
  // have a different shell surface, so keep the supported actions here.
  QtObject {
    id: statusActions
    readonly property var idle: root.shell?.firstPartyServiceFor("omarchy.idle") || null
    readonly property var night: root.shell?.firstPartyServiceFor("omarchy.nightlight") || null
    readonly property var quiet: root.shell?.firstPartyServiceFor("omarchy.notifications") || null
    readonly property var remote: root.shell?.firstPartyServiceFor("omarchy.remote-session") || null
  }
  Component { id: glassPopup; GlassClock.GlassPanel { bar: null; anchorItem: null } }
  function hasGlassCard(owner) {
    if (owner && ("isLayoutDrawer" in owner || "isGlassTray" in owner)) return true
    return !!owner && ["omarchy.clock","omarchy.power","omarchy.audio","fibly.sidecast","fibly.media-preview","fibly.resources"].includes(owner.moduleName)
        && "glassPanel" in owner && !!owner.glassPanel
  }
  Component { id: glassClock; GlassClock.ClockWidget {} }
  Component { id: glassQuick; GlassWidgets.QuickDrawer {} }
  Component { id: glassAudio; GlassWidgets.Audio {} }
  Component { id: glassPower; GlassWidgets.Power {} }
  Component { id: glassTray; GlassWidgets.Tray {} }
  property var clickTargets: []
  Instantiator {
    model: ScriptModel { values: root.clickTargets }
    delegate: GlassSymbol {
      required property var modelData
      control: modelData
      enabledStyle: root.frosted
      tintDuration: Style.duration(125)
      accent: root.glassAccent
      rim: root.glassRim
    }
  }
  // Every widget's place on every bar surface (ModuleSlot), and every widget
  // itself (WidgetHost), which its slot borrows from its surface's pool.
  property var moduleSlots: []
  property var widgetHosts: []
  property var centerBoxes: []
  property var pluginBarApis: ({})
  // target -> { target, pluginId, clickTarget, popout }. Keyed by object so a
  // registration edits one entry in place instead of copying and rescanning an
  // array in QML; Qt's Map still finds a key by a native linear scan.
  readonly property var pluginObjectOwners: new Map()
  // Unregistering the last widget also changes the host and click lists.
  // Once the bar starts retiring, no new callbacks may use its QML context.
  property bool retiring: false
  property bool pluginBarApiSyncQueued: false

  Component {
    id: pluginBarApiComponent
    PluginBarApi { }
  }

  function customize(anchor) {
    if (sessionLocked || barHidden || barDragSource) return
    const surface = anchor ? targetWindow(anchor) : null
    const list = panels.instances
    const win = list.find(w => surface && sameWindow(w,surface)) || list.find(w => w.screen.name === focusedScreenName()) || list[0]
    if (win) { clearTooltip(); win.showLayout() }
  }
  ShellIpc {
    target: "glassbar"
    function customize(): string { root.customize(null); return "ok" }
  }

  function publicLayoutConfig() {
    return JSON.parse(JSON.stringify(root.layoutConfig || {}))
  }

  function bindPluginBarApi(api) {
    if (!api) return
    api.foreground = Qt.binding(function() { return root.foreground })
    api.barForeground = Qt.binding(function() { return root.barForeground })
    api.background = Qt.binding(function() { return root.background })
    api.urgent = Qt.binding(function() { return root.urgent })
    api.fontFamily = Qt.binding(function() { return root.fontFamily })
    api.position = Qt.binding(function() { return root.position })
    api.vertical = Qt.binding(function() { return root.vertical })
    api.barHidden = Qt.binding(function() { return root.barHidden })
    api.sessionLocked = Qt.binding(function() { return root.sessionLocked })
    api.barSize = Qt.binding(function() { return root.barSize })
    api.transparent = Qt.binding(function() { return root.transparent })
    api.foregroundAnimationEnabled = Qt.binding(function() { return root.foregroundAnimationEnabled })
    api.traySectionDragActive = Qt.binding(function() { return root.traySectionDragActive })
    api.traySectionPopoutOpen = Qt.binding(function() { return root.traySectionPopoutOpen })
    root.syncPluginBarApiObjects(api)
  }

  // Each api keeps its own detached copy of the layout. A flush serialises
  // the layout once and passes the string in so it is not re-serialised for
  // every plugin.
  function syncPluginBarApiObjects(api, layoutSnapshot) {
    if (!api) return
    api.activePopout = root.pluginOwnsBarObject(api.pluginId, root.activePopout)
      ? root.activePopout : (root.activePopout ? api.foreignPopoutMarker : null)
    api.clickTargets = root.pluginClickTargets(api.pluginId)
    api.layoutConfig = layoutSnapshot !== undefined
      ? JSON.parse(layoutSnapshot) : root.publicLayoutConfig()
  }

  function pluginObjectRecord(target) {
    return target ? (pluginObjectOwners.get(target) || null) : null
  }

  function markPluginObject(pluginId, target, role) {
    var key = String(pluginId || "")
    if (!key || !target) return false
    var record = root.pluginObjectRecord(target)
    if (record && record.pluginId !== key) return false
    if (!record) {
      record = { target: target, pluginId: key, clickTarget: false, popout: false }
      pluginObjectOwners.set(target, record)
    }
    record[role] = true
    return true
  }

  function unmarkPluginObject(pluginId, target, role) {
    var key = String(pluginId || "")
    var record = root.pluginObjectRecord(target)
    if (!record || record.pluginId !== key) return
    record[role] = false
    if (!record.clickTarget && !record.popout) pluginObjectOwners.delete(target)
  }

  function pluginOwnsBarObject(pluginId, target) {
    var record = target ? root.pluginObjectRecord(target) : null
    return !!record && record.pluginId === String(pluginId || "")
  }

  function pluginClickTargets(pluginId) {
    var out = []
    for (var i = 0; i < root.clickTargets.length; i++) {
      var target = root.clickTargets[i]
      if (root.pluginOwnsBarObject(pluginId, target)) out.push(target)
    }
    return out
  }

  // Every click target registration, popout change and layout change used to
  // resync every plugin api synchronously. Startup alone is hundreds of
  // registrations, each walking every api and every target, so coalesce them
  // into one resync per event-loop turn (as onWidgetHostsChanged already does
  // for prunePluginBarApis). bindPluginBarApi still syncs a brand-new api
  // directly so a widget never sees an empty api on its first read.
  function schedulePluginBarApiSync() {
    if (retiring || pluginBarApiSyncQueued) return
    pluginBarApiSyncQueued = true
    Qt.callLater(root.syncAllPluginBarApiObjects)
  }

  function syncAllPluginBarApiObjects() {
    if (!root || typeof root.syncPluginBarApiObjects !== "function") return
    pluginBarApiSyncQueued = false
    var layoutSnapshot = JSON.stringify(root.layoutConfig || {})
    for (var id in pluginBarApis) {
      var api = pluginBarApis[id]
      if (api) root.syncPluginBarApiObjects(api, layoutSnapshot)
    }
  }

  function registerPluginClickTarget(pluginId, target) {
    if (!root.markPluginObject(pluginId, target, "clickTarget")) return
    root.registerClickTarget(target)
  }

  function unregisterPluginClickTarget(pluginId, target) {
    if (!root.pluginOwnsBarObject(pluginId, target)) return
    root.unregisterClickTarget(target)
    root.unmarkPluginObject(pluginId, target, "clickTarget")
  }

  // A plugin may read api.activePopout right after asking for its popout, so
  // its own api is brought up to date inline; everyone else waits for the
  // coalesced resync.
  function requestPluginPopout(pluginId, owner) {
    if (!root.markPluginObject(pluginId, owner, "popout")) return
    root.requestPopout(owner)
    root.syncPluginBarApiObjects(pluginBarApis[String(pluginId || "")])
  }

  function releasePluginPopout(pluginId, owner) {
    if (!root.pluginOwnsBarObject(pluginId, owner)) return
    root.releasePopout(owner)
    root.unmarkPluginObject(pluginId, owner, "popout")
    root.syncPluginBarApiObjects(pluginBarApis[String(pluginId || "")])
  }

  function pluginBarApiFor(pluginId, moduleName, registered) {
    var key = String(pluginId || "")
    if (!key) return null

    var pluginShell = null
    if (registered && root.shell && typeof root.shell.pluginShellForId === "function") {
      // Only the trusted built-in bar receives ShellRoot and can request a
      // service-capable facade for the widget it is instantiating.
      pluginShell = root.shell.pluginShellForId(moduleName)
    } else if (root.shell && typeof root.shell.pluginShellForBarEntry === "function") {
      // Replacement bars receive a service-less entry facade. Giving an
      // untrusted bar a generic facade factory would let it retrieve another
      // third-party plugin's live service object.
      pluginShell = root.shell.pluginShellForBarEntry(key, moduleName)
    }

    if (pluginBarApis[key]) {
      pluginBarApis[key].shell = pluginShell
      return pluginBarApis[key]
    }

    var api = pluginBarApiComponent.createObject(null, {
      pluginId: key,
      moduleName: String(moduleName || ""),
      shell: pluginShell,
      _showTooltip: function(target, text) { root.showTooltip(target, text) },
      _hideTooltip: function(target) { root.hideTooltip(target) },
      _registerClickTarget: function(target) { root.registerPluginClickTarget(key, target) },
      _unregisterClickTarget: function(target) { root.unregisterPluginClickTarget(key, target) },
      _requestPopout: function(owner) { root.requestPluginPopout(key, owner) },
      _releasePopout: function(owner) { root.releasePluginPopout(key, owner) },
      _switchPanelFrom: function(owner, direction) { return root.switchPanelFrom(owner, direction) },
      _notePopoutCard: function(card) { root.notePopoutCard(card) },
      _popoutCardFor: function(owner) { return root.popoutCardFor(owner) },
      _targetBelongsToWindow: function(target, window) { return root.targetBelongsToWindow(target, window) },
      _moduleWidgets: function(requestedId) {
        return String(requestedId || "") === String(moduleName || "")
          ? root.moduleWidgets(moduleName) : []
      },
      _run: function(command) { root.run(command) }
    })
    if (!api) return null
    root.bindPluginBarApi(api)

    var next = ({})
    for (var id in pluginBarApis) next[id] = pluginBarApis[id]
    next[key] = api
    pluginBarApis = next
    return api
  }

  function pluginBarApiUsed(pluginId) {
    for (var i = 0; i < widgetHosts.length; i++) {
      var host = widgetHosts[i]
      if (host && host.pluginApiId === pluginId) return true
    }
    return false
  }

  function releasePluginObjects(pluginId) {
    var owned = Array.from(pluginObjectOwners.values())
    for (var i = 0; i < owned.length; i++) {
      var record = owned[i]
      if (!record || record.pluginId !== pluginId) continue
      if (record.clickTarget) root.unregisterClickTarget(record.target)
      if (record.popout && root.activePopout === record.target) root.releasePopout(record.target)
      pluginObjectOwners.delete(record.target)
    }
  }

  function prunePluginBarApis() {
    if (!root || typeof root.pluginBarApiUsed !== "function") return
    var next = ({})
    for (var id in pluginBarApis) {
      var api = pluginBarApis[id]
      if (root.pluginBarApiUsed(id)) {
        next[id] = api
        continue
      }
      root.releasePluginObjects(id)
      if (api && typeof api.destroy === "function") api.destroy()
    }
    pluginBarApis = next
  }

  onActivePopoutChanged: {
    schedulePluginBarApiSync()
    if (!retiring && !activePopout) Qt.callLater(function() { if (!root.activePopout) root.glassOwner = null })
  }
  onClickTargetsChanged: schedulePluginBarApiSync()
  onLayoutConfigChanged: schedulePluginBarApiSync()
  // A layout written from elsewhere that moves widgets about mid-drag leaves
  // the drag's room in the wrong places, so the drag lets go and the layout
  // stands as written. A widget whose settings change keeps its key
  // (BarModel.layoutWidgets), so that alone leaves the drag be. Later, since
  // the change is still reaching the sections' models.
  onLayoutWidgetsChanged: if (barDragSource && JSON.stringify(layoutWidgets.sections) !== barDragKeys) Qt.callLater(clearBarDrag)
  onWidgetHostsChanged: if (!retiring) Qt.callLater(prunePluginBarApis)

  Component.onDestruction: {
    retiring = true
    // MouseArea.onExited may run after the QML context has been retired.
    // Retire direct hover handlers and the callbacks registered by plugins
    // while the bar facade is still alive. Setting bar mutates clickTargets.
    for (const button of clickTargets.slice()) {
      if (!(button instanceof WidgetButton)) continue
      if (button.bar instanceof PluginBarApi || button.bar === root)
        button.bar = null
    }
    for (var id in pluginBarApis) {
      root.releasePluginObjects(id)
      if (pluginBarApis[id] && typeof pluginBarApis[id].destroy === "function")
        pluginBarApis[id].destroy()
    }
    pluginBarApis = ({})
  }

  function registerClickTarget(target) {
    if (!target || clickTargets.indexOf(target) !== -1) return
    var next = clickTargets.slice()
    next.push(target)
    clickTargets = next
  }

  function unregisterClickTarget(target) {
    var next = clickTargets.filter(function(item) { return item !== target })
    clickTargets = next
  }

  function registerModuleSlot(slot) {
    if (!slot || moduleSlots.indexOf(slot) !== -1) return
    var next = moduleSlots.slice()
    next.push(slot)
    moduleSlots = next
  }

  function unregisterModuleSlot(slot) {
    var next = moduleSlots.filter(function(item) { return item !== slot })
    moduleSlots = next
  }

  function registerWidgetHost(host) {
    if (!host || widgetHosts.indexOf(host) !== -1) return
    widgetHosts = widgetHosts.concat([host])
  }

  function unregisterWidgetHost(host) {
    widgetHosts = widgetHosts.filter(function(item) { return item !== host })
  }

  function registerCenterBox(box) {
    if (!box || centerBoxes.indexOf(box) !== -1) return
    centerBoxes = centerBoxes.concat([box])
  }

  function unregisterCenterBox(box) {
    centerBoxes = centerBoxes.filter(function(item) { return item !== box })
  }

  // The center box drawn on a bar surface. Each surface declares one in the
  // middle of the bar and one beside the right section, and draws one of them.
  function centerBoxFor(window) {
    for (var i = 0; i < centerBoxes.length; i++) {
      var box = centerBoxes[i]
      if (box && box.active && root.sameWindow(box.window, window)) return box
    }
    return null
  }

  // Where a drop lands in the box, in scene coordinates. During a drag it
  // takes in any room the box has opened for the dragged widget, so a drop
  // that lands in the box keeps landing there until the pointer leaves that
  // room, and it reaches the bar's thickness at least, so an empty box,
  // which takes no room, can still be hit.
  function centerBoxDropRect(box) {
    if (!box) return null
    try {
      var rect = box.mapToItem(null, 0, 0, box.width, box.height)
      return BarModel.centerDropZone(rect, box.crossSize, root.vertical)
    } catch (e) {
      return null
    }
  }

  function debugBarGeometry() {
    var out = []
    for (var i = 0; i < moduleSlots.length; i++) {
      var slot = moduleSlots[i]
      if (!slot || !slot.activeItem) continue
      var point = { x: slot.x, y: slot.y, width: slot.width, height: slot.height }
      try {
        point = slot.mapToItem(null, 0, 0, slot.width, slot.height)
      } catch (e) {
      }
      out.push({
        id: slot.moduleName,
        section: slot.region,
        x: Math.round(point.x),
        y: Math.round(point.y),
        width: Math.round(point.width),
        height: Math.round(point.height),
        visible: slot.visible === true && slot.width > 0 && slot.height > 0,
        itemVisible: slot.activeItem.visible === true,
        itemWidth: Math.round(slot.activeItem.implicitWidth || 0),
        itemHeight: Math.round(slot.activeItem.implicitHeight || 0)
      })
    }
    return out
  }

  function targetWindow(target) {
    return target && target.QsWindow ? target.QsWindow.window : null
  }

  function targetBelongsToWindow(target, window) {
    return !!target && !!window && targetWindow(target) === window
  }

  function slotWindow(slot) {
    if (!slot) return null
    return targetWindow(slot.activeItem) || targetWindow(slot)
  }

  function sameScreen(left, right) {
    if (!left || !right) return false
    if (left === right) return true
    return !!left.name && !!right.name && left.name === right.name
  }

  function sameWindow(left, right) {
    if (!left || !right) return false
    if (left === right) return true
    return sameScreen(left.screen, right.screen)
  }

  function targetTooltipHovered(target) {
    return !!target && target.visible !== false && target.opacity !== 0 && target.tooltipHovered === true
  }

  function clearTooltip() {
    tooltipTimer.stop()
    if (tooltipShown) tooltipWarmTimer.restart()
    pendingTooltipTarget = null
    pendingTooltipText = ""
    tooltipTarget = null
    tooltipText = ""
    tooltipShown = false
  }

  function clearBarDrag() {
    barDragSource = null
    barDragWindow = null
    barDragScreen = null
    barDragImageUrl = ""
    barDragTarget = null
    barDragRoom = null
    barDragExtent = 0
    barDragKeys = ""
    barDragRemoveArmed = false
    barDragRegrab.stop()
    barSettle = null
    barSettleAnimation.stop()
    // The room closes at once: a drop now fills it, and anything else is
    // already back in place.
    barDragShares = {}
    barDragHome = ""
    roomFader.stop()
    barDragSceneX = 0
    barDragSceneY = 0
    barDragScreenX = 0
    barDragScreenY = 0
    barDragOffsetX = 0
    barDragOffsetY = 0
  }

  function windowScreenPoint(scenePoint, window) {
    var x = scenePoint ? scenePoint.x : 0
    var y = scenePoint ? scenePoint.y : 0
    if (!window || !window.screen) return { x: x, y: y }

    if (root.position === "bottom")
      y += Math.max(0, window.screen.height - window.height)
    else if (root.position === "right")
      x += Math.max(0, window.screen.width - window.width)

    return { x: x, y: y }
  }

  function barDragScreenPoint(scenePoint) {
    return windowScreenPoint(scenePoint, barDragWindow)
  }

  // Split the screen along its diagonals (in normalized space, so widescreens
  // don't bias toward left/right): whichever triangle holds the cursor names
  // the candidate edge.
  function nearestScreenEdge(point, screen) {
    var nx = screen.width > 0 ? Util.clamp(point.x / screen.width, 0, 1) : 0.5
    var ny = screen.height > 0 ? Util.clamp(point.y / screen.height, 0, 1) : 0.5

    var edge = "top"
    var best = ny
    if (1 - ny < best) { edge = "bottom"; best = 1 - ny }
    if (nx < best) { edge = "left"; best = nx }
    if (1 - nx < best) { edge = "right"; best = 1 - nx }
    return edge
  }

  function beginBarMove(window) {
    barMoveWindow = window
    barMoveScreen = window ? window.screen : null
    barMoveCandidate = position
    barMoveActive = true
  }

  function updateBarMove(screenPoint) {
    if (!barMoveActive || !barMoveScreen) return
    barMoveCandidate = nearestScreenEdge(screenPoint, barMoveScreen)
  }

  function clearBarMove() {
    barMoveActive = false
    barMoveCandidate = ""
    barMoveWindow = null
    barMoveScreen = null
  }

  function finishBarMove() {
    var edge = barMoveCandidate
    if (!barMoveActive || !edge || edge === position) {
      clearBarMove()
      return
    }

    clearBarMove()
    setBarPosition(edge)
  }

  function setBarPosition(value) {
    var next = normalizePosition(value)
    if (root.shell && typeof root.shell.mutateShellConfig === "function") {
      root.shell.mutateShellConfig(function(config) {
        if (!Util.isPlainObject(config.bar)) config.bar = {}
        config.bar.position = next
      })
    } else {
      root.position = next
    }
  }

  // A copy of the widget for its ghost and its room to show. A widget that
  // changes size mid-drag is copied again, keeping the last copy until then.
  function captureBarDragGhost(slot) {
    var item = slot && slot.activeItem ? slot.activeItem : null
    if (!item || typeof item.grabToImage !== "function") return

    var grabWidth = Math.max(1, Math.ceil(slot.widgetWidth))
    var grabHeight = Math.max(1, Math.ceil(slot.widgetHeight))
    item.grabToImage(function(result) {
      if (root.barDragSource !== slot || !result || !result.url) return
      root.barDragImageUrl = result.url
    }, Qt.size(grabWidth, grabHeight))
  }

  function requestPopout(owner) {
    tooltipRequest++
    clearTooltip()
    if (activePopout === owner) return
    if (activePopout) {
      if ("closeForPopoutSwitch" in activePopout) activePopout.closeForPopoutSwitch()
      else if ("close" in activePopout) activePopout.close()
    }
    activePopout = owner
  }

  function releasePopout(owner) {
    if (activePopout === owner) activePopout = null
  }

  function closePopouts() {
    var popouts = activePopout ? [activePopout] : []
    for (var i = 0; i < widgetHosts.length; i++) {
      var host = widgetHosts[i]
      var widget = host && host.activeItem
      if (widget && widget.opened === true && popouts.indexOf(widget) === -1) popouts.push(widget)
    }
    for (var j = 0; j < popouts.length; j++) {
      var popout = popouts[j]
      try {
        if (popout && typeof popout.close === "function") popout.close()
      } catch (error) {
        console.warn("bar popout close() threw:", error)
      }
    }
  }

  readonly property bool vertical: position === "left" || position === "right"
  // The air around the glass belongs to the original hit area, including
  // the top screen edge. All panels and gestures see the same thickness.
  readonly property bool frosted: glassy && !transparent && position === "top"
  readonly property int glassGap: frosted ? Style.space(5) : 0
  readonly property int barSize: vertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal + glassGap * 2

  // Reuse the launcher's wallpaper sampler once per change across all
  // monitors. A missing or unreadable background falls back to the theme.
  property var glassPalette: ({})
  readonly property bool darkGlass: background.hslLightness < .5
  property color glassBase: (darkGlass && glassPalette.base) || background
  property color glassRim: (darkGlass && glassPalette.rim) || themeForeground
  property color glassGlow: (darkGlass && glassPalette.glow) || Commons.Color.accent
  property color glassFlash: (darkGlass && glassPalette.flash) || glassGlow
  Behavior on glassFlash { ColorAnimation { duration: root.colorFadeDuration } }
  property color glassReflection: (darkGlass && glassPalette.reflection) || themeForeground
  property color glassAccent: (darkGlass && glassPalette.accent) || Commons.Color.accent
  Behavior on glassReflection { ColorAnimation { duration: root.colorFadeDuration } }
  Behavior on glassAccent { ColorAnimation { duration: root.colorFadeDuration } }
  Behavior on glassBase { ColorAnimation { duration: root.colorFadeDuration } }
  Behavior on glassRim { ColorAnimation { duration: root.colorFadeDuration } }
  Behavior on glassGlow { ColorAnimation { duration: root.colorFadeDuration } }
  // Also supply standalone popups when the user docks the bar on an
  // edge without capsules. One producer serves all displays and panels.
  onWallpaperSerialChanged: sampleDelay.restart()
  Timer {
    id: sampleDelay
    running: true
    interval: 180
    onTriggered: {
      if (wallSample.running) restart()
      else wallSample.running = true
    }
  }
  Process {
    id: wallSample
    command: ["/usr/bin/python3", root.home + "/.config/quickshell/command-palette/wallpaper.py",
              root.stateHome + "/omarchy/current/background"]
    stdout: StdioCollector {
      onStreamFinished: {
        if (sampleDelay.running) return
        try {
          var result = JSON.parse(text)
          if (result && result.stale) { sampleDelay.restart(); return }
          root.glassPalette = result || {}
        }
        catch (_) { root.glassPalette = {} }
      }
    }
  }
  component Lens: GlassLens {
    anchors.verticalCenter: parent.verticalCenter
    height: Math.max(1, parent.height - 2 * root.glassGap)
    base: root.glassBase
    rim: root.glassRim
    glow: root.glassGlow
    flash: root.glassFlash
    reflection: root.glassReflection
    brightness: root.glassPalette.strip ? root.glassPalette.strip[regionIndex] : .75
    strength: 1 - root.consoleBlend
  }

  // Display cutouts (a camera notch) the platform's own package describes in
  // the fixed platform root, which no environment variable moves. Most machines
  // have none. It is read as the shell starts (blockLoading), so a bar surface
  // knows before it maps whether its screen may have one. See
  // BarModel.parseCutouts.
  // Read synchronously at startup (the FileView blocks loading, so the bar
  // knows before it maps whether its screen may have a cutout), then kept
  // current by its load handlers below. Binding this to the missing flag
  // the handlers write — as it was — loops on every shell start.
  property var displayCutouts: BarModel.parseCutouts(displayCutoutsFile.text())
  FileView {
    id: displayCutoutsFile

    // A file that went away describes nothing, whatever text() still holds.
    property bool missing: false

    path: "/usr/share/omarchy-platform/display-cutouts.json"
    blockLoading: true
    watchChanges: true
    printErrors: false
    onLoaded: {
      missing = false
      root.displayCutouts = BarModel.parseCutouts(text())
    }
    onLoadFailed: {
      missing = true
      root.displayCutouts = []
    }
    onFileChanged: reload()
  }

  // The physical mode Hyprland reports for a screen, as hyprctl monitors does.
  // Qt's whole-number devicePixelRatio can't rebuild it at a fractional scale.
  function panelModeFor(screen) {
    var monitor = screen ? Hyprland.monitorFor(screen) : null
    return monitor ? ({
      width: monitor.width,
      height: monitor.height,
      transform: monitor.lastIpcObject ? monitor.lastIpcObject.transform : 0
    }) : null
  }

  // How thick the bar is on a screen. A top bar shorter than a panel's camera
  // cutout leaves a sliver of every window peeking out beside the camera, so
  // the cutout is this panel's minimum sensible top-bar height. An
  // intentionally taller bar still wins.
  function thicknessFor(screen) {
    if (root.vertical || !screen) return root.barSize
    return Math.max(root.barSize, BarModel.notchFloor(root.displayCutouts, root.position, screen.name, screen.width, screen.height, screen.devicePixelRatio, root.panelModeFor(screen), Style.bar.notchHeight))
  }

  // Each screen's bar thickness, by screen name: barSize, or more where a notch
  // floor raises a top bar. Toasts and plugins clear the bar by it; barSize
  // stays the configured size the widgets are drawn at.
  readonly property var screenBarSizes: {
    var sizes = ({})
    var screens = Quickshell.screens
    for (var i = 0; i < screens.length; i++) sizes[screens[i].name] = root.thicknessFor(screens[i])
    return sizes
  }

  function barSizeFor(screenName) {
    return BarModel.barSizeFor(root.screenBarSizes, screenName, root.barSize)
  }

  function normalizePosition(value) {
    return BarModel.normalizePosition(value)
  }

  // The shared layout normalization, so the bar host and scriptable config
  // helpers can't drift on entry shape.
  function normalizeLayout(layout) {
    return Util.normalizeLayout(Util.isPlainObject(layout) ? layout : fallbackBarConfig.layout)
  }

  function applyBarConfig() {
    var config = Util.isPlainObject(barConfig) ? barConfig : fallbackBarConfig

    position = normalizePosition(config.position)
    // opaque, glassy or none; a config from before background says
    // transparent instead.
    var look = config.background || (config.transparent === false ? "opaque" : "none")
    setRequestedTransparency(look === "none")
    // A bar going clear waits for its text color before dropping its
    // background, so a glassy one stays glassy until then rather than
    // flashing opaque. Once clear, transparent wins over a stale glassy.
    if (look !== "none") glassy = look === "glassy"
    if (look !== glassSyncedLook) {
      glassSyncedLook = look
      Util.execDetached("omarchy-bar sync-glass")
    }

    // Each widget keeps its key while it stays in the layout, wherever it
    // moves and whatever its settings, so a config write builds just the
    // widgets it adds (layoutWidgets).
    layoutConfig = Kit.decode(normalizeLayout(config.layout))
    barConfigSerial++
  }

  // Every widget on the bar, each under a key it keeps wherever it moves
  // (BarModel.layoutWidgets): the keys each section shows, in order, and each
  // key's entry. Every bar surface keeps one widget per key in its pool and
  // hands it to the slot of whichever section shows it (WidgetPool).
  property var widgetMemo: ({})
  readonly property var layoutWidgets: BarModel.layoutWidgets(layoutConfig, widgetMemo)

  onBarConfigChanged: applyBarConfig()

  function layoutEntries(region) {
    var serial = barConfigSerial
    var entries = layoutConfig ? layoutConfig[region] : null
    return Array.isArray(entries) ? entries : []
  }

  // Tab order for the panels in one bar region, with the three center
  // sections taken as one. Scoped to a single bar surface so tabbing walks the
  // bar the open panel belongs to instead of hopping the panel to another
  // monitor's copy of the same widget.
  function panelNavigationSlots(region, window) {
    var regions = BarModel.navigationRegions(region)
    var slots = []
    for (var r = 0; r < regions.length; r++) {
      var entries = layoutEntries(regions[r])
      for (var i = 0; i < entries.length; i++) {
        var id = entryId(entries[i])
        for (var j = 0; j < moduleSlots.length; j++) {
          var slot = moduleSlots[j]
          if (!slot || slot.region !== regions[r] || slot.moduleName !== id) continue
          if (window && !sameWindow(slotWindow(slot), window)) continue
          var item = slot.activeItem
          if (!item || item.visible !== true || slot.visible !== true || slot.width <= 0 || slot.height <= 0) continue
          if (typeof item.open !== "function" || typeof item.close !== "function" || item.opened === undefined) continue
          slots.push(slot)
          break
        }
      }
    }
    return slots
  }

  // The Nth panel in a bar region, counted the way the bar reads: layout order,
  // and only the panels actually on screen. A widget with no panel (the tray)
  // and one that is hiding itself are passed over, so the number lands on the
  // Nth panel icon the user can see rather than the Nth layout entry.
  // One-based, because it exists for hotkeys; anything else lands on no slot.
  //
  // Counting any bar surface is enough: every monitor lays its bar out from the
  // one layout, and summoning the id routes through pickPanelSlot, which opens
  // the focused monitor's copy whichever surface was counted.
  function panelWidgetIdAt(region, index) {
    var slots = panelNavigationSlots(String(region || ""), null)
    var slot = slots[Math.round(Number(index)) - 1]
    return slot ? String(slot.moduleName || "") : ""
  }

  function switchPanelFrom(owner, direction) {
    if (!owner) return false

    var currentSlot = null
    for (var i = 0; i < moduleSlots.length; i++) {
      var slot = moduleSlots[i]
      if (slot && slot.activeItem === owner) {
        currentSlot = slot
        break
      }
    }
    if (!currentSlot) return false

    var slots = panelNavigationSlots(currentSlot.region, slotWindow(currentSlot))
    if (slots.length < 2) return false

    var currentIndex = -1
    for (var j = 0; j < slots.length; j++) {
      if (slots[j] === currentSlot) {
        currentIndex = j
        break
      }
    }
    if (currentIndex < 0) return false

    var step = direction < 0 ? -1 : 1
    var nextSlot = slots[(currentIndex + step + slots.length) % slots.length]
    if (!nextSlot || !nextSlot.activeItem || nextSlot.activeItem === owner) return false

    nextSlot.activeItem.open()
    return true
  }

  // Every live instance of a widget id. A bar surface is built per monitor, so
  // a widget that appears once in the layout is still live once per screen.
  function moduleWidgets(pluginId) {
    var id = String(pluginId || "")
    var items = []
    if (!id) return items
    for (var i = 0; i < widgetHosts.length; i++) {
      var host = widgetHosts[i]
      if (!host || !host.activeItem || host.moduleName !== id) continue
      items.push(host.activeItem)
    }
    return items
  }

  function slotScreenName(slot) {
    var window = slotWindow(slot)
    return window && window.screen ? String(window.screen.name || "") : ""
  }

  // The output Hyprland has focused, which is where a keyboard-summoned panel
  // belongs. Empty until Hyprland reports one, which leaves panel routing on
  // its per-monitor fallback rather than guessing at an output.
  function focusedScreenName() {
    var monitor = Hyprland.focusedMonitor
    return monitor ? String(monitor.name || "") : ""
  }

  // Resolve the live bar-widget instance for a plugin id (e.g. "omarchy.bluetooth").
  // Only widgets that expose popup open/close methods count; plain indicators
  // (clock, workspaces, tray) return null. Used by shell.summon/toggle so
  // panel hotkeys route through the bar instead of a per-target IPC handler
  // that only reaches whichever per-monitor instance claimed the target.
  function findPanelWidget(pluginId) {
    var id = String(pluginId || "")
    if (!id) return null
    var candidates = []
    for (var i = 0; i < moduleSlots.length; i++) {
      var slot = moduleSlots[i]
      if (!slot || !slot.activeItem) continue
      if (slot.moduleName !== id) continue
      var item = slot.activeItem
      if (typeof item.open !== "function" || typeof item.close !== "function" || item.opened === undefined) continue
      candidates.push({ slot: slot, screenName: slotScreenName(slot), opened: item.opened === true })
    }
    // One copy per monitor, some of which may not be drawn. See
    // BarModel.pickPanelSlot for which one a hotkey acts on.
    var chosen = BarModel.pickPanelSlot(candidates, focusedScreenName())
    return chosen ? chosen.activeItem : null
  }

  function summonBarWidget(pluginId) {
    var item = findPanelWidget(pluginId)
    if (!item || typeof item.open !== "function") return false
    item.open()
    return true
  }

  function hideBarWidget(pluginId) {
    var item = findPanelWidget(pluginId)
    if (!item || typeof item.close !== "function") return false
    item.close()
    return true
  }

  function isBarWidgetOpen(pluginId) {
    var item = findPanelWidget(pluginId)
    return !!item && item.opened === true
  }

  function entrySettings(entry) {
    return BarModel.entrySettings(entry)
  }

  function entryId(entry) {
    return BarModel.entryId(entry)
  }

  function moduleString(entry, key, fallback) {
    return BarModel.moduleString(entry, key, fallback)
  }

  function canonicalWidgetId(name) {
    return Util.canonicalWidgetId(name)
  }

  function expandPath(path) {
    return BarModel.expandPath(path, home)
  }

  function customModuleSafeName(name) {
    return BarModel.customModuleSafeName(name)
  }

  function customModuleType(entry) {
    return BarModel.customModuleType(entry)
  }

  function customModuleSource(entry) {
    var source = BarModel.customModulePath(entry, home, omarchyConfigDir)
    return source ? Util.fileUrl(source) : ""
  }

  Component.onCompleted: applyBarConfig()

  function run(command) {
    if (!command) return

    Util.execDetached(command)
  }

  // Steps the bar background from clear to glassy to opaque and around. Through
  // omarchy-bar, which keeps Hyprland's blur behind a glassy bar in step.
  function cycleBackground() {
    Util.execDetached("omarchy-bar background cycle")
  }

  function moduleDropAtScene(scenePoint, sourceSlot) {
    var sourceWindow = root.slotWindow(sourceSlot) || root.barDragWindow
    // A drop lands only over the bar strip.
    if (moduleRemoveDistance(windowScreenPoint(scenePoint, sourceWindow)) > 0) return null

    // The tray cannot go into its own drawer.
    var intoTraySection = !sourceSlot || !sourceSlot.hostsTraySection
    var trays = []
    // Each widget's own room; spacers are not widgets. The dragged widget
    // counts too: over its own room it would land back there, and folded
    // away, it still answers at the point it left, which the section's layout
    // keeps placing.
    var candidates = []
    for (var i = 0; i < moduleSlots.length; i++) {
      var slot = moduleSlots[i]
      if (!slot || !slot.visible || slot.widgetWidth <= 0 || slot.widgetHeight <= 0) continue
      if (sourceWindow && !root.sameWindow(root.slotWindow(slot), sourceWindow)) continue
      if (slot.nested && !intoTraySection) continue
      if (intoTraySection && slot.hostsTraySection) trays.push(slot)

      var slotPoint = { x: slot.x, y: slot.y, width: slot.width, height: slot.height }
      try {
        slotPoint = slot.mapToItem(null, 0, 0, slot.width, slot.height)
      } catch (e) {
      }

      candidates.push({
        slot: slot,
        region: slot.region,
        x: slotPoint.x,
        y: slotPoint.y,
        width: slotPoint.width,
        height: slotPoint.height
      })
    }

    // The tray's drawer section works as the center box does: over it, a
    // drop lands among the widgets in it, or in it, and off it they are out
    // of reach.
    for (const traySlot of trays) {
      const area = root.traySectionDropRect(traySlot,sourceWindow)
      const drawer = BarModel.traySectionDropTarget(candidates, area, scenePoint, root.vertical, sourceSlot, traySlot.drawerRegion)
      if (drawer) return drawer
    }
    var onBar = candidates.filter(function(row) { return !row.slot.nested })
    var box = sourceWindow ? root.centerBoxFor(sourceWindow) : null
    return BarModel.centerDropTarget(onBar, root.centerBoxDropRect(box), scenePoint, root.vertical, sourceSlot)
  }

  // Where a drop lands in the tray's drawer section on a bar surface, in
  // scene coordinates: the section, any room a drag has opened there
  // included, reaching past it by half the bar's thickness either way, short
  // of the tray's own ends (BarModel.sectionDropZone).
  function traySectionDropRect(slot, window) {
    var shown = slot ? slot.traySectionNow() : null
    if (!shown || !window || !window.contentItem) return null
    try {
      var area = slot.widgetRoom
      var section = area.mapToItem(null, shown.x, shown.y, shown.width, shown.height)
      var tray = area.mapToItem(null, 0, 0, area.width, area.height)
      var reach = thicknessFor(window.screen)
      return BarModel.sectionDropZone(section, reach, vertical, tray)
    } catch (e) {
      return null
    }
  }

  // Lifts a widget off the bar by the point it was pressed at. Its room is the
  // length the section's layout gives it, which is whole pixels. Its panel
  // closes: placed when it opened, it wouldn't follow the widget anywhere.
  function beginBarDrag(sourceSlot, pressX, pressY) {
    // A widget still poofing away is written out first, so the drag starts
    // from the layout as it will be.
    commitBarRemoval()
    tooltipRequest++
    clearTooltip()
    var item = sourceSlot.activeItem
    if (item && item.opened === true && typeof item.close === "function") item.close()
    barDragWindow = targetWindow(sourceSlot.activeItem) || targetWindow(sourceSlot)
    barDragScreen = barDragWindow ? barDragWindow.screen : null
    barDragOffsetX = pressX
    barDragOffsetY = pressY
    captureBarDragGhost(sourceSlot)
    barDragExtent = Math.ceil(vertical ? sourceSlot.widgetHeight : sourceSlot.widgetWidth)
    startDragRoom(sourceSlot)
    barDragSource = sourceSlot
  }

  // A dragged widget that changes size, as a clock ticking over or the
  // indicators revealing do, takes its room and its ghost with it. The ghost's
  // copy of it is taken again once the size settles, rather than on every
  // frame of a widget animating its size.
  function resizeBarDrag() {
    var slot = barDragSource
    if (!slot) return
    var extent = Math.ceil(vertical ? slot.widgetHeight : slot.widgetWidth)
    if (extent === barDragExtent) return
    barDragExtent = extent
    barDragRegrab.restart()
  }

  Timer {
    id: barDragRegrab
    interval: 120
    onTriggered: root.captureBarDragGhost(root.barDragSource)
  }

  Connections {
    target: root.barDragSource
    function onWidgetWidthChanged() { root.resizeBarDrag() }
    function onWidgetHeightChanged() { root.resizeBarDrag() }
  }

  // The room opens where the dragged widget is, which keeps all of it until
  // the room moves away.
  function startDragRoom(sourceSlot) {
    barDragKeys = JSON.stringify(layoutWidgets.sections)
    barDragRoom = BarModel.dropRoom(null, { key: sourceSlot.widgetKey, region: sourceSlot.region }, layoutWidgets.sections, drawnKeys(barDragWindow))
    barDragHome = dragShareKey(barDragRoom)
    var shares = {}
    shares[barDragHome] = 1
    barDragShares = shares
  }

  // Moves the room for the dragged widget to where a drop would land. The
  // place it leaves hands its room over to the new one (fadeDragRoom).
  function moveDragRoom(drop) {
    var source = barDragSource
    if (!source) return
    var next = BarModel.dropRoom(drop, { key: source.widgetKey, region: source.region }, layoutWidgets.sections, drawnKeys(barDragWindow))
    var last = barDragRoom
    barDragRoom = next
    // A widget showing itself just before the dragged one moves where home is.
    if (next.home) barDragHome = dragShareKey(next)
    if (!next || (last && dragShareKey(last) === dragShareKey(next))) return
    fadeDragRoom(0)
    roomFader.start()
  }

  // The keys of the widgets a bar surface draws, as they are now.
  function drawnKeys(window) {
    var drawn = {}
    for (var i = 0; i < moduleSlots.length; i++) {
      var slot = moduleSlots[i]
      if (slot && slot.visible && slot.widgetWidth > 0 && slot.widgetHeight > 0 && sameWindow(slotWindow(slot), window)) drawn[slot.widgetKey] = true
    }
    return drawn
  }

  function dragShareKey(room) {
    return room ? room.region + ":" + room.index : ""
  }

  // A frame of the room moving, at an even pace: a place hands over the
  // whole room in 120ms.
  // Armed for removal, there is no target: every place gives its room up.
  function fadeDragRoom(seconds) {
    var duration = Style.duration(120)
    var step = duration > 0 ? seconds * 1000 / duration : 1
    var target = barDragRemoveArmed ? "" : dragShareKey(barDragRoom)
    barDragShares = BarModel.fadeShares(barDragShares, target, step)
    if (target ? barDragShares[target] >= 1 : Object.keys(barDragShares).length === 0) roomFader.stop()
  }

  FrameAnimation {
    id: roomFader
    onTriggered: root.fadeDragRoom(frameTime)
  }

  // Where a section's list on a bar surface opens room for the dragged
  // widget, while it is dragged on that surface: each place holding some of
  // the room but the dragged widget's own, which keeps its room in its slot.
  function sectionSpacers(region, window) {
    if (!barDragSource || !barDragPlaces || !window || !sameWindow(barDragWindow, window)) return []
    var places = []
    var held = barDragPlaces.split(",")
    for (var i = 0; i < held.length; i++) {
      var split = held[i].lastIndexOf(":")
      if (held[i] !== barDragHome && held[i].slice(0, split) === region) places.push(Number(held[i].slice(split + 1)))
    }
    return places
  }

  function registerDragSpacer(spacer) {
    dragSpacers = dragSpacers.concat([spacer])
  }

  function unregisterDragSpacer(spacer) {
    dragSpacers = dragSpacers.filter(function(item) { return item !== spacer })
  }

  // Where a released widget lands: the room its drop opened, or its own room
  // when it goes back where it was.
  function dropLandingItem(sourceSlot, room) {
    if (!sourceSlot) return null
    if (!room || room.home) return sourceSlot.widgetRoom
    var sourceWindow = slotWindow(sourceSlot) || barDragWindow
    for (var i = 0; i < dragSpacers.length; i++) {
      var spacer = dragSpacers[i]
      if (spacer && spacer.region === room.region && spacer.place === room.index && sameWindow(spacer.window, sourceWindow)) return spacer
    }
    return null
  }

  // Where letting go of the dragged widget now would move its entry
  // (BarModel.moveEntry): to before the widget the room is before, or the end
  // of the section. Null when it would go back where it was.
  function dragMove() {
    var room = barDragRoom
    var source = barDragSource
    if (!room || room.home || !source) return null
    var sections = layoutWidgets.sections
    var count = (sections[room.region] || []).length
    return {
      key: source.widgetKey,
      from: { region: source.region, index: (sections[source.region] || []).indexOf(source.widgetKey), id: entryId(source.entry) },
      to: { region: room.region, index: room.index < count ? room.index : -1 },
      keys: barDragKeys
    }
  }

  // Lets go of a dragged widget: its ghost glides from the pointer into where
  // it lands, and the move is written once it gets there, so the widget takes
  // its place from where it was let go rather than sliding in from the side.
  function settleBarDrag(sourceSlot) {
    var move = dragMove()
    if (Style.duration(180) === 0) {
      landBarDrag(move)
      return
    }
    barSettle = { source: sourceSlot, move: move, room: move ? barDragRoom : null, fromX: barDragScreenX, fromY: barDragScreenY }
    barSettleProgress = 0
    barSettleAnimation.restart()
  }

  // The ghost follows the landing as it moves, so it arrives where the room
  // ends up even while the room is still moving there. Until the room
  // reaches the landing place, which has no spacer yet, it holds still.
  onBarSettleProgressChanged: {
    var settle = barSettle
    if (!settle) return
    var landing = dropLandingItem(settle.source, settle.room)
    if (!landing) return
    var center = null
    try {
      center = barDragScreenPoint(landing.mapToItem(null, landing.width / 2, landing.height / 2))
    } catch (e) {
      return
    }
    var toX = center.x - barDragGhostWidth / 2 + barDragOffsetX
    var toY = center.y - barDragGhostHeight / 2 + barDragOffsetY
    barDragScreenX = settle.fromX + (toX - settle.fromX) * barSettleProgress
    barDragScreenY = settle.fromY + (toY - settle.fromY) * barSettleProgress
  }

  NumberAnimation {
    id: barSettleAnimation
    target: root
    property: "barSettleProgress"
    from: 0
    to: 1
    duration: Style.duration(180)
    easing.type: Easing.OutCubic
    onFinished: root.finishBarSettle()
  }

  // Lands a settling widget now: when its ghost arrives, or when a new press
  // can't wait for it.
  function finishBarSettle() {
    var settle = barSettle
    if (!settle) return
    barSettle = null
    barSettleAnimation.stop()
    landBarDrag(settle.move)
  }

  // Writes where a dragged widget landed, unless widgets have moved about
  // since the drag started: a write from elsewhere that the drag hasn't let
  // go for yet (onLayoutWidgetsChanged) would put it in the wrong place. Every
  // widget keeps its own instance through the move, the dragged one too,
  // whatever else shares its id (BarModel.layoutWidgets).
  function landBarDrag(move) {
    clearBarDrag()
    if (!move || JSON.stringify(layoutWidgets.sections) !== move.keys) return
    var expected = JSON.parse(move.keys)
    var into = expected[move.to.region]
    var before = move.to.index >= 0 ? into[move.to.index] : null
    expected[move.from.region].splice(move.from.index, 1)
    into.splice(before ? into.indexOf(before) : into.length, 0, move.key)
    writeLayout(expected, function(config) {
      BarModel.moveEntry(config, move, function(entry) { return Util.normalizeLayoutEntry(entry) })
    })
  }

  // Writes a layout edit to shell.json. Widgets keep their instances through
  // the write as long as the sections come out as `expected`.
  function writeLayout(expected, edit) {
    if (!root.shell || typeof root.shell.mutateShellConfig !== "function") return
    widgetMemo.expected = expected
    try {
      root.shell.mutateShellConfig(function(config) {
        const raw = config.bar.layout
        config.bar.layout = Kit.decode(raw)
        if (edit(config) === false) { config.bar.layout = raw; return }
        config.bar.layout = Kit.encode(config.bar.layout)
      })
    } finally {
      widgetMemo.expected = null
    }
  }

  // How far past the bar the drag point sits, in screen coordinates: past
  // the strip its screen's bar surface draws, thickness deep along its edge.
  function moduleRemoveDistance(screenPoint) {
    var screen = barDragScreen
    if (!screen) return 0
    var thickness = thicknessFor(screen)
    var x = screenPoint.x
    var y = screenPoint.y
    if (vertical) {
      if (position === "right") x -= Math.max(0, screen.width - thickness)
      return BarModel.dragDistanceOutside({ x: x, y: y }, thickness, screen.height)
    }
    if (position === "bottom") y -= Math.max(0, screen.height - thickness)
    return BarModel.dragDistanceOutside({ x: x, y: y }, screen.width, thickness)
  }

  // Arming closes the dragged widget's room, and disarming opens it again
  // where a drop would land, as a move of the room does (moveDragRoom).
  function setBarDragRemoveArmed(armed) {
    if (barDragRemoveArmed === armed) return
    barDragRemoveArmed = armed
    fadeDragRoom(0)
    roomFader.start()
  }

  // Lets go of a widget pulled off the bar. It vanishes in a poof where it
  // was let go, its slot closing at once (ModuleSlot.removalPending), and
  // its entry leaves the layout once the poof has played.
  function removeBarDrag(sourceSlot) {
    barRemoval = { key: sourceSlot.widgetKey, region: sourceSlot.region, id: entryId(sourceSlot.entry) }
    // Up before the drag clears, so the ghost's surface never unmaps
    // between the ghost and the poof.
    playPoof()
    clearBarDrag()
    if (!barPoof) commitBarRemoval()
  }

  // Writes a removed widget out of the layout. Every other widget keeps its
  // instance through the write (BarModel.layoutWidgets), as with a move.
  function commitBarRemoval() {
    var removal = barRemoval
    barRemoval = null
    if (!removal) return
    var expected = JSON.parse(JSON.stringify(layoutWidgets.sections))
    var list = expected[removal.region] || []
    var index = list.indexOf(removal.key)
    if (index < 0) return
    list.splice(index, 1)
    writeLayout(expected, function(config) {
      if (Kit.id(config.bar.layout[removal.region]?.[index]) !== removal.id) return false
      if (!Array.isArray(config.bar.removedWidgets)) config.bar.removedWidgets = []
      return Kit.remove(config.bar.layout,config.bar.removedWidgets,removal.region,index)
    })
  }

  // Bursts out of the ghost where it was let go, so it runs before
  // clearBarDrag wipes the drag. With motion reduced there is nothing to play.
  function playPoof() {
    if (Style.duration(620) === 0) return
    barPoof = {
      screen: barDragScreen,
      x: barDragScreenX - barDragOffsetX + barDragGhostWidth / 2,
      y: barDragScreenY - barDragOffsetY + barDragGhostHeight / 2,
      width: barDragGhostWidth,
      height: barDragGhostHeight,
      image: barDragImageUrl,
      seed: Math.random()
    }
    poofTimer.restart()
  }

  // Outlives the poof's animation a little so its last frames aren't cut
  // off by the ghost's surface unmapping, and only then writes the removal:
  // persisting shell.json stalls the render loop for long enough to swallow
  // a poof still playing.
  Timer {
    id: poofTimer
    interval: Style.duration(620)
    onTriggered: {
      root.barPoof = null
      root.commitBarRemoval()
    }
  }

  function isPendingRemoval(key) {
    return !!barRemoval && barRemoval.key === key
  }

  function moduleTargetClickable(target) {
    return target
      && target.visible !== false
      && target.enabled !== false
      && target.opacity !== 0
      && target.interactive !== false
      && target.pressable !== false
      && target.concealed !== true
      && typeof target.triggerPress === "function"
  }

  function moduleClickTargetAt(slot, localX, localY) {
    for (var i = clickTargets.length - 1; i >= 0; i--) {
      var target = clickTargets[i]
      if (!moduleTargetClickable(target)) continue

      if (target.QsWindow && target.QsWindow.window !== slot.QsWindow.window) continue
      if (Util.itemContainsPoint(target, slot, localX, localY)) {
        return target
      }
    }

    if (moduleTargetClickable(slot.activeItem)) return slot.activeItem
    return null
  }

  function colorHex(colorValue) {
    var c = colorValue
    if (typeof c === "string") c = Qt.color(c)
    function hexChannel(value) {
      var s = Math.round(Util.clamp(value, 0, 1) * 255).toString(16)
      return s.length < 2 ? "0" + s : s
    }
    return "#" + hexChannel(c.r) + hexChannel(c.g) + hexChannel(c.b)
  }

  function setRequestedTransparency(value) {
    var nextTransparent = value === true
    requestedTransparent = nextTransparent
    if (!nextTransparent) {
      foregroundAnimationWanted = false
      useTransparentForeground = false
      barMist = false
      transparent = false
      transparentForeground = themeForeground
      restoreForegroundAnimation()
      return
    }
    if (starting) transparent = true
    scheduleTransparentForegroundRefresh()
  }

  function restoreForegroundAnimation() {
    Qt.callLater(function() {
      Qt.callLater(function() { root.foregroundAnimationWanted = true })
    })
  }

  function scheduleTransparentForegroundRefresh() {
    if (!requestedTransparent) {
      transparentForeground = themeForeground
      return
    }
    transparentForegroundTimer.restart()
  }

  property bool transparentForegroundRefreshPending: false

  // A theme or background switch holds a still of the outgoing wallpaper over
  // the desktop while the new one loads underneath, then reveals it, on its
  // first intro frame where it has an intro. The bar's text color and mist
  // belong to what is on screen, so they keep to the old wallpaper until the
  // reveal and move to the new one's with it, in one motion. Two wallpapers
  // that both want the mist never see it leave.
  readonly property bool backgroundCovered: !!shell && !!shell.bootIntro && shell.bootIntro.themeToken !== ""
  onBackgroundCoveredChanged: settleTransparentForeground()

  // What an answer is for: the theme's colors, the bar's edge, and the
  // wallpaper, counted by its changes. An answer is used only while all of
  // it still stands (settleTransparentForeground). Widgets that shift while
  // it is worked out do not void it: it is used, and refined by asking again
  // (widgetSpansTimer), so a widget that never rests cannot hold the bar up.
  property int wallpaperSerial: 0
  function sampleKey() {
    return [colorHex(themeForeground), colorHex(themeContrastForeground), position, wallpaperSerial].join(" ")
  }
  // The key and widget stretches last asked with, and the answer once in.
  property string sampledKey: ""
  property string sampledSpans: ""
  property string sampledAnswer: ""

  // Uses the answer in hand once the wallpaper it is for is on screen, or
  // asks again where it has been overtaken. A background change keeps the
  // theme, so the answer worked out under the cover is ready the moment the
  // reveal starts. A theme change brings new colors at the reveal, and asks
  // then.
  function settleTransparentForeground() {
    if (backgroundCovered || !requestedTransparent) return
    if (sampledKey !== sampleKey()) refreshTransparentForeground()
    else if (sampledAnswer) applyTransparentForeground(sampledAnswer)
  }

  // The stretches of the bar that hold widgets, as "start-end" fractions of
  // its length, neighbours joined. omarchy-bar-text-color checks the wallpaper
  // behind each on its own, so a busy patch under the clock gets the mist
  // though the strip as a whole reads fine.
  function widgetSpans() {
    var spans = []
    // The wallpaper is sampled as one screen shows it, so the widgets are
    // read from one screen's bar: another's may be laid out differently.
    var screen = null
    for (var i = 0; i < moduleSlots.length; i++) {
      var slot = moduleSlots[i]
      if (!slot || !slot.visible || slot.widgetWidth <= 0 || slot.widgetHeight <= 0) continue
      // Widgets in the tray's drawer are covered by the tray's own slot
      // while it is open, and clipped away while it is shut.
      if (slot.nested) continue
      var win = slotWindow(slot)
      // A bar turning between horizontal and vertical keeps its old surface
      // for a moment, and its length then is not the bar's.
      if (!win || win.surfaceVertical !== vertical) continue
      if (!screen) screen = win.screen
      else if (!sameScreen(win.screen, screen)) continue
      var length = vertical ? win.height : win.width
      if (length <= 0) continue
      var point = slot.mapToItem(null, 0, 0, slot.width, slot.height)
      var start = (vertical ? point.y : point.x) / length
      var end = start + (vertical ? point.height : point.width) / length
      if (end <= start || end <= 0 || start >= 1) continue
      spans.push([Math.max(0, start), Math.min(1, end)])
    }
    spans.sort(function(a, b) { return a[0] - b[0] })
    var joined = []
    for (var j = 0; j < spans.length; j++) {
      var last = joined[joined.length - 1]
      if (last && spans[j][0] - last[1] <= 0.02) last[1] = Math.max(last[1], spans[j][1])
      else joined.push(spans[j])
    }
    // To a hundredth of the bar: its windows are a tenth of it wide, and a
    // widget a few pixels wider is not worth asking again for. Rounded
    // outward, so a small widget on a wide bar keeps a stretch of its own.
    return joined.map(span => (Math.floor(span[0] * 100) / 100).toFixed(2) + "-" + (Math.ceil(span[1] * 100) / 100).toFixed(2)).join(",")
  }

  // Widgets load and settle after the color is first asked for, and come,
  // go and change size afterwards. Each such change (noteWidgetsMoved) waits
  // for the layout to come to rest, then asks anew if the stretches moved.
  function noteWidgetsMoved() {
    if (requestedTransparent) widgetSpansTimer.restart()
  }
  // A tray drawer slid open widens its section only until the pointer leaves,
  // and a mist that came and went with it would be a flicker. Shutting moves
  // the widgets again, back to where they were asked about.
  function trayDrawerOut() {
    return moduleSlots.some(slot => slot && slot.activeItem && slot.activeItem.revealExtent > 0)
  }
  onModuleSlotsChanged: noteWidgetsMoved()
  Timer {
    id: widgetSpansTimer
    interval: 300
    onTriggered: {
      if (root.requestedTransparent && !root.trayDrawerOut() && root.widgetSpans() !== root.sampledSpans) root.scheduleTransparentForegroundRefresh()
    }
  }

  function refreshTransparentForeground() {
    if (!requestedTransparent) return
    if (transparentForegroundProc.running) {
      transparentForegroundRefreshPending = true
      return
    }
    transparentForegroundRefreshPending = false
    transparentForegroundTimer.stop()

    sampledKey = sampleKey()
    sampledSpans = widgetSpans()
    sampledAnswer = ""
    transparentForegroundProc.command = [
      "omarchy-bar-text-color",
      root.position,
      String(root.barSize),
      colorHex(root.themeForeground),
      colorHex(root.themeContrastForeground),
      "--spans",
      sampledSpans
    ]
    transparentForegroundProc.running = true
  }

  onRequestedTransparentChanged: scheduleTransparentForegroundRefresh()
  onPositionChanged: scheduleTransparentForegroundRefresh()
  onThemeForegroundChanged: scheduleTransparentForegroundRefresh()
  onThemeContrastForegroundChanged: scheduleTransparentForegroundRefresh()

  // The saved config lands a moment after the built-in one, and the text
  // color a second later; past that, the bar is one the user has seen.
  Timer {
    interval: 3000
    running: true
    onTriggered: root.starting = false
  }

  Timer {
    id: transparentForegroundTimer
    interval: 50
    repeat: false
    onTriggered: root.refreshTransparentForeground()
  }

  Process {
    id: transparentForegroundProc
    stdout: SplitParser {
      onRead: function(line) {
        var value = String(line || "").trim()
        var useMist = value === "mist"
        if (!useMist && !/^#[0-9A-Fa-f]{6}$/.test(value)) return

        root.sampledAnswer = value
        root.settleTransparentForeground()
      }
    }
    onExited: {
      if (root.transparentForegroundRefreshPending) {
        root.transparentForegroundRefreshPending = false
        root.scheduleTransparentForegroundRefresh()
      }
    }
  }

  function applyTransparentForeground(value) {
    var useMist = value === "mist"
    // Jump when entering clear mode from opaque/glassy or at startup, but
    // cross-fade when switching wallpapers on an already-clear bar so the
    // text color glides with the mist fade.
    var animateForeground = root.transparent && !root.starting
    root.starting = false
    if (!animateForeground) root.foregroundAnimationWanted = false
    root.transparentForeground = useMist ? root.themeForeground : value
    if (root.requestedTransparent) {
      root.glassy = false
      root.barMist = useMist
      root.useTransparentForeground = !useMist
      root.transparent = true
    }
    if (!animateForeground) root.restoreForegroundAnimation()
  }

  // FileView also fires for any change in its path's parent directory, so watch
  // a path inside current/: every plugin writes to ~/.local/state/omarchy.
  FileView {
    path: root.stateHome + "/omarchy/current/theme"
    watchChanges: true
    printErrors: false
    onFileChanged: {
      root.wallpaperSerial += 1
      root.scheduleTransparentForegroundRefresh()
    }
  }

  function runProcess(process) {
    if (!process.running)
      process.running = true
  }

  function showTooltip(target, text) {
    if (activePopout || barDragSource) return
    // The delay only guards the first tooltip against a passing pointer. Once
    // one is up, or was a moment ago, the next icon's shows at once, so
    // sliding along the bar reads each label without waiting on every one.
    var warm = tooltipShown || tooltipWarmTimer.running
    clearTooltip()

    if (!targetTooltipHovered(target) || !text) {
      tooltipRequest += 1
      return
    }

    var request = tooltipRequest + 1
    tooltipRequest = request
    pendingTooltipTarget = target
    pendingTooltipText = text

    Qt.callLater(function() {
      if (request !== tooltipRequest) return
      if (!targetTooltipHovered(pendingTooltipTarget)) {
        clearTooltip()
        return
      }
      tooltipTarget = pendingTooltipTarget
      tooltipText = pendingTooltipText
      pendingTooltipTarget = null
      pendingTooltipText = ""
      if (warm) tooltipShown = true
      else tooltipTimer.restart()
    })
  }

  function hideTooltip(target) {
    if (tooltipTarget !== target && pendingTooltipTarget !== target) return

    tooltipRequest += 1
    clearTooltip()
  }

  Timer {
    id: tooltipTimer
    interval: 272
    onTriggered: {
      if (root.targetTooltipHovered(root.tooltipTarget)) root.tooltipShown = true
      else root.clearTooltip()
    }
  }

  // How long after a tooltip hides the next one still skips the delay. Long
  // enough to cross the gap between two icons, short enough that coming back
  // to the bar later waits again.
  Timer {
    id: tooltipWarmTimer
    interval: 400
  }

  Timer {
    interval: 100
    running: root.tooltipShown
    repeat: true
    onTriggered: if (!root.targetTooltipHovered(root.tooltipTarget)) root.hideTooltip(root.tooltipTarget)
  }

  // Presence of the `bar-off` flag = bar hidden. Watching the parent toggles
  // directory because FileView can't observe a file that doesn't exist yet,
  // and the flag is created/removed by `omarchy-toggle-bar`.
  Process {
    id: barHiddenProbe
    running: true
    command: ["bash", "-c", "[[ -f $HOME/.local/state/omarchy/toggles/bar-off ]] && echo yes || echo no"]
    stdout: SplitParser { onRead: function(line) { root.barHidden = String(line).trim() === "yes" } }
  }
  FileView {
    path: root.home + "/.local/state/omarchy/toggles"
    watchChanges: true
    printErrors: false
    onFileChanged: barHiddenProbe.running = true
  }

  // The directory watch can permanently stop delivering events after flag
  // changes land in quick succession, stranding the bar off screen until the
  // shell restarts. `omarchy-toggle-bar` nudges this after flipping the flag
  // so the probe re-reads it even when the watch has gone quiet.
  ShellIpc {
    target: "omarchy.bar"

    // Start rather than restart: a probe already in flight was launched by the
    // directory watch after the flag flipped, so its answer is current, and
    // killing it here can swallow the result entirely.
    function syncHidden(): void {
      barHiddenProbe.running = true
    }
  }

  // Refresh the snapshots that decide whether fullscreen covers each bar,
  // including focus-only scrolling changes and special-workspace toggles.
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var name = event ? String(event.name) : ""
      if (name === "fullscreen" || name === "activewindowv2" || name === "moveworkspacev2") {
        Hyprland.refreshToplevels()
        Hyprland.refreshWorkspaces()
      } else if (name === "activespecial") {
        var data = String(event.data || "")
        var comma = data.lastIndexOf(",")
        root.noteSpecial(data.slice(0, comma), data.slice(comma + 1))
        Hyprland.refreshMonitors()
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Component {
      BarMistPanel {
        required property var modelData

        screen: modelData
      }
    }
  }

  // Whether every screen's bar is on screen with widgets in it, where its
  // layout has any. A bar maps empty and fills as its widgets load, so a
  // restart's cover asks before it fades.
  function drawn() {
    return panels.instances.every(panel => panel.presented) &&
      (layoutWidgets.keys.length === 0 ||
        moduleSlots.some(slot => slot && slot.visible && slot.widgetWidth > 0 && slot.widgetHeight > 0))
  }

  Variants {
    id: panels
    model: Quickshell.screens

    delegate: Component {
      BarPanel {
        required property var modelData

        screen: modelData
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Component {
      DragGhostPanel {
        required property var modelData

        screen: modelData
        ghostScreen: modelData
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Component {
      BarMoveGhostPanel {
        required property var modelData

        screen: modelData
        ghostScreen: modelData
      }
    }
  }

  // Soft background-tinted mist behind a clear bar when the wallpaper strip
  // cannot hold readable contrast on its own. Lives on the bottom layer so it
  // softens only the wallpaper and never clouds tiled or floating windows.
  // Stays mapped (empty) while in clear mode so fading in never loses its
  // opening frames to a ~150ms Wayland layer-surface remap.
  // How much of the mist is up, 0 to 1, moving with the text it sits behind
  // on the bar's one color fade. It is tinted with the bar's fill color. A
  // background switch's cover sits above the mist windows and draws the mist
  // itself from these (BackgroundIntro).
  property real mistLevel: barMist && !barHidden ? 1 : 0
  Behavior on mistLevel { NumberAnimation { duration: root.colorFadeDuration; easing.type: root.colorFadeEasing } }
  function mistDepthFor(screen) {
    return Math.round(thicknessFor(screen) * 1.5)
  }

  component BarMistPanel: PanelWindow {
    id: mistWindow

    readonly property int depth: root.mistDepthFor(screen)

    visible: root.requestedTransparent && !root.barHidden
    color: "transparent"
    surfaceFormat.opaque: false
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "omarchy-bar-mist"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    anchors {
      top: root.position === "top" || root.vertical
      bottom: root.position === "bottom" || root.vertical
      left: root.position === "left" || !root.vertical
      right: root.position === "right" || !root.vertical
    }

    implicitWidth: root.vertical ? depth : 0
    implicitHeight: root.vertical ? 0 : depth

    EdgeMist {
      visible: root.mistLevel > 0
      anchors.fill: parent
      opacity: root.mistLevel
      tint: root.background
      edge: root.position
    }
  }

  component BarPanel: PanelWindow {
    id: barWindow
    function showLayout() {
      layoutHost.active = true
      if (layoutHost.item) layoutHost.item.show()
    }
    Loader {
      id: layoutHost
      active: false
      x: root.vertical ? 0 : Math.max(0,barWindow.width - width - Style.space(10))
      y: root.vertical ? Math.max(0,barWindow.height - height - Style.space(10)) : 0
      width: root.barSize; height: root.barSize
      sourceComponent: LayoutDrawer { host: root }
    }
    // One travelling reflection per output. Do not animate through the gaps
    // between groups. The widget owns all input and the glass just follows.
    property Item over: null
    function followHighlight(item) {
      if (!root.frosted || item.hostsTraySection || item.moduleName === "fibly.indicators" || item.moduleName === "fibly.workspaces"
            || item.moduleName === "omarchy.workspaces" || item.widgetWidth < 1) {
        over = null
        return
      }
      var p = item.mapToItem(barStrip,0,0,item.widgetWidth,item.widgetHeight)
      var width = p.width
      var travel = Math.abs(movingLight.x + movingLight.width/2 - p.x - width/2)
      movingLight.glide = movingLight.opacity > .15 && travel < Math.max(85,(movingLight.width+width)*.6)
      movingLight.x = p.x + 1
      movingLight.width = Math.max(1,width - 2)
      over = item
    }

    onWidthChanged: root.noteWidgetsMoved()
    onHeightChanged: root.noteWidgetsMoved()

    // Hiding parks the bar just past its screen edge instead of unmapping it.
    // Unmapping frees the layer surface and the whole scene graph, so every
    // reveal has to rebuild them — new surface, re-shaped glyphs, re-uploaded
    // textures — which measures ~150ms against ~20ms to tear down. Parking
    // keeps the surface alive, so showing is only a margin change.
    //
    // A top bar that can't tell its notch floor yet waits for Hyprland's mode
    // before it maps (see BarModel.cutoutPending), so it maps at its floor
    // instead of growing once the windows are laid out. The wait ends once, for
    // good: when the mode settles it, or after two seconds without one.
    visible: cutoutWaitOver || !cutoutPending
    // An explicit zone instead of Auto, so it moves with the surface's
    // thickness in the same commit (settle below).
    exclusionMode: root.barHidden ? ExclusionMode.Ignore : ExclusionMode.Normal
    exclusiveZone: surfaceThickness

    // sameWindow, not identity: the drag records the QsWindow interface of
    // the slot's window, which is not this PanelWindow object itself.
    readonly property bool dragActive: (root.barDragSource !== null && root.sameWindow(root.barDragWindow, barWindow)) ||
      (root.barMoveActive && root.sameWindow(root.barMoveWindow, barWindow))

    // Parked by its whole thickness, so none of it stays on screen however
    // thick a notch floor makes it.
    // qmllint disable unresolved-type
    margins {
      top: root.barHidden && barWindow.surfaceEdge === "top" ? -barWindow.surfaceThickness : 0
      bottom: root.barHidden && barWindow.surfaceEdge === "bottom" ? -barWindow.surfaceThickness : 0
      left: root.barHidden && barWindow.surfaceEdge === "left" ? -barWindow.surfaceThickness : 0
      right: root.barHidden && barWindow.surfaceEdge === "right" ? -barWindow.surfaceThickness : 0
    }
    // qmllint enable unresolved-type

    anchors {
      top: barWindow.surfaceEdge === "top" || barWindow.surfaceVertical
      bottom: barWindow.surfaceEdge === "bottom" || barWindow.surfaceVertical
      left: barWindow.surfaceEdge === "left" || !barWindow.surfaceVertical
      right: barWindow.surfaceEdge === "right" || !barWindow.surfaceVertical
    }

    readonly property var panelMode: root.panelModeFor(screen)

    readonly property bool centerBesideRight: BarModel.centerBesideRight(root.displayCutouts, root.position, screen.name, screen.width, screen.height, screen.devicePixelRatio, panelMode)

    readonly property bool cutoutPending: BarModel.cutoutPending(root.displayCutouts, root.position, screen.name, screen.width, screen.height, screen.devicePixelRatio, panelMode)
    property bool cutoutWaitOver: false
    onCutoutPendingChanged: if (!cutoutPending) cutoutWaitOver = true

    Timer {
      interval: 2000
      running: barWindow.cutoutPending && !barWindow.cutoutWaitOver
      onTriggered: barWindow.cutoutWaitOver = true
    }

    // The same thickness the bar publishes for its screen (screenBarSizes).
    readonly property int thickness: root.thicknessFor(screen)

    // The surface is the strip and nothing more: a drag that strays off it
    // keeps the pointer because the compositor holds a pressed surface's
    // pointer focus until release. Omarchy's Hyprland carries that for an
    // empty workspace (held-pointer-without-keyboard-focus.patch); stock
    // Hyprland drops it there unless something holds keyboard focus.
    //
    // A resize, moving to a side edge or changing thickness, commits the new
    // size with the last buffer still attached, and Hyprland draws that
    // buffer across the new size until a frame at it lands: the strip laid
    // out for its new size, stretched or squeezed into the box. So a resize
    // settles: the strip turns clear, the surface resizes behind a clear
    // buffer, and the strip comes back once a frame at the new size is up.
    // Until its first frame is up the surface follows the bar directly, so a
    // bar that waits for its notch floor maps at it.
    property string surfaceEdge: root.position
    property int surfaceThickness: thickness
    readonly property bool surfaceVertical: surfaceEdge === "left" || surfaceEdge === "right"
    implicitWidth: surfaceVertical ? surfaceThickness : 0
    implicitHeight: surfaceVertical ? 0 : surfaceThickness

    property bool presented: false
    // clearing: waiting on a clear frame before resizing. revealing: waiting
    // on a frame at the new size before showing the strip again.
    property string settle: ""
    property int settleFrames: 0
    // A binding, so the strip is clear in the next frame whatever order the
    // position and thickness handlers run in.
    readonly property bool resizeDue: presented && (root.vertical !== surfaceVertical || thickness !== surfaceThickness)

    function holdSurface() {
      surfaceEdge = root.position
      surfaceThickness = thickness
    }

    function finishSettle() {
      settleWatchdog.stop()
      holdSurface()
      settle = ""
    }

    function requestFrame() {
      var window = barStrip.Window.window
      if (window) window.update()
    }

    // Runs once every binding on the position and thickness has caught up.
    // Mid-settle, the resize takes whatever is current when it lands. Moving
    // between opposite edges keeps the size, and with nothing on screen to
    // stretch, a resize needs no settle either.
    function follow() {
      if (!presented || settle !== "") return
      if (resizeDue && visible && !root.barHidden && !underFullscreen && surfaceThickness > 0 && thickness > 0) {
        settle = "clearing"
        settleFrames = 0
        settleWatchdog.restart()
        requestFrame()
      } else {
        holdSurface()
      }
    }

    Component.onCompleted: if (!cutoutPending) cutoutWaitOver = true
    onThicknessChanged: followLater.restart()
    Connections {
      target: root
      function onPositionChanged() { followLater.restart() }
      function onBarHiddenChanged() { if (root.barHidden && barWindow.settle !== "") barWindow.finishSettle() }
    }

    Timer {
      id: followLater
      interval: 0
      onTriggered: barWindow.follow()
    }

    // Frames stop for a surface Hyprland isn't showing, such as one on an
    // output that went to sleep mid-settle.
    Timer {
      id: settleWatchdog
      interval: 500
      onTriggered: if (barWindow.settle !== "") barWindow.finishSettle()
    }

    Connections {
      target: !barWindow.presented && barWindow.visible ? barStrip.Window.window : null
      function onFrameSwapped() {
        barWindow.holdSurface()
        barWindow.presented = true
      }
    }

    // Counts this window's own presented frames, asking for the next each
    // time. Two after the strip turns clear, the clear one is up even with
    // an opaque frame already in flight.
    Connections {
      target: barWindow.settle !== "" ? barStrip.Window.window : null
      function onFrameSwapped() {
        barWindow.settleFrames++
        if (barWindow.settle === "clearing") {
          if (barWindow.settleFrames >= 2) {
            barWindow.holdSurface()
            barWindow.settle = "revealing"
            barWindow.settleFrames = 0
          }
        } else if (barWindow.resizeDue) {
          barWindow.settle = "clearing"
          barWindow.settleFrames = 0
          settleWatchdog.restart()
        } else {
          var span = barWindow.surfaceVertical ? barWindow.width : barWindow.height
          if (span === barWindow.surfaceThickness && barWindow.settleFrames >= 1) {
            barWindow.finishSettle()
            return
          }
        }
        barWindow.requestFrame()
      }
    }

    color: "transparent"
    surfaceFormat.opaque: false
    WlrLayershell.namespace: "omarchy-bar"
    WlrLayershell.layer: WlrLayer.Top

    // Only drop input while fullscreen covers the screen. A special workspace
    // exposes the bar above the normal workspace beneath it.
    readonly property bool underFullscreen: {
      var monitor = Hyprland.monitorFor(screen)
      var workspace = monitor ? monitor.activeWorkspace : null
      var ipc = monitor ? monitor.lastIpcObject : null
      var special = ipc ? ipc.specialWorkspace : null
      return !!workspace && !!ipc && BarModel.fullscreenOn(Hyprland.toplevels.values,
        workspace.id, workspace.hasFullscreen, special ? special.name : null,
        { x: ipc.x, y: ipc.y, width: screen.width, height: screen.height })
    }

    Connections {
      target: barWindow.screen
      function onGeometryChanged() {
        Hyprland.refreshMonitors()
        Hyprland.refreshToplevels()
      }
    }

    // Under a fullscreen window the strip takes no input: Hyprland 0.56
    // passes the pointer through a faded top layer only while it holds the
    // layer below fullscreen, and it lifts every layer on the monitor back
    // above whenever a window on any other workspace leaves fullscreen, or
    // the layer remaps. The invisible strip would then take the clicks meant
    // for the top of the fullscreen window.
    mask: underFullscreen && !dragActive ? noInputRegion : null

    Region {
      id: noInputRegion
    }

    // The bar itself, along its screen edge.
    Item {
      id: barStrip
      opacity: barWindow.settle === "" && !barWindow.resizeDue ? 1 : 0

      x: root.position === "right" ? parent.width - barWindow.thickness : 0
      y: root.position === "bottom" ? parent.height - barWindow.thickness : 0
      width: root.vertical ? barWindow.thickness : parent.width
      height: root.vertical ? parent.height : barWindow.thickness

      Rectangle {
        anchors.fill: parent
        color: root.transparent || root.frosted ? "transparent" : (root.glassy ? root.glassBackground : root.background)
      }

      // Fills a clear or glassy bar with the theme background while the Quake
      // console is down, along the same blend as the text (consoleBlend), so
      // the bar settles as the panel lands and clears as it retracts.
      Rectangle {
        anchors.fill: parent
        color: root.background
        visible: opacity > 0 && (root.transparent || root.glassy)
        opacity: root.consoleBlend
      }

      Rectangle {
        id: movingLight
        property bool glide: false
        readonly property bool tracking: root.frosted && !!barWindow.over && barWindow.over.hovered
            && !barWindow.over.dragSource && !root.barHidden && !root.barDragSource
        readonly property bool held: tracking && barWindow.over.fingerDown
        visible: root.frosted && opacity > .002
        opacity: tracking ? 1 : 0
        height: Math.min(Style.space(25),parent.height-2*root.glassGap-5)
        anchors.verticalCenter: parent.verticalCenter
        radius: height/2
        color: Util.alpha(held ? root.glassFlash : root.glassRim,held ? .23 : .102)
        border.color: Util.alpha(held ? root.glassAccent : root.glassRim,held ? .42 : .175)
        scale: held ? .905 : (tracking ? 1 : .94)
        Behavior on x {
          enabled: movingLight.glide && !Style.reduceMotion
          NumberAnimation { duration: 116; easing.type: Easing.OutCubic }
        }
        Behavior on width {
          enabled: movingLight.glide && !Style.reduceMotion
          NumberAnimation { duration: 116; easing.type: Easing.OutCubic }
        }
        Behavior on color { ColorAnimation { duration: Style.duration(80) } }
        Behavior on border.color { ColorAnimation { duration: Style.duration(80) } }
        Behavior on opacity { NumberAnimation { duration: Style.duration(movingLight.tracking ? 105 : 165); easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Style.duration(movingLight.held ? 55 : 195); easing.type: Easing.OutCubic } }
      }

      Loader {
        anchors.fill: parent
        sourceComponent: root.vertical ? verticalBar : horizontalBar
      }
    }

    PopupWindow {
      id: tooltipWindow

      // Save the last rendered string for the exit, even if its owner is
      // already gone. The popup never intercepts a click below the bar.
      readonly property string message: !root.sessionLocked && root.tooltipShown && root.tooltipTarget !== null
          && root.targetBelongsToWindow(root.tooltipTarget, barWindow) ? root.tooltipText : ""
      property string heldMessage: ""
      onMessageChanged: if (message) heldMessage = message
      property real amount: message && revealed ? 1 : 0
      Behavior on amount {
        id: tooltipMotion
        NumberAnimation { duration: Style.duration(tooltipMotion.targetValue > 0 ? 98 : 72); easing.type: Easing.OutCubic }
      }
      visible: !root.sessionLocked && barWindow.visible && (message !== "" || amount > 0)
      mask: Region {}
      color: "transparent"
      implicitWidth: Math.ceil(tooltipBubble.implicitWidth)
      implicitHeight: Math.ceil(tooltipBubble.implicitHeight)

      // Each show maps a fresh surface at a whole-number scale before Qt receives
      // the output's fractional one. Keep the bubble transparent until it matches the bar.
      readonly property bool scaleReady: visible && Math.round(devicePixelRatio * 120) === Math.round(barWindow.devicePixelRatio * 120)
      property bool revealed: false

      // Only hiding resets it: at a whole-number scale the ratio dips to 1 after the first frame.
      onVisibleChanged: if (!visible) revealed = false
      onScaleReadyChanged: if (scaleReady) Qt.callLater(function() {
        if (tooltipWindow.scaleReady) tooltipWindow.revealed = true
      })

      anchor {
        window: barWindow
        adjustment: PopupAdjustment.Slide
        edges: Edges.Top | Edges.Left
        gravity: Edges.Bottom | Edges.Right
        rect.width: 1
        rect.height: 1

        onAnchoring: {
          var target = root.tooltipTarget
          if (!root.targetBelongsToWindow(target, barWindow)) return

          var popupWidth = tooltipWindow.implicitWidth
          var popupHeight = tooltipWindow.implicitHeight
          var localX = target.width / 2 - popupWidth / 2
          var localY = target.height + 6

          if (root.position === "bottom") {
            localY = -popupHeight - 6
          } else if (root.position === "left") {
            localX = target.width + 6
            localY = target.height / 2 - popupHeight / 2
          } else if (root.position === "right") {
            localX = -popupWidth - 6
            localY = target.height / 2 - popupHeight / 2
          }

          var point = barWindow.contentItem.mapFromItem(target, localX, localY)
          // qmllint disable unresolved-type
          tooltipWindow.anchor.rect.x = Math.round(point.x)
          tooltipWindow.anchor.rect.y = Math.round(point.y)
          // qmllint enable unresolved-type
        }
      }

      BorderSurface {
        id: tooltipBubble
        opacity: tooltipWindow.amount
        scale: .976 + .024*tooltipWindow.amount
        transformOrigin: root.position === "top" ? Item.Top : root.position === "bottom" ? Item.Bottom : root.position === "left" ? Item.Left : Item.Right
        implicitWidth: tooltipLabel.width + Style.space(22)
        implicitHeight: tooltipLabel.height + Style.space(14)
        color: root.frosted ? Qt.tint(Commons.Color.tooltip.background, Qt.alpha(root.glassGlow,.105)) : Commons.Color.tooltip.background
        borderSpec: Border.surfaceSpec("tooltip", "border", Commons.Color.tooltip.border, 1)
        radius: root.frosted ? Math.min(height/2,Style.space(14)) : Style.cornerRadius
        Rectangle {
          visible: root.frosted
          anchors.fill: parent
          anchors.margins: 1
          radius: Math.max(0, parent.radius-1)
          border.color: Qt.alpha(root.glassReflection, .18)
          gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(root.glassReflection,.17) }
            GradientStop { position: .47; color: Qt.alpha(root.glassReflection,.014) }
            GradientStop { position: 1; color: Qt.alpha(root.glassAccent,.085) }
          }
        }
        Text {
          id: tooltipLabel
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: tooltipWindow.message || tooltipWindow.heldMessage
          width: Math.min(implicitWidth, Style.space(440), Math.max(80,(barWindow.screen?.width || 600)-48))
          wrapMode: Text.Wrap
          color: Commons.Color.tooltip.text
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          horizontalAlignment: Text.AlignHCenter
          verticalAlignment: Text.AlignVCenter
        }
      }
    }

    Component {
      id: horizontalBar

      Item {
        anchors.fill: parent

        id: strip
        readonly property real padding: root.frosted ? Style.space(8) : 0
        readonly property real gutter: root.frosted ? Style.space(10) : Style.space(8)
        readonly property real centerStart: centerModules.contentStart
        readonly property real centerEnd: centerStart + centerModules.contentSpan
        // Keep the center at the physical midpoint until a growing neighbor
        // needs the space. Give up the separate rims before reducing type.
        readonly property real outer: gutter + padding
        readonly property real middle: barWindow.centerBesideRight ? notchGroup.implicitWidth : centerModules.contentSpan
        readonly property real used: 2*outer + leftModules.width + middle + rightModules.width
        // On a very small output plan for the larger of the two reveals.
        // Scaling only after hover would move the handle out from under
        // the pointer and could activate the first control by accident.
        readonly property real requiredSpan: {
          let controls=0, tray=0, revealed=0
          for (const slot of root.moduleSlots) {
            if (!slot || slot.window!==barWindow || !slot.activeItem) continue
            if (slot.region==="quick" && !slot.persistent) {
              controls+=Math.ceil(slot.widgetWidth)
              revealed+=slot.alongLength
            } else if (!slot.nested && slot.moduleName==="omarchy.tray" && "drawerExtent" in slot.activeItem) {
              tray+=slot.activeItem.drawerExtent
              revealed+=slot.activeItem.revealExtent
            }
          }
          return used + Math.max(0,Math.max(controls,tray)-revealed)
        }
        readonly property real separation: root.frosted ? 2*padding + Style.space(6) : Style.space(4)
        readonly property bool compact: barWindow.centerBesideRight || requiredSpan + 2*separation > width
        readonly property real clearance: compact ? Style.space(4) : separation

        // Observe the strip passively, including the extra height used
        // as an edge hit target. Never steal widget clicks or bar drags.
        HoverHandler { id: opticsPointer; enabled: root.frosted; blocking: false }
        TapHandler {
          id: opticsPress
          enabled: root.frosted
          acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
          gesturePolicy: TapHandler.DragThreshold
        }
        readonly property bool glassShown: root.frosted && !root.barHidden && !root.sessionLocked
            && !barWindow.underFullscreen && barWindow.visible && barStrip.opacity > 0
        Item {
          anchors.fill: parent
          visible: strip.glassShown

          Lens {
            regionIndex: 0
            pointer: (opticsPointer.point.position.x - x) / Math.max(1,width)
            hot: opticsPointer.hovered && pointer >= 0 && pointer <= 1
            held: hot && opticsPress.pressed
            visible: strip.compact || leftModules.width > 0
            x: strip.gutter
            width: strip.compact ? Math.max(0,strip.width-2*x) : leftModules.width + strip.padding*2
          }
          Lens {
            regionIndex: 1
            pointer: (opticsPointer.point.position.x - x) / Math.max(1,width)
            hot: opticsPointer.hovered && pointer >= 0 && pointer <= 1
            held: hot && opticsPress.pressed
            visible: !strip.compact && centerModules.contentSpan > 0
            x: strip.centerStart - strip.padding
            width: centerModules.contentSpan + strip.padding*2
          }
          Lens {
            regionIndex: 2
            pointer: (opticsPointer.point.position.x - x) / Math.max(1,width)
            hot: opticsPointer.hovered && pointer >= 0 && pointer <= 1
            held: hot && opticsPress.pressed
            visible: !strip.compact && rightModules.width > 0
            x: rightModules.x - strip.padding
            width: rightModules.width + strip.padding*2
          }
        }

        // An unusually full layout can exceed the entire output. Use one
        // uniform fit only in that case. The glass keeps its normal height.
        Item {
          width: Math.max(strip.width, strip.requiredSpan + 2*strip.clearance)
          height: strip.height
          transformOrigin: Item.Left
          scale: BarModel.fitScale(strip.width, width)

          WidgetPool { id: horizontalPool }

          CenterModules {
            id: centerModules
            minimumStart: leftModules.x + leftModules.width + strip.clearance
            maximumEnd: rightModules.x - strip.clearance
            anchors.fill: parent
            window: barWindow
            pool: horizontalPool
            drawn: !barWindow.centerBesideRight
          }

          LeftModules {
            id: leftModules
            window: barWindow
            pool: horizontalPool
            anchors.left: parent.left
            anchors.leftMargin: strip.gutter + strip.padding
            anchors.verticalCenter: parent.verticalCenter
          }

          RightModules {
            window: barWindow
            pool: horizontalPool
            id: rightModules
            anchors.right: parent.right
            anchors.rightMargin: strip.gutter + strip.padding
            anchors.verticalCenter: parent.verticalCenter
          }

          // Where a display notch covers the middle of the bar, the center
          // sections run on just left of the right one. They keep their regions,
          // so settings pushes, drag and drop, and panel routing still address
          // them. The gap lets a drop at the seam land in the section the pointer
          // is nearer to.
          CenterSections {
            id: notchGroup
            window: barWindow
            pool: horizontalPool
            active: barWindow.centerBesideRight
            besideRight: true
            anchors.right: rightModules.left
            anchors.rightMargin: Style.space(4)
            anchors.top: parent.top
            anchors.bottom: parent.bottom
          }
        }
      }
    }

    Component {
      id: verticalBar

      Item {
        anchors.fill: parent

        WidgetPool { id: verticalPool }

        CenterModules {
          anchors.fill: parent
          window: barWindow
          pool: verticalPool
        }

        LeftModules {
          window: barWindow
          pool: verticalPool
          anchors.top: parent.top
          anchors.topMargin: Style.space(8)
          anchors.horizontalCenter: parent.horizontalCenter
        }

        RightModules {
          window: barWindow
          pool: verticalPool
          anchors.bottom: parent.bottom
          anchors.bottomMargin: Style.space(8)
          anchors.horizontalCenter: parent.horizontalCenter
        }
      }
    }
  }

  Component { id: emptyModuleComponent; Item { implicitWidth: 0; implicitHeight: 0; visible: false } }

  component DragGhostPanel: PanelWindow {
    id: ghostWindow

    required property var ghostScreen
    readonly property bool active: !!root.barDragSource && root.sameScreen(root.barDragScreen, ghostScreen)
    readonly property var sourceItem: root.barDragSource ? root.barDragSource.activeItem : null
    readonly property bool poofShown: !!root.barPoof && root.sameScreen(root.barPoof.screen, ghostScreen)

    visible: (active && sourceItem !== null) || poofShown
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "omarchy-bar-drag-ghost"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    anchors {
      top: true
      bottom: true
      left: true
      right: true
    }

    // Visual-only drag feedback. Keep the input region empty so the ghost can
    // sit under the cursor without stealing the MouseArea's active pointer grab.
    mask: Region {}

    // The widget at its size in the bar, outlined like the room it leaves
    // and the room it would land in (DragSpacer).
    Item {
      visible: ghostWindow.active && ghostWindow.sourceItem !== null
      x: Math.round(root.barDragScreenX - root.barDragOffsetX)
      y: Math.round(root.barDragScreenY - root.barDragOffsetY)
      width: root.barDragGhostWidth
      height: root.barDragGhostHeight
      // Pulled past the removal threshold, the ghost shrinks and dims: let
      // go now and the widget poofs away instead of moving.
      scale: root.barDragRemoveArmed ? 0.82 : 1
      opacity: root.barDragRemoveArmed ? 0.55 : 1

      Behavior on scale { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
      Behavior on opacity { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }

      RoomOutline { opacity: root.transparent ? 0.45 : 0.94 }

      Image {
        anchors.fill: parent
        source: root.barDragImageUrl
        fillMode: Image.Stretch
        smooth: true
        opacity: 0.84
      }
    }

    // The puff of smoke a widget pulled off the bar vanishes in. Its ghost
    // pops, swelling as it fades, while a cloud billows out of the space it
    // filled and thins away, throwing off a few specks. The cloud takes the
    // widget's own footprint, so a wide widget leaves a wide cloud, and is
    // laid out afresh for each poof so no two look alike.
    Item {
      id: poof

      // 0 to 1 through the poof. Each part runs on its own stretch of it.
      property real progress: 1
      // The poof playing here, kept through its last frames.
      property var spec: ({ x: 0, y: 0, width: 0, height: 0, image: "", seed: 0 })

      readonly property real spanX: Math.max(Style.spaceReal(16), poof.spec.width / 2)
      readonly property real spanY: Math.max(Style.spaceReal(16), poof.spec.height / 2)
      readonly property real puffSize: Util.clamp(Math.min(poof.spec.width, poof.spec.height) * 1.1, Style.spaceReal(16), Style.spaceReal(34))
      // Room around the puffs at their furthest, so the blur isn't clipped.
      readonly property real margin: puffSize * 1.4 + Style.spaceReal(16)

      // A steady pseudo-random 0 to 1 for part n of this poof.
      function noise(n) {
        var v = Math.sin(n * 12.9898 + poof.spec.seed * 78.233) * 43758.5453
        return v - Math.floor(v)
      }
      // How far along a part starting `from` and ending `to` is.
      function phase(from, to) {
        return Util.clamp((progress - from) / (to - from), 0, 1)
      }
      function outCubic(t) { return 1 - Math.pow(1 - t, 3) }
      function outBack(t) { return 1 + 2.4 * Math.pow(t - 1, 3) + 1.4 * Math.pow(t - 1, 2) }

      visible: ghostWindow.poofShown
      x: Math.round(poof.spec.x)
      y: Math.round(poof.spec.y)

      Connections {
        target: root
        function onBarPoofChanged() {
          if (!root.barPoof || !root.sameScreen(root.barPoof.screen, ghostWindow.ghostScreen)) return
          poof.spec = root.barPoof
          poofAnimation.restart()
        }
      }

      NumberAnimation {
        id: poofAnimation
        target: poof
        property: "progress"
        from: 0
        to: 1
        duration: Style.duration(560)
      }

      // The ghost, picking up as the drag left it.
      Image {
        readonly property real t: poof.outCubic(poof.phase(0, 0.3))

        width: poof.spec.width
        height: poof.spec.height
        x: -width / 2
        y: -height / 2
        source: poof.spec.image
        fillMode: Image.Stretch
        smooth: true
        scale: 0.82 + 0.45 * t
        opacity: 0.84 * 0.55 * (1 - t)
      }

      // Overlapping puffs blurred into one soft cloud, ringed faintly in the
      // bar's background so it reads over light windows and dark alike.
      Item {
        id: cloud

        width: (poof.spanX + poof.margin) * 2
        height: (poof.spanY + poof.margin) * 2
        x: -width / 2
        y: -height / 2
        // Built with the ghost's surface rather than at the release, which
        // would cost the poof its first frames while the effect sets up.
        // Until the poof plays the cloud holds nothing to draw.
        layer.enabled: ghostWindow.visible
        layer.effect: MultiEffect {
          blurEnabled: true
          blur: 0.6
          blurMax: 20
          shadowEnabled: true
          shadowColor: root.background
          shadowBlur: 0.9
          shadowOpacity: 0.7
          shadowHorizontalOffset: 0
          shadowVerticalOffset: 0
        }

        Repeater {
          model: 14

          Rectangle {
            required property int index
            // The first sits in the middle; the rest ring it unevenly.
            readonly property real angle: Math.PI * 2 * (index + poof.noise(index) * 0.7) / 13
            readonly property real reach: index === 0 ? 0 : 0.3 + 0.7 * poof.noise(index + 20)
            readonly property real begin: index === 0 ? 0 : 0.1 * poof.noise(index + 40)
            readonly property real end: 0.82 + 0.18 * poof.noise(index + 60)
            readonly property real t: poof.phase(begin, end)
            // Billows out fast, overshooting a touch, then drifts, rises and
            // swells as it thins, the way smoke spreads.
            readonly property real grow: poof.outBack(Math.min(1, t / 0.4))
            readonly property real size: poof.puffSize * (index === 0 ? 1.25 : 0.6 + 0.55 * poof.noise(index + 80)) * (0.3 + 0.8 * grow + 0.4 * t)
            readonly property real drift: 0.55 + 0.55 * poof.outCubic(t)

            width: size
            height: size
            radius: size / 2
            x: cloud.width / 2 + Math.cos(angle) * poof.spanX * reach * drift - size / 2
            y: cloud.height / 2 + Math.sin(angle) * poof.spanY * reach * drift - Style.spaceReal(10) * poof.outCubic(t) - size / 2
            color: root.barForeground
            // In at once, holding while it billows, thinning away after.
            opacity: Math.min(1, t / 0.08) * (1 - Math.pow(Math.max(0, t - 0.3) / 0.7, 1.4)) * 0.9
          }
        }
      }

      Repeater {
        model: 7

        Rectangle {
          required property int index
          readonly property real angle: Math.PI * 2 * (index + 0.5 + poof.noise(index + 100) * 0.6) / 7
          readonly property real reach: 1.15 + 0.6 * poof.noise(index + 120)
          readonly property real t: poof.phase(0.04, 0.7 + 0.2 * poof.noise(index + 140))
          readonly property real fly: poof.outCubic(t)
          readonly property real size: Style.spaceReal(2) + Style.spaceReal(1.5) * poof.noise(index + 160)

          width: size
          height: size
          radius: size / 2
          x: Math.cos(angle) * (poof.spanX + poof.puffSize * 0.6) * reach * fly - size / 2
          y: Math.sin(angle) * (poof.spanY + poof.puffSize * 0.6) * reach * fly - size / 2
          color: root.barForeground
          opacity: (t > 0 ? 1 : 0) * (1 - t) * 0.9
        }
      }
    }
  }

  component BarMoveGhostPanel: PanelWindow {
    id: moveGhostWindow

    required property var ghostScreen
    visible: root.barMoveActive && root.sameScreen(root.barMoveScreen, ghostScreen)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "omarchy-bar-move-ghost"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    anchors {
      top: true
      bottom: true
      left: true
      right: true
    }

    // Visual-only preview of the candidate edge. Keep the input region empty
    // so the overlay never steals the gesture area's active pointer grab.
    mask: Region {}

    // One fixed-geometry slab per edge, crossfaded on candidate changes.
    // Resizing a single slab between edges repaints mid-transition and
    // flickers; fading between static ones does not.
    Repeater {
      model: ["top", "bottom", "left", "right"]

      BorderSurface {
        id: edgeSlab

        required property string modelData
        readonly property bool edgeVertical: modelData === "left" || modelData === "right"
        readonly property int edgeSize: edgeVertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal

        x: modelData === "right" ? parent.width - edgeSize : 0
        y: modelData === "bottom" ? parent.height - edgeSize : 0
        width: edgeVertical ? edgeSize : parent.width
        height: edgeVertical ? parent.height : edgeSize
        color: root.transparent ? "transparent" : root.background
        borderSpec: Border.flat(root.barForeground, 1)
        visible: opacity > 0
        opacity: root.barMoveCandidate === modelData ? (root.transparent ? 0.45 : 0.7) : 0

        Behavior on opacity {
          NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
        }
      }
    }
  }

  component LeftModules: ModuleList {
    keys: root.layoutWidgets.sections.left
    region: "left"
    fixedEdge: "start"
  }

  component RightModules: ModuleList {
    keys: root.layoutWidgets.sections.right
    region: "right"
    fixedEdge: "end"
  }

  // The gesture area under the whole bar, with the center sections drawn over
  // it in the middle of it.
  component CenterModules: Item {
    id: centerRoot

    property var window: null
    property var pool: null
    // False where a display notch has moved the center sections beside the
    // right one.
    property bool drawn: true

    property real minimumStart: 0
    property real maximumEnd: width
    readonly property real shift: root.vertical || !drawn ? 0
        : Math.max(minimumStart-centerContent.contentStart,
            Math.min(0,maximumEnd-centerContent.contentStart-contentSpan))
    readonly property real contentStart: centerContent.contentStart + shift
    readonly property real contentSpan: centerContent.implicitWidth

    CenterGestureArea { anchors.fill: parent }

    CenterSections {
      id: centerContent
      width: parent.width; height: parent.height
      x: centerRoot.shift
      window: centerRoot.window
      pool: centerRoot.pool
      active: centerRoot.drawn
    }
  }

  // The center box and the two sections hanging off its edges. In the middle
  // of the bar the box is centered, and centerBegin and centerEnd grow away
  // from it. Beside the right section the three run on as one, growing toward
  // the start of the bar. Placed by hand rather than by a Row or Column, which
  // cannot center one child and hang the others off it.
  component CenterSections: Item {
    id: sections

    property var window: null
    property var pool: null
    // Only one set of center sections per bar surface is active; the other
    // shows nothing.
    property bool active: true
    property bool besideRight: false
    readonly property real contentStart: centerBox.x - beginList.width

    implicitWidth: root.vertical ? root.barSize : beginList.width + centerBox.width + endList.width
    implicitHeight: root.vertical ? beginList.height + centerBox.height + endList.height : root.barSize

    ModuleList {
      id: beginList
      keys: sections.active ? root.layoutWidgets.sections.centerBegin : []
      window: sections.active ? sections.window : null
      pool: sections.pool
      region: "centerBegin"
      fixedEdge: "end"
      x: root.vertical ? Math.round((sections.width - width) / 2) : centerBox.x - width
      y: root.vertical ? centerBox.y - height : Math.round((sections.height - height) / 2)
    }

    ModuleList {
      id: endList
      keys: sections.active ? root.layoutWidgets.sections.centerEnd : []
      window: sections.active ? sections.window : null
      pool: sections.pool
      region: "centerEnd"
      fixedEdge: sections.besideRight ? "end" : "start"
      x: root.vertical ? Math.round((sections.width - width) / 2) : centerBox.x + centerBox.width
      y: root.vertical ? centerBox.y + centerBox.height : Math.round((sections.height - height) / 2)
    }

    CenterBox {
      id: centerBox
      window: sections.window
      pool: sections.pool
      active: sections.active
      fixedEdge: sections.besideRight ? "end" : "center"
      crossSize: root.vertical ? sections.width : sections.height
      x: root.vertical ? 0 : (sections.besideRight ? beginList.width : Math.round((sections.width - width) / 2))
      y: root.vertical ? Math.round((sections.height - height) / 2) : 0
    }
  }

  // The middle of the bar: the center section's widgets, centered as one
  // group. Empty, it takes no room and the sections beside it meet in the
  // middle of the bar. During a drag on its bar it is outlined like the
  // widgets, around what it holds, a spacer for the dragged widget included,
  // and empty it shows as a line across the bar. A drop lands in it anywhere
  // within the bar's thickness of its middle (BarModel.centerDropZone).
  component CenterBox: Item {
    id: box

    property var window: null
    property var pool: null
    property bool active: true
    property string fixedEdge: "center"
    // The bar's thickness: the least length along the bar a drop into the
    // box reaches.
    property real crossSize: 0
    readonly property bool dragHere: active && !!root.barDragSource && root.sameWindow(root.barDragWindow, window)
    readonly property bool dropInto: dragHere && root.barDragRegion === "center"
    readonly property real extent: root.vertical ? boxList.height : boxList.width

    width: root.vertical ? crossSize : extent
    height: root.vertical ? extent : crossSize

    Component.onCompleted: root.registerCenterBox(box)
    Component.onDestruction: root.unregisterCenterBox(box)

    ModuleList {
      id: boxList
      keys: box.active ? root.layoutWidgets.sections.center : []
      window: box.active ? box.window : null
      pool: box.pool
      region: "center"
      fixedEdge: box.fixedEdge
      firstEdge: box.fixedEdge === "center" ? "end" : ""
      lastEdge: box.fixedEdge === "center" ? "start" : ""
      x: Math.round((box.width - width) / 2)
      y: Math.round((box.height - height) / 2)
    }

    DropOutline {
      visible: box.dragHere
      length: box.extent
      dropInto: box.dropInto
      x: root.vertical ? Math.round((box.width - across) / 2) : 0
      y: root.vertical ? 0 : Math.round((box.height - across) / 2)
    }
  }

  // The outline of a dragged widget's room, inset from its edges: on the
  // ghost, on the room it leaves, and on the room it would land in.
  component RoomOutline: BorderSurface {
    anchors.fill: parent
    anchors.margins: Style.space(1)
    anchors.topMargin: root.frosted ? root.glassGap + Style.space(2) : Style.space(1)
    anchors.bottomMargin: anchors.topMargin
    color: root.transparent ? "transparent" : Qt.tint(root.background, Qt.alpha(root.glassAccent,.16))
    borderSpec: Border.flat(root.glassRim, 1)
    radius: Math.min(Style.cornerRadius, Math.min(width, height) / 2)
    opacity: root.transparent ? 0.22 : 0.32
  }

  // The outline of a section a drop can go into, the center box or the tray
  // section, during a drag: as wide across the bar as the dragged widget's
  // outline, and `length` along it, or a line where that is nothing.
  component DropOutline: BorderSurface {
    property real length: 0
    property bool dropInto: false
    readonly property real across: Math.max(1, (root.vertical ? root.barDragGhostWidth : root.barDragGhostHeight) - (root.frosted ? root.glassGap + Style.space(3) : Style.space(1)) * 2)

    width: root.vertical ? across : Math.max(1, length)
    height: root.vertical ? Math.max(1, length) : across
    color: "transparent"
    borderSpec: Border.flat(dropInto ? root.glassAccent : root.barForeground, 1)
    radius: Math.min(Style.cornerRadius, Math.min(width, height) / 2)
    opacity: dropInto ? .91 : .27
  }

  // A section's share of the room opened by a drag, with an insertion tick. It lives in the section's model
  // only while the room covers its place, and its length follows the room.
  component DragSpacer: Item {
    id: spacer

    required property var modelData
    property string region: ""
    property var window: null
    readonly property int place: modelData.place
    readonly property var dragged: root.barDragSource
    // How much of the room is open here, along the bar.
    readonly property real length: dragged ? (root.barDragLengths[region + ":" + place] || 0) : 0

    clip: true
    implicitWidth: root.vertical ? (dragged ? dragged.widgetWidth : 0) : length
    implicitHeight: root.vertical ? length : (dragged ? dragged.widgetHeight : 0)
    Layout.preferredWidth: implicitWidth
    Layout.preferredHeight: implicitHeight
    Layout.alignment: Qt.AlignLeft | Qt.AlignTop

    Component.onCompleted: root.registerDragSpacer(spacer)
    Component.onDestruction: root.unregisterDragSpacer(spacer)

    Rectangle {
      anchors.centerIn: parent
      height: root.vertical ? Style.space(2) : Style.space(17)
      width: root.vertical ? Style.space(17) : Style.space(2)
      radius:Style.space(1)
      opacity: .89
      color:Qt.tint("#f4f8ff",Qt.alpha(root.glassAccent,.58))
    }
  }

  component CenterGestureArea: MouseArea {
    id: gestureArea

    property bool dragging: false
    property bool suppressClick: false
    property real pressedX: 0
    property real pressedY: 0
    readonly property real dragThreshold: Style.space(4)

    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: dragging ? Qt.ClosedHandCursor : Qt.ArrowCursor
    pressAndHoldInterval: 200

    function startDrag(x, y) {
      if (dragging) return
      dragging = true
      root.beginBarMove(root.targetWindow(gestureArea))
      var scenePoint = gestureArea.mapToItem(null, x, y)
      root.updateBarMove(root.windowScreenPoint(scenePoint, root.barMoveWindow))
    }

    onPressed: function(mouse) {
      dragging = false
      suppressClick = false
      pressedX = mouse.x
      pressedY = mouse.y
    }

    onPressAndHold: function(mouse) {
      // A widget above us propagates its composed press-and-hold down here without
      // ever handing over the grab, so we'd get no release or cancel to end the move.
      if (!gestureArea.pressed || mouse.button !== Qt.LeftButton) return
      startDrag(mouse.x, mouse.y)
    }

    onPositionChanged: function(mouse) {
      if (!(mouse.buttons & Qt.LeftButton)) return

      if (!dragging) {
        var distance = Math.abs(mouse.x - pressedX) + Math.abs(mouse.y - pressedY)
        if (distance < dragThreshold) return
        startDrag(mouse.x, mouse.y)
        return
      }

      var scenePoint = gestureArea.mapToItem(null, mouse.x, mouse.y)
      root.updateBarMove(root.windowScreenPoint(scenePoint, root.barMoveWindow))
    }

    onReleased: function(mouse) {
      if (!dragging) return
      dragging = false
      suppressClick = true
      root.finishBarMove()
      mouse.accepted = true
    }

    onCanceled: {
      dragging = false
      suppressClick = false
      root.clearBarMove()
    }

    onClicked: function(mouse) {
      if (!suppressClick && mouse.button === Qt.RightButton) { root.customize(gestureArea); mouse.accepted=true; return }
      if (suppressClick) {
        suppressClick = false
        mouse.accepted = true
      }
    }

    onDoubleClicked: function(mouse) {
      if (suppressClick) {
        suppressClick = false
        return
      }
      if (mouse.button === Qt.LeftButton) {
        root.cycleBackground()
        mouse.accepted = true
      }
    }
  }

  // A layout rather than a Row or Column: sizes drive it, so spacers and a
  // folding dragged widget move their neighbours as they grow and shrink,
  // and it keeps placing a widget folded to nothing where it left.
  component ModuleList: GridLayout {
    id: moduleListRoot

    // A covered Wayland surface can stop receiving frames. The clock,
    // weather and pinned indicators can still resize, leaving the next
    // slot at its old position. Coalesce one layout pass for this section
    // while locked. Normal animation stays on Qt's frame schedule.
    function alignWhileLocked() {
      if (!root.retiring && root.sessionLocked) ensurePolished()
    }

    // The widgets the list shows, by their keys (root.layoutWidgets).
    property var keys: []
    property string region: ""
    property var disclosure: null
    // The edge of each module that stays put when the module grows: the side
    // this list is anchored by. The centered box grows both ways.
    property string fixedEdge: "center"
    // The edges the first and last of several modules grow from instead, if
    // not the list's own: the centered box's outer modules grow away from the
    // middle of the bar, as centerBegin's and centerEnd's do
    // (BarModel.slotEdge).
    property string firstEdge: ""
    property string lastEdge: ""
    // The bar surface the list is drawn on, where a drag opens room in it.
    // Null for a list that isn't drawn.
    property var window: null
    // The bar surface's widgets, which the list's slots show (WidgetPool).
    property var pool: null
    // Kept between updates, so a row stays the same object for as long as it
    // is shown (BarModel.sectionRows).
    property var rowMemo: ({})
    readonly property var listRows: BarModel.sectionRows(keys, root.sectionSpacers(region, window), rowMemo)

    visible: listRows.length > 0
    flow: root.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
    rowSpacing: 0
    columnSpacing: 0

    Repeater {
      // Keyed rows, so a config change or a drag only adds, moves and removes
      // the slots and spacers that changed. A list makes no slots while it is
      // hidden, where they would hold their widgets out of sight, or before it
      // has the pool its slots take their widgets from, as the tray's drawer
      // section until its slot hands it one.
      model: ScriptModel {
        objectProp: "key"
        values: moduleListRoot.visible && moduleListRoot.pool ? moduleListRoot.listRows : []
      }

      delegate: DelegateChooser {
        role: "kind"

        DelegateChoice {
          roleValue: "spacer"

          DragSpacer {
            region: moduleListRoot.region
            window: moduleListRoot.window
          }
        }

        DelegateChoice {
          ModuleSlot {
            required property var modelData
            onAlongLengthChanged: {
              if (root.sessionLocked && !root.retiring) Qt.callLater(moduleListRoot.alignWhileLocked)
            }
            disclosure: moduleListRoot.disclosure
            widgetKey: modelData.key
            region: moduleListRoot.region
            fixedEdge: BarModel.slotEdge(moduleListRoot.keys.length, moduleListRoot.keys.indexOf(modelData.key), moduleListRoot.fixedEdge, moduleListRoot.firstEdge, moduleListRoot.lastEdge)
            pool: moduleListRoot.pool
            window: moduleListRoot.window
          }
        }
      }
    }
  }

  // The tray section's list, which the tray's slot draws inside the tray's
  // drawer and hands its bar surface's pool and window.
  Component {
    id: quickSectionComponent
    ModuleList {
      keys: root.layoutWidgets.sections.quick
      region: "quick"
    }
  }

  Component {
    id: traySectionComponent

    ModuleList {
      keys: root.layoutWidgets.sections.tray
      region: "tray"
    }
  }

  // A bar surface's widgets: one for each entry in the layout, under the key
  // it keeps wherever it moves (root.layoutWidgets), and lent to the slot
  // that shows it in whichever section that is. A widget moved to another
  // section goes from the slot it leaves to the one made for it there,
  // rather than being built again. Between the two, as one section's list
  // lets go of it and the other's takes it up, it waits here, out of sight
  // and out of the pointer's way. It goes when its entry leaves the layout,
  // and with its bar surface.
  component WidgetPool: Item {
    id: widgetPool

    // Key -> its WidgetHost, and the ModuleSlot showing it.
    property var hosts: ({})
    property var slots: ({})

    width: 0
    height: 0
    clip: true

    // A slot for a key takes its widget, from the pool or from the slot that
    // had it, whichever of the two lists changes first.
    function claim(slot) {
      var key = slot.widgetKey
      var last = slots[key]
      if (last && last !== slot) last.host = null
      slots[key] = slot
      var host = hosts[key] || null
      slot.host = host
      if (host) host.owner = slot
    }

    function release(slot) {
      var key = slot.widgetKey
      if (slots[key] !== slot) return
      delete slots[key]
      slot.host = null
      if (hosts[key]) hosts[key].owner = null
    }

    function addHost(host) {
      hosts[host.key] = host
      var slot = slots[host.key] || null
      host.owner = slot
      if (slot) slot.host = host
    }

    function removeHost(host) {
      if (hosts[host.key] !== host) return
      delete hosts[host.key]
      var slot = slots[host.key]
      if (slot) slot.host = null
    }

    // Keys alone, in a fixed order: a widget's row never moves or changes,
    // and is added and removed with its entry.
    Instantiator {
      model: ScriptModel { values: root.layoutWidgets.keys }
      delegate: WidgetHost { pool: widgetPool }
    }
  }

  // One widget on a bar surface, loaded from its entry, and drawn in the slot
  // that holds it (WidgetPool). It hands the widget its settings, the bar,
  // and the edge its slot's section grows from.
  component WidgetHost: Item {
    id: host

    required property string modelData
    property var pool: null
    readonly property string key: modelData
    readonly property var entry: root.layoutWidgets.entries[key] || null
    // The slot showing it, set by the pool; null while it waits there.
    property var owner: null
    // Whether a slot has held it yet. The widget is loaded only then, so it
    // knows the edge its section grows from before it has a bar.
    property bool placed: false
    readonly property bool dragSource: !!owner && owner.dragSource
    // The edge it grows from, as the slot that last held it says.
    property string fixedEdge: "center"
    // Whether that slot is in the tray's drawer.
    property bool inTraySection: false
    // Whether a fullscreen window covers this widget's bar surface.
    readonly property bool underFullscreen: !!owner && !!owner.window && !!owner.window.underFullscreen
    readonly property string moduleName: root.entryId(entry)
    readonly property var moduleSettings: root.entrySettings(entry)
    readonly property string customType: root.customModuleType(entry)
    readonly property var registryMetadata: root.barWidgetRegistry.metadataFor(root.canonicalWidgetId(moduleName))
    readonly property bool firstParty: registryMetadata && registryMetadata.firstParty === true
    readonly property string pluginApiId: registered ? root.canonicalWidgetId(moduleName) : "bar-entry:" + moduleName
    // Re-evaluate when the registry mutates (Component reference changes,
    // plugin enabled/disabled, etc.). Reading the `widgets` property creates
    // the binding dependency — the wrapped function call alone wouldn't.
    readonly property var registryComponent: {
      var w = root.barWidgetRegistry.widgets
      if (customType) return null
      var registryName = root.canonicalWidgetId(moduleName)
      return w[registryName] ? w[registryName].component : null
    }
    readonly property bool qmlCustom: customType === "qml"
    readonly property bool commandCustom: customType === "command"
    readonly property bool registered: registryComponent !== null
    readonly property var activeItem: {
      if (registered) return registryLoader.item
      if (qmlCustom) return qmlLoader.item
      return componentLoader.item
    }
    readonly property real widgetWidth: activeItem && activeItem.visible ? (root.vertical ? root.barSize : activeItem.implicitWidth) : 0
    readonly property real widgetHeight: activeItem && activeItem.visible ? activeItem.implicitHeight : 0

    parent: owner ? owner.widgetHolder : pool
    width: widgetWidth
    height: widgetHeight
    onWidgetWidthChanged: root.noteWidgetsMoved()
    onWidgetHeightChanged: root.noteWidgetsMoved()

    Component.onCompleted: {
      if (pool) pool.addHost(host)
      root.registerWidgetHost(host)
    }
    Component.onDestruction: {
      if (pool) pool.removeHost(host)
      root.unregisterWidgetHost(host)
    }

    // Waiting in the pool, it keeps the edge it had, so a widget handed from
    // one section to another hears only of the edge it lands with.
    onOwnerChanged: {
      root.noteWidgetsMoved()
      if (!owner) {
        unplaced.restart()
        return
      }
      fixedEdge = owner.fixedEdge
      inTraySection = owner.nested
      placed = true
    }
    // One no slot takes up again by the time the update is over, as one in
    // the tray's drawer while the tray is off the bar, is unloaded rather
    // than left running where nothing shows it, and loaded again when a slot
    // holds it.
    Timer {
      id: unplaced
      interval: 0
      onTriggered: if (!host.owner) host.placed = false
    }
    Connections {
      target: host.owner
      function onFixedEdgeChanged() { host.fixedEdge = host.owner.fixedEdge }
    }

    Loader {
      id: componentLoader
      active: host.placed && !host.qmlCustom && !host.registered
      sourceComponent: host.commandCustom ? customCommandModuleComponent : emptyModuleComponent
      width: host.widgetWidth
      height: host.widgetHeight
      opacity: host.dragSource ? 0.22 : 1.0
      onLoaded: {
        host.injectProps()
        Qt.callLater(host.injectProps)
      }
    }

    Loader {
      id: registryLoader
      active: host.placed && host.registered
      // Use the tray shipped with this bar for its reveal geometry. Keep
      // the existing entry, infrastructure, app actions and pin preferences.
      sourceComponent: !host.registered ? null : host.moduleName === "omarchy.tray" ? glassTray
        : host.moduleName === "fibly.indicators" && host.moduleSettings.modular === true ? glassQuick
        : host.moduleName === "omarchy.audio" ? glassAudio
        : host.moduleName === "omarchy.power" ? glassPower
        : host.moduleName === "omarchy.clock" ? glassClock : host.registryComponent
      width: host.widgetWidth
      height: host.widgetHeight
      opacity: host.dragSource ? 0.22 : 1.0
      onLoaded: {
        host.injectProps()
        Qt.callLater(host.injectProps)
      }
    }

    Loader {
      id: qmlLoader
      active: host.placed && host.qmlCustom
      source: host.qmlCustom ? root.customModuleSource(host.entry) : ""
      width: host.widgetWidth
      height: host.widgetHeight
      opacity: host.dragSource ? 0.22 : 1.0
      onLoaded: {
        host.injectProps()
        Qt.callLater(host.injectProps)
      }
    }

    Connections {
      target: host.activeItem && (host.moduleName === "fibly.resources" || host.moduleSettings.modular === true) ? host.activeItem : null
      ignoreUnknownSignals: true
      function onCustomize() { root.customize(host.activeItem) }
    }
    onActiveItemChanged: Qt.callLater(injectProps)
    onModuleSettingsChanged: injectProps()
    onFixedEdgeChanged: injectProps()
    onInTraySectionChanged: injectProps()
    onUnderFullscreenChanged: injectProps()

    function injectProps() {
      var target = activeItem
      if (!target) return
      // Native keyboard panels are non-visual children of their widgets.
      // Match the fitted cards' 10px gutter without changing popup contents.
      if (firstParty && target instanceof Panel) {
        for (const panel of target.data) {
          if (panel instanceof KeyboardPanel && panel.owner === target)
            panel.margin = Qt.binding(() => Math.max(Style.gapsOut, Style.space(10)))
        }
      }
      // Ahead of bar: a widget can start laying itself out the moment it has
      // a bar, as the indicators do by reporting which are already active.
      if ("fixedEdge" in target) target.fixedEdge = fixedEdge
      if ("inTraySection" in target) target.inTraySection = inTraySection
      if ("bar" in target) target.bar = firstParty
        ? root : root.pluginBarApiFor(pluginApiId, moduleName, registered)
      if ((moduleName === "fibly.media-preview" || moduleName === "fibly.sidecast" || moduleName === "fibly.resources")
          && "glassComponent" in target && "glassTint" in target && target.glassComponent !== glassPopup) {
        target.glassTint = Qt.binding(() => root.glassAccent)
        target.glassComponent = glassPopup
      }
      if (moduleName === "fibly.indicators" && "drawerRegion" in target) {
        target.editing = Qt.binding(() => root.traySectionDragActive)
        target.pinned = Qt.binding(() => !!root.activePopout && root.popoutSectionOf(root.activePopout) === "quick")
      }
      if (moduleName === "fibly.indicators" && "statusActions" in target)
        target.statusActions = statusActions
      if ("moduleName" in target) target.moduleName = moduleName
      if ("settings" in target) target.settings = moduleSettings
      if ("underFullscreen" in target && ((registered && firstParty) || target.acceptsUnderFullscreen === true))
        target.underFullscreen = underFullscreen
    }

    Component {
      id: customCommandModuleComponent
      CustomCommandModule { entry: host.entry }
    }
  }

  // A widget's place in its section. It shows the widget its bar surface
  // keeps under its key, lent by the pool (WidgetPool), is sized by it, and
  // takes the pointer: clicks, the open-panel mark, and drags.
  component ModuleSlot: Item {
    id: slot

    property string widgetKey: ""
    property string region: ""
    property string fixedEdge: "center"
    property var pool: null
    // The bar surface its section is drawn on.
    property var window: null
    // The widget, while the slot holds it (WidgetPool.claim).
    property var host: null
    readonly property var entry: host ? host.entry : null
    readonly property string moduleName: host ? host.moduleName : ""
    readonly property var activeItem: host ? host.activeItem : null
    readonly property bool hovered: moduleHover.hovered
    readonly property bool dragSource: root.barDragSource === slot
    // A widget let go of past the removal threshold leaves the bar the
    // moment its poof starts, though its entry stays in the layout until
    // the poof has played.
    readonly property bool removalPending: root.isPendingRemoval(widgetKey)
    readonly property bool panelOpen: root.activePopout === slot.activeItem
    // Modules bigger than the mark they want (a text label in a padded slot,
    // a multi-line stack on a vertical bar) can say how long the open-panel
    // dot should be along the bar, so it tracks what the module paints
    // instead of a fraction of whatever slot it happens to fill.
    readonly property real panelIndicatorExtent: {
      var mark = panelIndicatorItem
      if (mark) return Math.max(Style.space(10), Math.round((root.vertical ? mark.height : mark.width) * 0.55))
      var key = root.vertical ? "openPanelIndicatorHeight" : "openPanelIndicatorWidth"
      var hint = activeItem && key in activeItem ? activeItem[key] : undefined
      if (hint !== undefined && hint !== null && hint > 0) return Math.round(hint)
      return Math.max(Style.space(10), Math.round((root.vertical ? slot.widgetHeight : slot.widgetWidth) * 0.55))
    }
    // A module holding several things a panel can open from (the tray's
    // icons) names the one whose panel is open, and the mark sits under it
    // rather than under the middle of the module.
    readonly property Item panelIndicatorItem: activeItem && "openPanelIndicatorItem" in activeItem ? activeItem.openPanelIndicatorItem : null
    readonly property real panelIndicatorCenter: {
      var mark = panelIndicatorItem
      if (!mark) return (root.vertical ? widgetArea.height : widgetArea.width) / 2
      // A menu opened while the drawer is still sliding open moves with it;
      // mapToItem alone would not re-run as the item moves.
      var reveal = "revealProgress" in activeItem ? activeItem.revealProgress : 0
      var point = mark.mapToItem(widgetArea, mark.width / 2, mark.height / 2)
      return root.vertical ? point.y : point.x
    }
    // The tray, or a clone of it, hosts the tray section in its drawer; one
    // inside the drawer does not, so the section never holds itself.
    readonly property bool nested: region === "tray" || region === "quick"
    readonly property bool hostsTraySection: !nested && !!activeItem && "sectionHost" in activeItem
    readonly property string drawerRegion: hostsTraySection && "drawerRegion" in activeItem ? activeItem.drawerRegion : "tray"
    property var disclosure: null
    // Keep active status warnings in view, including when the popout folds.
    // The expanded list is always in the exact user-defined order.
    readonly property bool persistent: !!activeItem && moduleName === "fibly.indicators" && !!activeItem.statusVisible
    readonly property real unfold: region==="quick" && disclosure && !persistent ? disclosure.revealProgress : 1
    readonly property real fadeIn: Math.max(0,Math.min(1,(unfold-.32)/.68))
    enabled: unfold > .72 || dragSource
    // Its drawer section is outlined while a widget that could go in it is
    // dragged on this bar, as the center box is.
    readonly property bool traySectionShown: hostsTraySection && root.traySectionDragActive && root.sameWindow(root.barDragWindow, window)
    // A drop now would land in its drawer section, so the whole tray lights up.
    readonly property bool trayDropInto: traySectionShown && root.barDragRegion === drawerRegion
    // The part of the section the drawer shows, in the slot's widget area,
    // or null while the drawer hides all of it (the tray's sectionShown).
    readonly property var traySectionGeometry: {
      var shown = hostsTraySection ? activeItem.sectionShown : null
      if (!shown) return null
      return { x: holder.x + shown.x, y: holder.y + shown.y, width: shown.width, height: shown.height }
    }
    // Where the section is now, for a drop: as traySectionGeometry, or for a
    // tray cloned before trays said how much of it shows, the whole section.
    function traySectionNow() {
      if (!hostsTraySection) return null
      if ("sectionShown" in activeItem) return traySectionGeometry
      var area = activeItem.sectionHost
      if (!area) return null
      var point = area.mapToItem(widgetArea, 0, 0)
      return { x: point.x, y: point.y, width: area.width, height: area.height }
    }

    function traySectionContains(x, y) {
      var area = hostsTraySection ? activeItem.sectionHost : null
      if (!area || !area.visible || area.width <= 0 || area.height <= 0) return false
      var point = slot.mapToItem(area, x, y)
      return point.x >= 0 && point.y >= 0 && point.x <= area.width && point.y <= area.height
    }
    readonly property real widgetWidth: host ? host.widgetWidth : 0
    readonly property real widgetHeight: host ? host.widgetHeight : 0
    // Its length along the bar. The dragged widget keeps its place's share
    // of the room: all of it until the room moves away.
    readonly property real alongLength: removalPending ? 0 : dragSource
      ? (root.barDragLengths[root.barDragHome] || 0)
      : Math.round(unfold * (root.vertical ? widgetHeight : widgetWidth))

    // Where the dragged widget lands when it goes back where it was.
    readonly property Item widgetRoom: widgetArea
    // Where the pool puts the widget.
    readonly property Item widgetHolder: holder
    // The section's layout sizes the slot by these, and lines slots up at
    // their start across the bar rather than centering them.
    // Handed to it as preferred sizes, since a layout left to read a size
    // that drops from a fraction of a pixel to nothing keeps the old size,
    // leaving a hole where a widget hid itself.
    implicitWidth: root.vertical ? widgetWidth : alongLength
    implicitHeight: root.vertical ? alongLength : widgetHeight
    Layout.preferredWidth: implicitWidth
    Layout.preferredHeight: implicitHeight
    Layout.alignment: Qt.AlignLeft | Qt.AlignTop
    z: modulePointer.dragging ? 100 : 0

    Component.onCompleted: {
      if (pool) pool.claim(slot)
      root.registerModuleSlot(slot)
    }
    Component.onDestruction: {
      // Later, since a slot goes while its section's model is being changed,
      // which the drag's room feeds.
      if (root.barDragSource === slot) Qt.callLater(root.clearBarDrag)
      if (pool) pool.release(slot)
      root.unregisterModuleSlot(slot)
    }

    HoverHandler { id: moduleHover; blocking: false }
    readonly property bool fingerDown: modulePointer.pressed && !modulePointer.dragging
    onHoveredChanged: {
      if (hovered && window && typeof window.followHighlight === "function") window.followHighlight(slot)
    }
    onWidgetWidthChanged: {
      if (!root.retiring && hovered && !hostsTraySection && moduleName !== "fibly.indicators" && window && typeof window.followHighlight === "function") Qt.callLater(function() {
        if (slot.hovered && slot.window && typeof slot.window.followHighlight === "function") slot.window.followHighlight(slot)
      })
    }

    // The widget at its own size. Lifted out by a drag, it folds away with
    // its room.
    Item {
      id: widgetArea

      width: root.vertical ? slot.widgetWidth : slot.alongLength
      height: root.vertical ? slot.alongLength : slot.widgetHeight
      clip: slot.dragSource || slot.removalPending || slot.unfold < 1
      opacity: slot.fadeIn*(2-slot.fadeIn)

      RoomOutline { visible: slot.dragSource }

      Rectangle {
        id: selectedPill
        anchors.centerIn: parent
        width: Math.max(0, parent.width - 2)
        height: Math.max(0, Math.min(parent.height-2*root.glassGap-5, Style.space(25)))
        radius: height/2
        visible: root.frosted && opacity > .002
        opacity: root.frosted && slot.panelOpen && !slot.hostsTraySection && !!slot.activeItem && !slot.dragSource ? 1 : 0
        color: Util.alpha(root.glassFlash,.13)
        border.color: Util.alpha(root.glassAccent,.26)
        Behavior on opacity { NumberAnimation { duration: Style.duration(145); easing.type: Easing.OutCubic } }
      }

      // The whole tray, lit while a drop would land in its drawer section and
      // dark again the moment the pointer takes the widget out, so in and out
      // of the tray read at a glance. Under the icons, so they stay crisp.
      DropOutline {
        visible: slot.trayDropInto
        length: root.vertical ? parent.height : parent.width
        dropInto: true
        color: Util.alpha(Commons.Color.accent, 0.15)
        x: root.vertical ? Math.round((parent.width - across) / 2) : 0
        y: root.vertical ? 0 : Math.round((parent.height - across) / 2)
      }

      // Folding away under a drag, the slot keeps the widget centred, like
      // the copy in the room it opens (DragSpacer).
      Item {
        id: holder
        scale: slot.unfold < 1 ? .75 + .25*slot.unfold : 1
        anchors.centerIn: parent
        width: slot.widgetWidth
        height: slot.widgetHeight
      }

      // The tray section's outline, as the center box's: around what it
      // holds, the room for the dragged widget included, or a line where it
      // holds nothing. Drawn over the tray rather than in its drawer, whose
      // clip would hide an empty section's line. Faint until a drop would
      // land in it; then the whole tray's highlight takes over.
      DropOutline {
        readonly property var section: slot.traySectionGeometry || { x: 0, y: 0, width: 0, height: 0 }

        visible: slot.traySectionShown && !slot.trayDropInto && !!slot.traySectionGeometry
        length: root.vertical ? section.height : section.width
        x: root.vertical ? Math.round((parent.width - across) / 2) : section.x
        y: root.vertical ? section.y : Math.round((parent.height - across) / 2)
        z: 40
      }

      Rectangle {
        id: openPanelIndicator

        readonly property int inset: Style.space(2) + root.glassGap

        visible: opacity > 0
        opacity: slot.panelOpen && !slot.dragSource ? 0.9 : 0
        color: root.frosted ? root.glassAccent : Commons.Color.accent
        radius: Math.min(width, height) / 2
        width: root.vertical ? Style.space(2) : slot.panelIndicatorExtent * (root.frosted ? .22 + .87*opacity : 1)
        height: root.vertical ? slot.panelIndicatorExtent : Style.space(2)
        // The mark sits on the module's inner edge — the one facing the
        // desktop — so it underlines a top bar, overlines a bottom one, and
        // points inward from a left or right one. It reads as pointing at the
        // panel that opens on that side.
        // Snap toward the start of the slot, matching native glyph rendering.
        x: root.vertical
          ? (root.position === "left" ? parent.width - width - inset : inset)
          : Math.floor(slot.panelIndicatorCenter - width / 2)
        y: root.vertical
          ? Math.floor(slot.panelIndicatorCenter - height / 2)
          : (root.position === "top" ? parent.height - height - inset : inset)
        z: 50

        Behavior on opacity {
          NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
        }
      }
    }

    // The tray section's widgets, drawn inside the tray's drawer. They are
    // ordinary module slots of their own region, so they open panels, drag
    // and keep settings the way widgets on the bar do.
    // Built through a Component outside ModuleSlot: a module list holds
    // module slots, so one declared in here would make the types a cycle.
    Loader {
      id: traySectionLoader
      readonly property Item host: slot.hostsTraySection ? slot.activeItem.sectionHost : null
      parent: host || slot
      active: !!host
      sourceComponent: slot.drawerRegion === "quick" ? quickSectionComponent : traySectionComponent
    }
    Binding { target: traySectionLoader.item; property: "disclosure"; value: slot.drawerRegion==="quick" ? slot.activeItem : null }
    Binding { target: traySectionLoader.item; property: "window"; value: slot.window }
    Binding { target: traySectionLoader.item; property: "pool"; value: slot.pool }
    // Its widgets grow from the edge the tray anchors the section by.
    Binding { target: traySectionLoader.item; property: "fixedEdge"; value: slot.hostsTraySection && slot.activeItem.sectionEdge || "center" }

    MouseArea {
      id: modulePointer

      property bool dragging: false
      property bool suppressClick: false
      // This area sits over the slot's widget and takes its press, so the
      // widget never sees itself held; it's told, for its press feedback.
      property var heldTarget: null
      property var pressedTarget: null
      property real pressedX: 0
      property real pressedY: 0
      readonly property bool canReorder: root.shell && typeof root.shell.mutateShellConfig === "function"
      readonly property real dragThreshold: Style.space(4)

      anchors.fill: parent
      acceptedButtons: Qt.LeftButton
      // Sized by the widget, not the slot, which a drag can shrink to nothing
      // under the pointer that holds it.
      enabled: slot.visible && slot.widgetWidth > 0 && slot.widgetHeight > 0
      propagateComposedEvents: true
      // Only the hovered slot needs the hit test; without the guard every
      // slot on every monitor re-ran it on each click target change.
      cursorShape: moduleHover.hovered && root.moduleClickTargetAt(slot, moduleHover.point.position.x, moduleHover.point.position.y) ? Qt.PointingHandCursor : Qt.ArrowCursor
      // Do not assign drag.target here: the section's layout places
      // ModuleSlot, and moving slot.x/slot.y by hand fights it. The ghost
      // follows the pointer instead.

      onPressed: function(mouse) {
        // A press on a widget in the tray's drawer belongs to that widget's
        // own slot, underneath this one, so it drags that widget, not the tray.
        if (slot.traySectionContains(mouse.x, mouse.y)
            || (slot.hostsTraySection && !root.moduleClickTargetAt(slot, mouse.x, mouse.y))) {
          mouse.accepted = false
          return
        }
        dragging = false
        suppressClick = false
        pressedX = mouse.x
        pressedY = mouse.y
        // Focus returning to a desktop window can cancel the release of a
        // press on a closing panel. Reverse only that panel on press. Other
        // controls still commit on release after drag and hit testing.
        const widget = slot.activeItem
        if (!root.activePopout && root.hasGlassCard(widget) && "open" in widget && "glassPanel" in widget && !!widget.glassPanel
            && !widget.opened && widget.glassPanel.backingWindowVisible
            && !widget.glassPanel.open && !root.sessionLocked) {
          pressedTarget = null
          suppressClick = true
          widget.open()
          return
        }
        pressedTarget = root.moduleClickTargetAt(slot, mouse.x, mouse.y)
        hold(pressedTarget, mouse.button)
        root.finishBarSettle()
        root.clearBarDrag()
      }

      function hold(target, button) {
        if (heldTarget && heldTarget !== target && "heldButtons" in heldTarget) heldTarget.heldButtons = Qt.NoButton
        heldTarget = target && "heldButtons" in target ? target : null
        if (heldTarget) heldTarget.heldButtons = button
      }

      onPositionChanged: function(mouse) {
        if (suppressClick || !canReorder || !(mouse.buttons & Qt.LeftButton)) return

        var distance = Math.abs(mouse.x - pressedX) + Math.abs(mouse.y - pressedY)
        if (distance >= dragThreshold) {
          if (!dragging) root.beginBarDrag(slot, pressedX, pressedY)
          dragging = true
          hold(null)
          root.hideTooltip(slot.activeItem)
        }

        // A drag let go of from elsewhere (onLayoutWidgetsChanged) stays let
        // go of until the button comes up.
        if (dragging && root.barDragSource === slot) {
          var scenePoint = slot.mapToItem(null, mouse.x, mouse.y)
          var screenPoint = root.barDragScreenPoint(scenePoint)
          root.barDragSceneX = scenePoint.x
          root.barDragSceneY = scenePoint.y
          root.barDragScreenX = screenPoint.x
          root.barDragScreenY = screenPoint.y

          var drop = root.moduleDropAtScene(scenePoint, slot)
          root.barDragTarget = drop
          root.moveDragRoom(drop)
          root.setBarDragRemoveArmed(!drop && root.moduleRemoveDistance(screenPoint) >= root.barDragRemoveDistance)
        }
      }

      onReleased: function(mouse) {
        if (suppressClick && !pressedTarget) {
          mouse.accepted = true
          return
        }
        var wasDragging = dragging
        const started = pressedTarget
        pressedTarget = null
        hold(null)

        dragging = false

        if (wasDragging) {
          suppressClick = true
          if (root.barDragSource === slot && root.barDragRemoveArmed) root.removeBarDrag(slot)
          else if (root.barDragSource === slot) root.settleBarDrag(slot)
          mouse.accepted = true
        } else {
          root.clearBarDrag()
          // Qt can fold a second tap into a double click, skipping onClicked.
          // A complete release on the original control is exactly one action.
          // Recheck the hit box in case the drawer moved during the press.
          suppressClick = started !== null
          mouse.accepted = suppressClick
          if (started && mouse.x >= 0 && mouse.x < width && mouse.y >= 0 && mouse.y < height
              && started === root.moduleClickTargetAt(slot,mouse.x,mouse.y)) {
            const prior = root.activePopout
            started.triggerPress(mouse.button)
            // Give a newly opened popup the handoff first. Plain actions,
            // including workspace changes, can then dismiss a local panel.
            if (prior && prior === root.activePopout && prior !== slot.activeItem
                && root.hasGlassCard(prior))
              prior.close()
          }
        }
      }

      onCanceled: {
        dragging = false
        suppressClick = false
        pressedTarget = null
        hold(null)
        root.clearBarDrag()
      }

      onDoubleClicked: function(mouse) {
        // Consume a button's double-click before it reaches the bar's
        // background gesture. The release above still handles the action.
        mouse.accepted = !!pressedTarget || suppressClick
      }
      onClicked: function(mouse) {
        mouse.accepted = suppressClick
        suppressClick = false
      }
    }
  }

  component CustomCommandModule: WidgetButton {
    id: customRoot

    required property var entry
    // Writable, as on any widget: its host hands it the same values.
    property string moduleName: root.entryId(entry)
    property var settings: root.entrySettings(entry)
    property string outputText: ""
    property string outputTooltip: ""
    property bool outputActive: false

    function setting(name, fallback) {
      var value = settings ? settings[name] : undefined
      return value === undefined || value === null ? fallback : value
    }

    function update(raw) {
      var data = Util.parseModuleJson(raw)
      var klass = data.class || data.alt || ""

      outputText = data.text || String(raw || "").trim()
      outputTooltip = data.tooltip || String(setting("tooltip", ""))
      outputActive = klass === "active" || (Array.isArray(klass) && klass.indexOf("active") !== -1)
    }

    bar: root
    text: outputText || String(setting("text", ""))
    tooltipText: outputTooltip || String(setting("tooltip", ""))
    active: outputActive
    keepSpace: setting("keepSpace", false) === true
    horizontalMargin: Number(setting("horizontalMargin", 7.5))
    verticalPadding: Number(setting("verticalPadding", 6))
    fontSize: Number(setting("fontSize", 12))

    onPressed: function(button) {
      var command = ""
      if (button === Qt.RightButton)
        command = String(setting("onRightClick", ""))
      else if (button === Qt.MiddleButton)
        command = String(setting("onMiddleClick", ""))
      else
        command = String(setting("onClick", ""))

      if (command) root.run(command)
    }

    Process {
      id: customProc
      command: ["bash", "-lc", String(customRoot.setting("exec", ""))]
      stdout: StdioCollector {
        waitForEnd: true
        onStreamFinished: customRoot.update(text)
      }
    }

    Timer {
      interval: Math.max(1, Number(customRoot.setting("interval", 5))) * 1000
      running: String(customRoot.setting("exec", "")) !== ""
      repeat: true
      triggeredOnStart: true
      onTriggered: root.runProcess(customProc)
    }
  }
}
