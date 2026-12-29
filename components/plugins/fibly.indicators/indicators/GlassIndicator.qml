import QtQuick 6.11
import qs.Commons
import qs.Ui

BarIconButton {
  id: root

  property string moduleName: ""
  property var settings: ({})
  property string activeText: ""
  property string inactiveText: activeText
  property string activeTooltipText: ""
  property string inactiveTooltipText: activeTooltipText
  property string indicatorBlock: "single"
  property var indicatorHost: null
  // Status-only indicators disappear when inactive.
  property bool revealWhenInactive: true
  readonly property bool effectiveActive: active
  readonly property bool inactiveRevealed: !effectiveActive && revealWhenInactive && !!indicatorHost && indicatorHost.revealInactiveIndicators

  function extractData(raw) {
    return Util.parseModuleJson(raw)
  }

  // The parent clips and fades the exit. Do not zero the icon first.
  opacity: effectiveActive || tooltipHovered ? 1 : .82
  visible: (effectiveActive || revealWhenInactive) && (text !== "" || keepSpace)
  text: effectiveActive ? activeText : inactiveText
  tooltipText: effectiveActive ? activeTooltipText : inactiveTooltipText
  keepSpace: true
  dimmed: false
  concealed: !effectiveActive && !inactiveRevealed
  interactive: enabled && (effectiveActive || inactiveRevealed)
  useActiveColor: false
  maintainIndicatorReveal: indicatorBlock !== "single"
  revealHost: indicatorHost
  horizontalMargin: 5
  verticalPadding: 5
  fixedWidth: vertical ? -1 : Style.bar.statusSlot
  fixedHeight: vertical ? Style.bar.statusSlot : -1
}
