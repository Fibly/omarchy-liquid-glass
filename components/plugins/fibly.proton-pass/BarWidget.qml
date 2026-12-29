import QtQuick 6.11
import Quickshell
import qs.Ui as Ui

Ui.BarWidget {
  id: root
  moduleName: "fibly.proton-pass"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Ui.BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    tooltipText: "Proton Pass"
    pressFeedbackButtons: Qt.LeftButton

    text: "\uf023"

    onPressed: function(mouseButton) {
      if (mouseButton !== Qt.LeftButton) return
      Quickshell.execDetached(["bash", "-c", [
        'data="${XDG_DATA_HOME:-$HOME/.local/share}"',
        'if [[ -f "$data/applications/Proton Pass.desktop" ]]; then',
        '  gio launch "$data/applications/Proton Pass.desktop" && exit 0',
        'fi',
        'for id in proton-pass me.proton.Pass; do',
        '  gtk-launch "$id" 2>/dev/null && exit 0',
        'done',
        'notify-send "Proton Pass" "Install the desktop app or the Omarchy web app to use this shortcut."'
      ].join("\n")])
    }
  }
}
