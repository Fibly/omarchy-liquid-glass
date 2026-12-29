import QtQuick 6.11
import qs.Commons
import qs.Ui

// The handle owns only the reveal. GlassBar lends it a normal ModuleList
// so each item keeps its own click, tooltip, panel and drag target.
BarWidget {
  id: drawer
  readonly property string drawerRegion: "quick"
  readonly property bool atStart: fixedEdge === "start"
  readonly property string sectionEdge: atStart ? "start" : "end"
  readonly property Item sectionHost: strip
  readonly property var sectionShown: ({x:strip.x,y:strip.y,width:strip.width,height:strip.height})
  property bool expanded: false
  property bool editing: false
  property bool pinned: false
  signal customize()
  readonly property bool drawerOpen: expanded || editing || pinned || inTraySection || setting("alwaysShow",false)
  readonly property int grip: Style.bar.iconSlot
  readonly property real span: Math.max(editing ? Style.bar.statusSlot : 0,vertical ? strip.childrenRect.height : strip.childrenRect.width)
  implicitWidth: vertical ? barSize : span+grip
  implicitHeight: vertical ? span+grip : barSize

  Timer { id: retreat; interval: 105; onTriggered: if(!watch.hovered) drawer.expanded=false }
  HoverHandler {
    id: watch
    blocking: false
    onHoveredChanged: {
      if (hovered) { retreat.stop(); drawer.expanded=true }
      else retreat.restart()
    }
  }
  BarIconButton {
    id: handle
    readonly property real drawerProgress: drawer.revealProgress
    bar: drawer.bar
    text: drawer.atStart ? "\uf054" : "\uf053"
    textRotation: drawer.vertical ? 90 : 0
    width: drawer.vertical ? drawer.barSize : drawer.grip
    height: drawer.vertical ? drawer.grip : drawer.barSize
    x: drawer.atStart || drawer.vertical ? 0 : drawer.width-width
    y: drawer.atStart || !drawer.vertical ? 0 : drawer.height-height
    onPressed: button => {
      if (button===Qt.RightButton) drawer.customize()
      else if (button===Qt.LeftButton) drawer.expanded=!drawer.expanded
    }
  }
  Item {
    id: strip
    x: drawer.atStart && !drawer.vertical ? drawer.grip : 0
    y: drawer.atStart && drawer.vertical ? drawer.grip : 0
    width: drawer.vertical ? drawer.barSize : drawer.span
    height: drawer.vertical ? drawer.span : drawer.barSize
    clip: true
  }
  property real revealProgress: 0
  readonly property bool drawerTarget: drawerOpen
  onDrawerTargetChanged: {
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
      drawer.revealProgress = drawer.drawerTarget ? 1 : 0
      initialized = true
    }
    function go(show) {
      if (!initialized) return
      start = drawer.revealProgress
      end = show ? 1 : 0
      since = Date.now()
      duration = Style.duration((show ? 192 : 143) * Math.sqrt(Math.abs(end-start)))
      if (duration < 12) { running = false; drawer.revealProgress = end }
      else running = true
    }
    onTriggered: {
      // Several Wayland windows can present at different rates. A missed
      // swap must not stretch the drawer's timeline or delay a reversal.
      const elapsed = Date.now() - since
      const t = elapsed < 0 || Style.reduceMotion ? 1 : Math.min(1,elapsed / Math.max(1,duration))
      const ease = 1 - (1-t)*(1-t)*(1+.66*t)
      drawer.revealProgress = start + (end-start)*ease
      if (t >= 1) { running = false; drawer.revealProgress = end }
    }
  }

}
