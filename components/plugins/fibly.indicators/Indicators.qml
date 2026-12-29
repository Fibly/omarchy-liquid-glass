import "indicators" as StatusIcons
import QtQuick 6.11
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "fibly.indicators"

  readonly property var defaultIndicatorEntries: [ "PasswordlessSudo", "PasswordlessLogin", "ScreenRecording", "RemoteSession", "Reminder", "NightLight", "Dnd", "StayAwake", "Tailscale" ]
  // WidgetHost injects settings just after loading. Don't start every
  // status probe in each single-control widget during that first turn.
  property bool initialized: false
  Component.onCompleted: Qt.callLater(function() { root.initialized=true })
  readonly property var indicatorEntries: initialized ? indicatorEntriesFromSettings(settings) : []
  readonly property bool statusVisible: order.active.length > 0
  property bool indicatorAreaHovered: false
  property var hoveredIndicatorItems: []
  readonly property bool indicatorItemHovered: hoveredIndicatorItems.length > 0
  // Held a moment after the pointer leaves, so crossing between icons, or a
  // frame where the widget moves under a still pointer, doesn't flicker them.
  property bool hoverRevealHeld: false
  property var statusActions: null
  // Animate one bounded value for the drawer, the icon reveal and arrow.
  // A reversal starts at the current frame, even on a fast pass across it.
  property real revealProgress: 0
  readonly property bool drawerTarget: revealInactiveIndicators
  onDrawerTargetChanged: {
    if (drawerTarget && revealProgress === 0) stickyOrder = order.packed.slice()
    drawerMotion.go(drawerTarget)
  }
  FrameAnimation {
    id: drawerMotion
    property real start: 0
    property real end: 0
    property real duration: 0
    property double since: 0
    property bool initialized: false
    running: false
    Component.onCompleted: {
      root.revealProgress = root.drawerTarget ? 1 : 0
      initialized = true
    }
    function go(show) {
      if (!initialized) return
      start = root.revealProgress
      end = show ? 1 : 0
      since = Date.now()
      duration = Style.duration((show ? 192 : 143) * Math.sqrt(Math.abs(end-start)))
      if (duration < 12) { running = false; root.revealProgress = end }
      else running = true
    }
    onTriggered: {
      // Several Wayland windows can present at different rates. A missed
      // swap must not stretch the drawer's timeline or delay a reversal.
      const elapsed = Date.now() - since
      const t = elapsed < 0 || Style.reduceMotion ? 1 : Math.min(1,elapsed / Math.max(1,duration))
      const ease = 1 - (1-t)*(1-t)*(1+.66*t)
      root.revealProgress = start + (end-start)*ease
      if (t >= 1) { running = false; root.revealProgress = end }
    }
  }

  // One object and one status probe per control. Remember the expanded
  // order while the pointer is in the drawer. Repack on the way out, so a
  // second press cannot land on an adjacent action after a toggle.
  property var stickyOrder: []
  property int revision: 0
  readonly property var order: {
    const rev = revision
    const active = [], available = [], packed = [], open = []
    for (let i = entries.count - 1; i >= 0; --i) {
      const widget = entries.itemAt(i)?.control
      if (!widget) continue
      if (widget.active) active.push(i)
      if (widget.active || widget.revealWhenInactive) available.push(i)
    }
    for (const id of active.concat(available)) if (!packed.includes(id)) packed.push(id)
    for (const id of stickyOrder.concat(packed))
      if (available.includes(id) && !open.includes(id)) open.push(id)
    return {active, packed, open, sorting: active.some((v,i) => v !== open[i])}
  }
  readonly property int unit: Style.bar.statusSlot
  readonly property int fullSpan: unit*order.open.length
  readonly property int fixedSpan: unit*order.active.length
  readonly property int span: Math.round(fixedSpan + (fullSpan-fixedSpan)*revealProgress)
  readonly property int handleSize: !inTraySection && !alwaysShowIndicators &&
      fullSpan > fixedSpan ? Style.bar.iconSlot : 0
  readonly property bool alwaysShowIndicators: setting("alwaysShow", false) === true
  // The tray's drawer already hides them until hovered, and an empty widget
  // there would leave no room to hover for a second reveal.
  readonly property bool revealInactiveIndicators: alwaysShowIndicators || inTraySection || hoverRevealHeld
  readonly property bool fixedAtStart: fixedEdge === "start"
  signal refreshRequested()

  function entryId(entry) {
    if (typeof entry === "string") return entry
    if (Util.isPlainObject(entry)) {
      var id = entry["id"]
      if (id !== undefined && id !== null && String(id) !== "") return String(id)
    }
    return ""
  }

  function entrySettings(entry) {
    if (!Util.isPlainObject(entry)) return {}
    var copy = {}
    for (var key in entry) {
      if (key === "id") continue
      copy[key] = entry[key]
    }
    return copy
  }

  function indicatorEntriesFromSettings(settings) {
    var source = defaultIndicatorEntries
    if (settings.items && typeof settings.items.length === "number" && settings.items.length > 0) source = settings.items
    else if (settings.indicators && typeof settings.indicators.length === "number" && settings.indicators.length > 0) source = settings.indicators

    var result = []
    for (var i = 0; i < source.length; i++) {
      var item = source[i]
      if (typeof item !== "string" && item !== null && typeof item === "object") {
        try {
          item = JSON.parse(JSON.stringify(item))
        } catch (error) {
        }
      }
      var id = entryId(item)
      if (id !== "") result.push(item)
    }
    return result
  }

  function setIndicatorAreaHovered(hovered) {
    indicatorAreaHovered = hovered
    syncHoverReveal()
  }

  function setIndicatorItemHovered(hovered, item) {
    var items = hoveredIndicatorItems.filter(function(hoveredItem) { return hoveredItem !== item })
    if (hovered) items.push(item)
    hoveredIndicatorItems = items
    syncHoverReveal()
  }

  function syncHoverReveal() {
    if (indicatorAreaHovered || indicatorItemHovered) {
      indicatorHideTimer.stop()
      hoverRevealHeld = true
    } else {
      indicatorHideTimer.restart()
    }
  }

  function refresh() { root.refreshRequested() }
  implicitWidth: vertical ? barSize : span + handleSize
  implicitHeight: vertical ? span + handleSize : barSize

  ShellIpc {
    target: "fibly.indicators"
    function refresh(): void { root.broadcast("refresh") }
  }
  // The original shell's status hooks still address this name.
  ShellIpc {
    target: "omarchy.indicators"
    function refresh(): void { root.broadcast("refresh") }
  }

  Timer {
    id: indicatorHideTimer
    interval: 72
    onTriggered: if (!root.indicatorAreaHovered && !root.indicatorItemHovered) root.hoverRevealHeld = false
  }

  // A stable target stays at the fixed edge. Never move an action under
  // the pointer that just opened the drawer.
  BarIconButton {
    id: handle
    bar: root.bar
    visible: root.handleSize > 0
    text: root.fixedAtStart ? "\uf054" : "\uf053"
    readonly property real drawerProgress: root.revealProgress
    textRotation: root.vertical ? 90 : 0
    tooltipText: ""
    width: root.vertical ? root.barSize : root.handleSize
    height: root.vertical ? root.handleSize : root.barSize
    x: root.fixedAtStart || root.vertical ? 0 : root.width - width
    y: root.fixedAtStart || !root.vertical ? 0 : root.height - height
    onPressed: function(button) {
      if (button === Qt.LeftButton) root.hoverRevealHeld = !root.hoverRevealHeld
    }
  }
  HoverHandler {
    id: overDrawer
    blocking: false
    onHoveredChanged: root.setIndicatorAreaHovered(hovered)
  }

  Item {
    id: strip
    x: root.fixedAtStart && !root.vertical ? root.handleSize : 0
    y: root.fixedAtStart && root.vertical ? root.handleSize : 0
    width: root.vertical ? root.barSize : root.span
    height: root.vertical ? root.span : root.barSize
    clip: true

    Repeater {
      id: entries
      model: root.indicatorEntries
      onItemAdded: root.revision++
      onItemRemoved: root.revision++
      delegate: Item {
        id: slot
        required property var modelData
        required property int index
        readonly property string name: root.entryId(modelData)
        readonly property var control: sourceLoader.item
        readonly property int openIndex: root.order.open.indexOf(index)
        readonly property int collapsedIndex: root.order.active.indexOf(index)
        readonly property bool pinned: collapsedIndex >= 0
        // Fade switched-off neighbours before a newly active control
        // crosses their slot. Reversing the motion retraces the same path.
        readonly property real progress: root.revealProgress
        readonly property real movement: root.order.sorting ? Math.min(1,progress/.77) : progress
        readonly property real offset: (pinned ? collapsedIndex+(openIndex-collapsedIndex)*movement : openIndex)*root.unit
        readonly property real revealed: pinned ? 1 : Math.max(0,Math.min(1,
            root.order.sorting ? (progress-.77)/.23 : ((root.span-offset)/Math.max(1,root.unit)-.34)/.66))
        readonly property real along: root.fixedAtStart ? offset : root.span-offset-root.unit
        x: root.vertical ? 0 : Math.round(along)
        y: root.vertical ? Math.round(along) : 0
        width: root.vertical ? root.barSize : root.unit
        height: root.vertical ? root.unit : root.barSize
        visible: openIndex >= 0 && revealed > 0
        opacity: revealed*(2-revealed)
        enabled: visible && revealed > .84
        z: pinned ? 1 : 0
        Rectangle {
          anchors.centerIn: parent
          width: Math.max(0,Math.min(parent.width - 2, Style.space(23)))
          height: Math.max(0,Math.min(parent.height - 2, Style.space(23)))
          radius: height/2
          color: Qt.alpha("white",.115)
          border.color: Qt.alpha("white",.19)
          opacity: slot.control?.tooltipHovered ? 1 : 0
          Behavior on opacity { NumberAnimation { duration: Style.duration(82) } }
        }
        Loader {
          id: sourceLoader
          scale: .78 + .22 * slot.opacity
          anchors.fill: parent
          source: /^[A-Za-z0-9_-]+$/.test(slot.name) ? Qt.resolvedUrl("indicators/" + slot.name + ".qml") : ""
          onLoaded: {
            item.moduleName = slot.name
            item.settings = root.entrySettings(slot.modelData)
            item.indicatorHost = root
            item.indicatorBlock = "drawer"
            item.bar = Qt.binding(() => root.bar)
          }
        }
      }
    }
  }
}
