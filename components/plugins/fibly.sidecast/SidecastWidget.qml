import QtQuick 6.11
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import qs.Commons as Commons
import qs.Ui as Ui

// A bar icon with a small popout for starting and stopping a cast. Sessions
// run the same engines as the Sidecast app.
Ui.BarWidget {
  id: root
  moduleName: "fibly.sidecast"

  property bool opened: false
  property bool audioOn: true
  property bool secondaryDisplay: false
  property var receivers: []
  property string target: ""
  property string targetName: ""
  property bool endedEarly: false
  property bool credentialRequested: false
  property bool airplaySession: false
  readonly property bool casting: session.running
  readonly property color textColor: Commons.Color.popups.text
  readonly property string font: bar?.fontFamily || Commons.Style.font.menuFamily
  readonly property var credential: popup?.loadedContent?.entry ?? null

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  function open() { opened = true; if (!casting) rescan() }
  function close() { opened = false }
  function toggle() { opened ? close() : open() }

  function rescan() {
    if (airplayScan.running || castScan.running) return
    receivers = []
    airplayScan.running = true
    castScan.running = true
  }

  // avahi-browse -p lines: "=;iface;IPv4;name;type;domain;host;address;port;txt"
  function addReceivers(text, protocol) {
    const found = []
    for (const line of text.split("\n")) {
      const f = line.split(";")
      if (f.length < 9 || f[0] !== "=" || f[2] !== "IPv4") continue
      if (!/^\d{1,3}(\.\d{1,3}){3}$/.test(f[7])) continue
      // avahi escapes bytes as \DDD in names.
      const name = f[3].replace(/\\(\d{3})/g, (_, n) => String.fromCharCode(Number(n)))
      if (receivers.concat(found).some(r => r.ip === f[7] && r.protocol === protocol)) continue
      found.push({ name: name.slice(0, 64), ip: f[7], port: Number(f[8]), protocol: protocol })
    }
    receivers = receivers.concat(found)
  }

  function start(receiver) {
    if (casting) return
    endedEarly = false
    credentialRequested = false
    if (credential) credential.text = ""
    target = receiver.ip
    targetName = receiver.name
    airplaySession = receiver.protocol === "AirPlay"
    if (receiver.protocol === "AirPlay") {
      session.environment = { SIDECAST_PICK_SOURCE: "1" }
      session.command = ["/usr/lib/sidecast/doubletake", "-target", receiver.ip, "-port", String(receiver.port), "-audio-source", "monitor"]
        .concat(secondaryDisplay ? ["-secondary-display"] : []).concat(audioOn ? [] : ["-no-audio"])
    } else {
      session.environment = ({})
      session.command = ["/usr/lib/sidecast/castmirror", "--device", receiver.ip]
        .concat(audioOn ? [] : ["--no-audio"])
    }
    session.running = true
  }

  function stop() {
    if (!session.running) return
    credentialRequested = false
    if (credential) credential.text = ""
    session.stopRequested = true
    session.signal(2)
  }

  function answerCredential() {
    if (!airplaySession || !session.running || !credential || !credential.text || /[\r\n]/.test(credential.text)) return
    session.write(credential.text + "\n")
    if (credential) credential.text = ""
    credentialRequested = false
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Process {
    id: airplayScan
    command: ["/usr/bin/avahi-browse", "-rtp", "_airplay._tcp"]
    stdout: StdioCollector { onStreamFinished: root.addReceivers(text, "AirPlay") }
  }
  Process {
    id: castScan
    command: ["/usr/bin/avahi-browse", "-rtp", "_googlecast._tcp"]
    stdout: StdioCollector { onStreamFinished: root.addReceivers(text, "Google Cast") }
  }
  Process {
    id: session
    property bool stopRequested: false
    stdinEnabled: true
    stdout: StdioCollector {
      waitForEnd: false
      onTextChanged: {
        const line = text.replace(/\r/g, "\n").split("\n").pop()
        if (root.airplaySession && !session.stopRequested && /^Enter the .*: $/.test(line)) {
          root.credentialRequested = true
          root.opened = true
          Qt.callLater(() => { if (root.opened && root.credential) root.credential.forceActiveFocus() })
        }
      }
    }
    // A session the user stopped isn't an error, whatever code it exits with.
    onExited: (code, status) => {
      root.endedEarly = !stopRequested && code !== 0
      root.credentialRequested = false
      if (credential) credential.text = ""
      stopRequested = false
    }
  }

  Ui.BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // Material Design Icons: cast, and cast-connected while a session runs.
    text: root.casting ? "\udb80\udd19" : "\udb80\udd18"
    active: root.casting || root.opened
    tooltipText: root.casting ? strings.t("bar.casting").arg(root.targetName) : strings.t("bar.cast")
    onPressed: function(b) { if (b === Qt.LeftButton) root.toggle() }
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: root.textColor
    font.family: root.font
    font.pixelSize: Commons.Style.font.body
    elide: Text.ElideRight
    wrapMode: Text.NoWrap
  }

  // Use the bar's fitted surface when supplied. Keep the native panel for
  // other bars and avoid constructing a hidden window until the first open.
  property Component glassComponent: null
  GlassPalette { id: localTones }
  property color glassTint: localTones.accent
  readonly property var popup: popupHost.item
  readonly property var glassPanel: glassComponent ? popup : null
  property bool popoutSwitchClosing: false
  function closeForPopoutSwitch() {
    popoutSwitchClosing = true
    close()
    Qt.callLater(function() { root.popoutSwitchClosing = false })
  }
  Component {
    id: stockPanel
    Ui.KeyboardPanel { anchorItem: null; bar: null }
  }
  Connections {
    target: root
    function onOpenedChanged() {
      if (root.opened) popupHost.active = true
    }
  }
  Loader {
    id: popupHost
    active: false
    sourceComponent: root.glassComponent ?? stockPanel
    onLoaded: {
      const surface = item
      surface.objectName = "castPopup"
      surface.anchorItem = root
      surface.bar = Qt.binding(() => root.bar)
      surface.owner = root
      surface.padding = Commons.Style.space(15)
      surface.content = popupBody
      surface.contentWidth = Qt.binding(() => surface.fittedContentWidth(Commons.Style.space(376)))
      surface.contentHeight = Qt.binding(() => surface.fittedContentHeight(surface.loadedContentHeight))
      surface.focusTarget = Qt.binding(() => root.casting && root.airplaySession ? root.credential : surface.loadedContent)
      surface.open = Qt.binding(() => root.opened)
    }
  }

  Component {
    id: popupBody
    Column {
      id: body
      Keys.onEscapePressed: function(event) { event.accepted = true; root.close() }
      property alias entry: codeField
      anchors.fill: parent
      spacing: Commons.Style.space(8)

      Row {
        width: parent.width
        spacing: Commons.Style.space(10)
        Rectangle {
          width: Commons.Style.space(34)
          height: width
          radius: width * .34
          gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(root.glassTint,.29) }
            GradientStop { position: 1; color: Qt.alpha(root.glassTint,.085) }
          }
          border.color: Qt.alpha(root.glassTint,.31)
          Shape {
            anchors.centerIn: parent
            width: 24; height: 24
            scale: parent.width / 37
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
              fillColor: "transparent"
              strokeColor: root.textColor
              strokeWidth: 1.8
              capStyle: ShapePath.RoundCap
              joinStyle: ShapePath.RoundJoin
              PathSvg { path: "M2.5 7 V5.6 Q2.5 4 4.4 4 H19.5 Q21.5 4 21.5 6 V17.5 Q21.5 19.5 19.5 19.5 H15.8 M2.5 10 Q11.5 10.5 12 19.5 M2.5 14.4 Q7.1 14.7 7.6 19.5 M2.5 18.9 L3 19.5" }
            }
          }
        }
        Label {
          text: strings.t("panel.title")
          font.weight: Font.DemiBold
          font.pixelSize: Commons.Style.space(17)
          width: parent.width - rescanButton.width - Commons.Style.space(34) - parent.spacing * 2
          anchors.verticalCenter: parent.verticalCenter
        }
        Ui.Button {
          id: rescanButton
          anchors.verticalCenter: parent.verticalCenter
          iconText: "\udb81\udc50"
          tooltipText: strings.t("panel.rescan")
          Accessible.name: tooltipText
          accent: root.glassTint
          bordered: true
          iconSpinning: airplayScan.running || castScan.running
          enabled: !root.casting && !airplayScan.running && !castScan.running
          focusable: true
          onClicked: root.rescan()
        }
      }

      Column {
        visible: root.casting
        width: parent.width
        spacing: Commons.Style.space(8)
        Label { width: parent.width; text: strings.t("panel.mirroring").arg(root.targetName); font.bold: true }
        Label {
          width: parent.width
          text: strings.t(root.credentialRequested ? "panel.codeAsked" : (root.airplaySession ? (root.secondaryDisplay ? "panel.pickSecondary" : "panel.waiting") : "panel.pick"))
          opacity: root.credentialRequested ? 1 : 0.86
          font.pixelSize: Commons.Style.font.caption
          wrapMode: Text.WordWrap
          elide: Text.ElideNone
        }
        Column {
          visible: root.airplaySession
          width: parent.width
          spacing: Commons.Style.space(6)
          Ui.TextField {
            id: codeField
            width: parent.width
            password: true
            placeholderText: strings.t("panel.credential")
            onAccepted: root.answerCredential()
          }
          Ui.Button {
            fontFamily: root.font
            accent: root.glassTint
            id: pairButton
            width: parent.width
            text: strings.t("panel.pair")
            enabled: codeField.text.length > 0
            focusable: true
            onClicked: root.answerCredential()
          }
        }
        Ui.Button {
          fontFamily: root.font
          accent: root.glassTint
          text: strings.t("panel.stop")
          bordered: true
          focusable: true
          onClicked: root.stop()
        }
      }

      Label {
        visible: !root.casting && root.endedEarly
        width: parent.width
        text: strings.t("panel.ended")
        wrapMode: Text.WordWrap
        elide: Text.ElideNone
      }

      Label {
        visible: !root.casting && root.receivers.length === 0
        width: parent.width
        text: airplayScan.running || castScan.running ? strings.t("panel.scanning") : strings.t("panel.none")
        opacity: 0.87
        wrapMode: Text.WordWrap
        elide: Text.ElideNone
      }

      Repeater {
        model: root.casting ? [] : root.receivers
        delegate: Ui.Button {
          fontFamily: root.font
          accent: root.glassTint
          required property var modelData
          width: body.width
          foreground: root.textColor
          bordered: true
          background: Commons.Style.normalFillFor(root.textColor, root.glassTint)
          text: modelData.name + "  ·  " + (modelData.protocol === "AirPlay" ? "AirPlay" : "Cast")
          leftAlign: true
          focusable: true
          onClicked: root.start(modelData)
        }
      }

      Ui.Toggle {
        accent: root.glassTint
        fontFamily: root.font
        width: parent.width
        foreground: root.textColor
        label: strings.t("panel.secondary")
        description: strings.t("panel.secondaryHint")
        checked: root.secondaryDisplay
        enabled: !root.casting
        onClicked: root.secondaryDisplay = !root.secondaryDisplay
      }

      Ui.Toggle {
        accent: root.glassTint
        fontFamily: root.font
        width: parent.width
        foreground: root.textColor
        label: strings.t("panel.audio")
        description: strings.t("panel.audioHint")
        checked: root.audioOn
        enabled: !root.casting
        onClicked: root.audioOn = !root.audioOn
      }

      Ui.Button {
        fontFamily: root.font
        accent: root.glassTint
        text: strings.t("panel.open")
        width: parent.width
        bordered: true
        focusable: true
        onClicked: { root.close(); Quickshell.execDetached(["sidecast", "--open"]) }
      }
    }
  }
}
