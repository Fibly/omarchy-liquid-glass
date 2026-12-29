import QtQuick 6.11
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "OsdModel.js" as OsdModel

Item {
  id: root

  property bool opened: false
  property string icon: ""
  property string message: ""
  property string iconKey: ""
  property int value: 0
  property int maxValue: 100
  property bool hasProgress: true
  property int duration: 1200

  readonly property bool mediaOsd: iconKey.indexOf("media") === 0 || iconKey.indexOf("player") === 0

  GlassPalette { id: glass }
  readonly property bool muted: icon === "" || icon === "󰍭"
  readonly property color peak: muted ? Qt.tint(glass.reflection,"#50ffffff") : glass.flash
  readonly property int pad: Style.space(13)
  readonly property int gap: Style.space(14)
  readonly property int iconWidth: Style.space(39)
  readonly property int barWidth: Style.space(170)
  readonly property int maxMessageWidth: Style.space(mediaOsd ? 325 : 240)
  readonly property int valueWidth: Math.ceil(Math.max(valueMetrics.advanceWidth, messageMetrics.advanceWidth))
  readonly property int messageWidth: Math.min(Math.ceil(messageMetrics.advanceWidth), maxMessageWidth)
  readonly property int contentWidth: iconWidth + (hasProgress ? 2*gap + barWidth + valueWidth
                                              : message ? gap + messageWidth : 0)
  property bool sliding: false
  property real level: 0
  Behavior on level {
    enabled: root.sliding
    NumberAnimation { duration: Style.duration(94); easing.type: Easing.OutCubic }
  }

  function show(iconName, rawMessage, rawValue, rawMax, rawProgressText, rawDuration, audioSink) {
    var port = audioSink ? PulseAudio.ports[audioSink] : PulseAudio.defaultPort
    var next = OsdModel.stateForShow(iconName, rawMessage, rawValue, rawMax, rawProgressText, rawDuration, Commons.I18n.formatNumber, port)
    // Update before opening so a fresh OSD starts at its new value; only
    // subsequent updates while it remains open animate the progress bar.
    sliding = opened && hasProgress && next.hasProgress &&
        (next.iconKey === iconKey || (speaker(next.icon) && speaker(icon)))
    level = next.hasProgress && next.maxValue > 0 ? next.value/next.maxValue : 0
    iconKey = next.iconKey
    maxValue = next.maxValue
    hasProgress = next.hasProgress
    value = next.value
    message = next.message
    icon = next.icon
    duration = next.duration
    opened = true
    if (duration > 0) {
      hideTimer.until = Date.now()+duration
      hideTimer.interval = duration
      hideTimer.restart()
    }
    else hideTimer.stop()
  }

  function speaker(symbol) {
    return ["","","","","󰋋"].includes(symbol)
  }
  function open(payloadJson) {
    try {
      var p = JSON.parse(payloadJson || "{}")
      show(p.icon || "", p.message || "", p.value === undefined ? "" : String(p.value), p.max === undefined ? "100" : String(p.max), p.progressText || "", p.duration === undefined ? "1200" : String(p.duration), p.audioSink)
      return true
    } catch (e) {
      return false
    }
  }

  function close() { hideTimer.stop(); opened = false }

  Timer {
    id: hideTimer
    property double until: 0
    onTriggered: {
      const left = until-Date.now()
      if (left > 0 && left <= root.duration) { interval = left; restart() }
      else root.close()
    }
  }

  TextMetrics {
    id: messageMetrics
    font.family: "Adwaita Sans"
    font.weight: Font.DemiBold
    font.pixelSize: Style.space(16)
    text: root.message
  }

  TextMetrics {
    id: valueMetrics
    font: messageMetrics.font
    text: Commons.I18n.formatNumber(100) + "%"
  }

  ShellIpc {
    target: "osd"
    function show(payloadJson: string): string {
      return root.open(payloadJson) ? "ok" : "invalid payload: " + payloadJson
    }
    function close(): string { root.close(); return "ok" }
    function state(): string { return root.opened ? "open" : "closed" }
    function ping(): string { return "ok" }
  }

  GlassOverlay {
    id: panel
    shown: root.opened || card.reveal > 0
    shownKeyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "omarchy-osd"
    // Visual-only surface: keep the layer-shell input region empty so the OSD
    // never blocks clicks to the desktop below it.
    mask: Region {}

    Item {
      id: card
      width: Math.min(Math.max(1,parent.width - Style.space(22)), root.pad*2 + root.contentWidth + (root.message ? Style.space(8) : 0))
      height: root.pad*2 + root.iconWidth
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: Style.space(67)
      property real reveal: root.opened && panel.contentRevealed ? 1 : 0
      Behavior on reveal {
        NumberAnimation { duration: Style.duration(root.opened ? 130 : 105); easing.type: root.opened ? Easing.OutCubic : Easing.InOutQuad }
      }
      opacity: reveal
      scale: .964 + .036*reveal
      transform: Translate { y: (1-card.reveal)*Style.space(9) }
      readonly property real curve: height/2
      readonly property real available: Math.max(0,width-2*root.pad-root.iconWidth-Style.space(8))
      readonly property real textSize: Math.min(root.hasProgress ? root.valueWidth : root.messageWidth, Math.max(0,available-root.gap))
      readonly property real trackSize: Math.max(0,available-2*root.gap-textSize)

      Rectangle {
        anchors.fill: parent
        radius: card.curve
        color: Qt.tint("#a010121f", Qt.alpha(glass.glow,.16))
        border.width: 1
        border.color: Qt.alpha(Qt.tint("#edf4ff", Qt.alpha(glass.reflection,.37)),.55)
      }
      GlassPlate {
        anchors.fill: parent
        anchors.margins: 1
        curve: card.curve
        tint: glass.glow
        reflected: glass.reflection
        shade: .18
        focal: root.hasProgress ? .20 + .56*root.level : .25
        hot: .65
      }
      Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        radius: card.curve-2
        color: "transparent"
        border.width: 1
        border.color: "#26ffffff"
      }
      Row {
        anchors.left: parent.left
        anchors.leftMargin: root.pad
        anchors.verticalCenter: parent.verticalCenter
        height: root.iconWidth
        spacing: root.gap
        GlassMark {
          width: root.iconWidth; height: width
          glyph: root.icon
          family: Style.font.family
          ink: "#fffaff"
          accent: root.muted ? "#ff8b99" : root.peak
          rim: glass.reflection
        }
        Rectangle {
          id: track
          visible: root.hasProgress && width > 0
          width: card.trackSize
          height: Style.space(10)
          radius: height/2
          anchors.verticalCenter: parent.verticalCenter
          border.width: Style.spacing.hairline
          border.color: Qt.alpha(glass.reflection,.32)
          color: "#70070a14"
          Rectangle {
            id: fill
            anchors.left: parent.left
            width: track.width*root.level
            height: track.height
            visible: width > 0
            radius: Math.min(height,width)/2
            gradient: Gradient {
              orientation: Gradient.Horizontal
              GradientStop { position: 0; color: Qt.tint(glass.glow,Qt.alpha(root.peak,.58)) }
              GradientStop { position: .72; color: root.peak }
              GradientStop { position: 1; color: Qt.tint(root.peak,"#88ffffff") }
            }
            Rectangle {
              anchors.fill: parent
              radius: parent.radius
              gradient: Gradient {
                GradientStop { position: 0; color: "#96ffffff" }
                GradientStop { position: .42; color: "#22ffffff" }
                GradientStop { position: .7; color: "transparent" }
                GradientStop { position: 1; color: "#37101827" }
              }
            }
          }
        }
        Text {
          textFormat: Text.PlainText
          visible: root.message !== ""
          width: card.textSize
          horizontalAlignment: root.hasProgress ? Text.AlignRight : Text.AlignLeft
          anchors.verticalCenter: parent.verticalCenter
          text: root.message
          font: messageMetrics.font
          color: "#fffaff"
          elide: Text.ElideRight
          maximumLineCount: 1
        }
      }
    }
  }
}
