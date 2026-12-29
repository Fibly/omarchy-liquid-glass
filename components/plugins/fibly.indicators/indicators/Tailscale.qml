import QtQuick 6.11
import Quickshell
import Quickshell.Io
import qs.Commons as Commons
import qs.Ui

GlassIndicator {
  id: root
  property string backendState: ""
  readonly property bool connected: backendState === "Running"
  // Only shown while connected; when disconnected it hides until hover like the others.
  active: connected
  activeText: "󰖂"
  inactiveText: "󰖂"
  inactiveTooltipText: activeTooltipText
  activeTooltipText: toggleProcess.running ? strings.t("busy")
    : connected ? strings.t("disconnect")
    : backendState === "Stopped" ? strings.t("connect")
    : backendState === "NeedsLogin" ? strings.t("needsLogin")
    : strings.t("unavailable")

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("../i18n")
  }

  Process {
    id: status
    command: ["/usr/bin/tailscale", "status", "--json", "--peers=false"]
    stdout: StdioCollector {
      onStreamFinished: {
        try { root.backendState = JSON.parse(text).BackendState || "" }
        catch (e) { root.backendState = "" }
      }
    }
  }

  Process {
    id: toggleProcess
    onExited: function(exitCode, exitStatus) {
      if (exitCode !== 0 || exitStatus !== 0)
        Quickshell.execDetached(["notify-send", "Tailscale", strings.t("toggleFailed")])
      status.running = true
    }
  }

  Timer {
    interval: 5000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: if (!toggleProcess.running) status.running = true
  }

  onPressed: function(button) {
    if (button !== Qt.LeftButton || toggleProcess.running) return
    if (!root.connected && root.backendState !== "Stopped") return
    toggleProcess.command = root.connected ? ["/usr/bin/tailscale", "down"]
                                          : ["/usr/bin/tailscale", "up", "--timeout=15s"]
    toggleProcess.running = true
  }
}
