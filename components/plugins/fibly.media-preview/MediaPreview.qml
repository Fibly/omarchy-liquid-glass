import QtQuick 6.11
import QtQuick.Shapes
import QtQuick.Controls as Controls
import Quickshell.Io
import Quickshell.Services.Mpris
import qs.Commons as Commons
import qs.Ui as Ui
import "MediaModel.js" as Media

Ui.BarWidget {
  id: root
  moduleName: "fibly.media-preview"

  readonly property var player: Media.activePlayer(Mpris.players.values, MprisPlaybackState.Stopped)
  readonly property string trackTitle: Media.label(player?.trackTitle)
  readonly property string trackArtist: Media.label(player?.trackArtist)
  readonly property string trackAlbum: Media.label(player?.trackAlbum)
  readonly property bool playing: player?.isPlaying === true
  readonly property real duration: player?.lengthSupported && player.length > 0 ? player.length : Math.max(0, Number(player?.metadata?.["mpris:length"]) / 1000000 || 0)
  readonly property bool canSeek: duration > 0 && player?.positionSupported === true && player.canSeek
  readonly property bool acceptsUnderFullscreen: true
  readonly property bool animateMeter: playing && visible && !!bar && !bar.barHidden && !underFullscreen && !bar.shell?.sessionLocked && !Commons.Style.reduceMotion
  readonly property color barColor: bar ? bar.barForeground : Commons.Color.foreground
  readonly property string displayFont: bar && bar.fontFamily ? bar.fontFamily : Commons.Style.font.family
  property bool opened: false

  visible: player !== null
  implicitWidth: !visible ? 0 : vertical ? barSize : preview.implicitWidth + Commons.Style.space(12)
  implicitHeight: visible ? barSize : 0
  onVisibleChanged: if (!visible) close()
  onOpenedChanged: {
    if (opened) player?.positionChanged()
    else {
      const slider = popup?.loadedContent?.slider
      if (slider) {
        slider.dragging = false
        slider.liveValue = slider.value
      }
    }
  }

  function open() {
    if (visible && bar) opened = true
  }

  function close() {
    opened = false
  }

  function toggle() {
    if (opened) close()
    else open()
  }

  function timeLabel(seconds) {
    const whole = Math.floor(seconds)
    const minutes = Commons.I18n.formatNumber(Math.floor(whole / 60))
    const remainder = whole % 60
    const digits = Commons.I18n.formatNumber(remainder)
    return strings.t("panel.time").arg(minutes).arg(remainder < 10 ? Commons.I18n.formatNumber(0) + digits : digits)
  }

  function seek(seconds) {
    if (canSeek) player.position = Media.position(seconds, duration)
  }

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  component PlainLabel: Text {
    textFormat: Text.PlainText
    font.family: root.displayFont
    elide: Text.ElideRight
  }

  Row {
    id: preview
    anchors.centerIn: parent
    spacing: Commons.Style.space(7)
    layoutDirection: Commons.I18n.rightToLeft ? Qt.RightToLeft : Qt.LeftToRight

    Row {
      anchors.verticalCenter: parent.verticalCenter
      height: Commons.Style.space(14)
      spacing: Commons.Style.space(2)

      Repeater {
        model: [
          { rest: 0.27, peak: 0.58, pace: 245, tint: 0.25 },
          { rest: 0.55, peak: 0.85, pace: 195, tint: 0.65 },
          { rest: 0.85, peak: 1.00, pace: 235, tint: 1.00 },
          { rest: 0.55, peak: 0.83, pace: 270, tint: 0.65 },
          { rest: 0.27, peak: 0.57, pace: 220, tint: 0.25 }
        ]

        delegate: Item {
          id: line
          required property var modelData
          width: Math.max(2, Commons.Style.space(3))
          height: parent.height
          Rectangle {
            id: stroke
            anchors.centerIn: parent
            width: parent.width
            height: parent.height * (root.animateMeter ? line.modelData.peak : line.modelData.rest)
            radius: width / 2
            antialiasing: true
            color: root.playing ? Qt.tint(root.barColor, Qt.alpha(root.glassTint, line.modelData.tint)) : root.barColor
            opacity: root.playing ? 1 : 0.55

            SequentialAnimation {
              running: root.animateMeter
              loops: Animation.Infinite
              ScaleAnimator {
                target: stroke
                from: 0.52
                to: 1
                duration: Commons.Style.duration(line.modelData.pace)
                easing.type: Easing.InOutSine
              }
              ScaleAnimator {
                target: stroke
                from: 1
                to: 0.52
                duration: Commons.Style.duration(line.modelData.pace)
                easing.type: Easing.InOutSine
              }
            }
          }
        }
      }
    }

    PlainLabel {
      objectName: "barTrack"
      anchors.verticalCenter: parent.verticalCenter
      visible: !root.vertical
      width: Math.min(implicitWidth, Commons.Style.space(152))
      text: root.trackTitle || root.trackArtist
      color: root.barColor
      font.pixelSize: Commons.Style.bar.iconFont
    }
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    Accessible.role: Accessible.Button
    Accessible.name: strings.t("bar.preview")
    Accessible.onPressAction: root.toggle()
    activeFocusOnTab: true
    Keys.onReturnPressed: root.toggle()
    Keys.onSpacePressed: root.toggle()
    onClicked: root.toggle()
    onDoubleClicked: root.toggle()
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
      surface.objectName = "previewPopup"
      surface.anchorItem = root
      surface.bar = Qt.binding(() => root.bar)
      surface.owner = root
      surface.padding = Commons.Style.space(15)
      surface.content = popupBody
      surface.contentWidth = Qt.binding(() => surface.fittedContentWidth(Commons.Style.space(362)))
      surface.contentHeight = Qt.binding(() => surface.fittedContentHeight(surface.loadedContentHeight))
      surface.focusTarget = Qt.binding(() => surface.loadedContent)
      surface.open = Qt.binding(() => root.opened)
    }
  }

  Component {
    id: popupBody
    Column {
      id: details
      Keys.onEscapePressed: function(event) { event.accepted = true; root.close() }
      property alias slider: scrubber
      anchors.fill: parent
      spacing: Commons.Style.space(12)

      Row {
        width: parent.width
        spacing: Commons.Style.space(10)

        Ui.BorderSurface {
          id: cover
          readonly property string playerArtwork: root.popup?.visible ? String(root.player?.trackArtUrl || "") : ""
          readonly property string remoteUrl: root.opened && playerArtwork.length <= 2048 && playerArtwork.startsWith("https://") ? playerArtwork : ""
          property string cachedUrl: ""
          property string cachedImage: ""

          width: Commons.Style.space(72)
          height: width
          radius: art.status === Image.Ready ? Commons.Style.spacing.labelGap : Commons.Style.space(14)
          color: Commons.Style.normalFillFor(Commons.Color.popups.text, root.glassTint)
          borderSpec: Commons.Border.controlSpec("normal", Commons.Color.popups.text, root.glassTint)
          onRemoteUrlChanged: {
            if (!remoteUrl) artFetcher.lastAttempt = ""
            else artFetcher.fetchCurrent()
          }

          Process {
            id: artFetcher
            property string requestUrl: ""
            property string lastAttempt: ""

            function fetchCurrent() {
              const url = cover.remoteUrl
              if (!url || running || url === lastAttempt || url === cover.cachedUrl) return
              requestUrl = url
              lastAttempt = url
              const helper = decodeURIComponent(String(Qt.resolvedUrl("fetch-cover.py")).replace(/^file:\/\//, ""))
              command = ["/usr/bin/timeout", "--kill-after=1s", "5s", "/usr/bin/python3", "-I", helper, url]
              running = true
            }

            stdout: StdioCollector {
              onStreamFinished: {
                if (!text || artFetcher.requestUrl !== cover.remoteUrl) return
                cover.cachedImage = text
                cover.cachedUrl = artFetcher.requestUrl
              }
            }

            onExited: Qt.callLater(fetchCurrent)
          }

          Ui.SizedImage {
            id: art
            objectName: "artwork"
            anchors.fill: parent
            anchors.margins: Commons.Style.space(2)
            crop: true
            url: cover.playerArtwork && cover.cachedUrl === cover.playerArtwork ? cover.cachedImage : Media.artworkUrl(cover.playerArtwork)
          }

          Rectangle {
            anchors.fill: parent
            radius: Commons.Style.space(14)
            visible: art.status !== Image.Ready
            gradient: Gradient {
              GradientStop { position: 0; color: Qt.alpha(root.glassTint,.28) }
              GradientStop { position: .60; color: Qt.alpha(root.glassTint,.065) }
              GradientStop { position: 1; color: Qt.alpha(Commons.Color.popups.text,.082) }
            }
            border.color: Qt.alpha(root.glassTint,.30)
            Shape {
              anchors.centerIn: parent
              width: 32; height: 32
              scale: parent.width/68
              preferredRendererType: Shape.CurveRenderer
              ShapePath {
                fillColor: "transparent"
                strokeColor: Commons.Color.popups.text
                strokeWidth: 2
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: "M11.5 24 V8.5 L26 5 V20 M11.5 13 L26 9.5 M11.5 24 A4.5 3.45 -15 1 1 11.47 23.9 M26 20 A4.5 3.45 -15 1 1 25.97 19.9" }
              }
            }
          }
        }

        Column {
          anchors.verticalCenter: parent.verticalCenter
          width: Math.max(0, parent.width - cover.width - parent.spacing)
          spacing: Commons.Style.space(2)

          PlainLabel {
            objectName: "previewTrack"
            width: parent.width
            text: root.trackTitle || strings.t("panel.untitled")
            color: Commons.Color.popups.text
            font.pixelSize: Commons.Style.font.subtitle
            font.bold: true
          }

          PlainLabel {
            objectName: "previewArtist"
            width: parent.width
            text: root.trackArtist
            visible: text !== ""
            color: Commons.Color.popups.text
            font.pixelSize: Commons.Style.font.bodySmall
          }

          PlainLabel {
            objectName: "previewAlbum"
            width: parent.width
            text: root.trackAlbum
            visible: text !== ""
            color: Commons.Color.popups.text
            opacity: 0.86
            font.pixelSize: Commons.Style.font.caption
          }
        }
      }

      Column {
        width: parent.width
        visible: root.duration > 0

        Ui.PanelSlider {
          id: scrubber
          objectName: "scrubber"
          property double seekTrack: -1

          width: parent.width
          maximum: root.duration
          value: root.opened ? Media.position(root.player?.position, maximum) : 0
          enabled: root.canSeek
          step: 5
          knobSize: Commons.Style.space(11)
          trackColor: Commons.Style.selectedFillFor(Commons.Color.popups.text, root.glassTint)
          fillColor: root.glassTint
          knobColor: Commons.Color.popups.text
          Accessible.role: Accessible.Slider
          Accessible.name: strings.t("panel.position")
          activeFocusOnTab: enabled
          Keys.onLeftPressed: root.seek(value + (mirrored ? step : -step))
          Keys.onRightPressed: root.seek(value + (mirrored ? -step : step))
          onDraggingChanged: if (dragging) seekTrack = root.player?.uniqueId ?? -1
          onMoved: if (!dragging) seekTrack = root.player?.uniqueId ?? -1
          onReleased: function(seconds) {
            if (seekTrack === root.player?.uniqueId) root.seek(seconds)
          }

          Timer {
            interval: 250
            running: root.opened && root.playing && root.duration > 0 && root.player?.positionSupported === true
            repeat: true
            onTriggered: root.player?.positionChanged()
          }
        }

        Item {
          width: parent.width
          height: elapsed.implicitHeight

          PlainLabel {
            id: elapsed
            anchors.left: parent.left
            text: root.timeLabel(scrubber.liveValue)
            color: Commons.Color.popups.text
            font.pixelSize: Commons.Style.font.caption
          }

          PlainLabel {
            anchors.right: parent.right
            text: root.timeLabel(root.duration)
            color: Commons.Color.popups.text
            font.pixelSize: Commons.Style.font.caption
          }
        }
      }

      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Commons.Style.space(11)
        LayoutMirroring.enabled: false
        LayoutMirroring.childrenInherit: true

        TransportButton {
          symbol: "previous"
          Accessible.name: strings.t("controls.previous")
          enabled: root.player?.canGoPrevious === true
          onClicked: root.player?.previous()
        }

        TransportButton {
          symbol: root.playing ? "pause" : "play"
          Accessible.name: root.playing ? strings.t("controls.pause") : strings.t("controls.play")
          enabled: root.playing ? root.player?.canPause === true : root.player?.canPlay === true
          outlined: true
          onClicked: {
            if (root.playing) root.player?.pause()
            else root.player?.play()
          }
        }

        TransportButton {
          symbol: "next"
          Accessible.name: strings.t("controls.next")
          enabled: root.player?.canGoNext === true
          onClicked: root.player?.next()
        }
      }
    }
  }

  component TransportButton: Controls.Button {
    id: control
    required property string symbol
    property bool outlined: false

    anchors.verticalCenter: parent.verticalCenter
    implicitWidth: Math.max(Commons.Style.spacing.controlHeight, Commons.Style.space(outlined ? 42 : 36))
    implicitHeight: implicitWidth
    focusPolicy: Qt.TabFocus
    hoverEnabled: true
    autoRepeat: false
    opacity: enabled ? 1 : 0.45
    scale: down ? .91 : hovered ? 1.045 : 1
    Behavior on scale { NumberAnimation { duration: Commons.Style.duration(control.down ? 54 : 112); easing.type: Easing.OutCubic } }

    contentItem: Item {
      Shape {
        anchors.centerIn: parent
        width: 24; height: 24
        preferredRendererType: Shape.CurveRenderer
        scale: control.width / (control.outlined ? 43 : 44)
        ShapePath {
          fillColor: "transparent"
          strokeColor: control.hovered || control.down ? root.glassTint : Commons.Color.popups.text
          strokeWidth: control.symbol === "pause" ? 3.5 : 2.05
          capStyle: ShapePath.RoundCap
          joinStyle: ShapePath.RoundJoin
          PathSvg {
            path: control.symbol === "pause" ? "M8.5 5.8 V18.2 M15.5 5.8 V18.2"
              : control.symbol === "play" ? "M6 5.5 Q6 3.4 7.9 4.5 L19 11 Q20.6 12 19 13 L7.9 19.5 Q6 20.6 6 18.5 Z"
              : control.symbol === "previous" ? "M5 5 V19 M18.4 6 Q18.4 4.4 17 5.2 L7.5 11 Q6 12 7.5 13 L17 18.8 Q18.4 19.6 18.4 18 Z"
              : "M19 5 V19 M5.6 6 Q5.6 4.4 7 5.2 L16.5 11 Q18 12 16.5 13 L7 18.8 Q5.6 19.6 5.6 18 Z"
          }
        }
      }
    }
    background: Ui.BorderSurface {
      readonly property color ink: Commons.Color.popups.text
      readonly property color tint: root.glassTint
      radius: height/2
      color: control.down ? Commons.Style.pressedFillFor(ink, tint)
           : control.visualFocus ? Commons.Style.focusFillFor(ink, tint)
           : control.hovered ? Commons.Style.hoverFillFor(ink, tint)
           : control.outlined ? Qt.alpha(tint, .165) : "transparent"
      borderSpec: control.visualFocus ? Commons.Border.controlSpec("focus", ink, tint)
                : control.hovered ? Commons.Border.controlSpec("hover-cursor", ink, tint)
                : control.outlined ? Commons.Border.withWidth(Commons.Border.surfaceSpec("popups", "border", Commons.Color.popups.border, 1), 1)
                : Commons.Border.none()
      Behavior on color { ColorAnimation { duration: Commons.Style.duration(110) } }
    }
  }
}
