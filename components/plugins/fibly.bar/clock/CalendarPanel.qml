import QtQuick 6.11
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Calendar based on Omarchy's clock. The date model, locale, shortcuts,
// week-start and optional life progress settings keep their original behavior.
Panel {
  id: root
  moduleName: "omarchy.clock"
  ipcTarget: "omarchy.clock"
  manageIpc: false

  property var anchorItem: null

  // The bar tracks the widget mounted in its slot — BarWidget.qml — not this
  // nested panel. Everything the bar identifies a panel by has to be that
  // widget: the popout coordinator (and with it the open-panel dot under the
  // pill) compares against `slot.activeItem`, and switchPanelFrom looks the
  // slot up the same way.
  property var hostWidget: null
  readonly property var barIdentity: hostWidget || root

  // ---- Today. The wall clock keeps this honest across midnight so the
  //      highlight rolls over without the panel being reopened.
  property date today: new Date()
  readonly property string todayKey: Model.keyForDate(today)

  // The month on screen. Stepping moves this and nothing else: the grid is
  // a read-out, not a picker, so there is no per-day cursor to keep in sync.
  property int viewYear: today.getFullYear()
  property int viewMonth: today.getMonth()
  // A wheel notch steps one month, and a touchpad adds up its smaller deltas
  // until they make a notch's worth.
  property real wheelAccumulator: 0

  // Local noon, so a first of the month with no midnight (Havana, April 2012)
  // still names its own month; UTC would name the previous one west of Greenwich.
  readonly property date viewDate: new Date(viewYear, viewMonth, 1, 12)
  readonly property bool viewingCurrentMonth: viewYear === today.getFullYear() && viewMonth === today.getMonth()

  // Pinned to today, not to the month being browsed — stepping through the
  // calendar does not change how much of the year is gone.
  readonly property real yearDone: Model.yearProgress(today.getFullYear(), today.getMonth(), today.getDate())
  readonly property int yearDonePercent: Model.yearProgressPercent(today.getFullYear(), today.getMonth(), today.getDate())

  // Memento mori, for anyone who goes looking: double-tapping the year bar
  // asks for a birth year and a life expectancy, and a second bar tracks one
  // against the other. A birth year rather than an age, so it keeps counting
  // on its own. Without one the bar stays hidden.
  readonly property int birthYear: Model.parseBirthYear(setting("birthYear", 0), today.getFullYear())
  readonly property int age: Model.ageFromBirthYear(birthYear, today.getFullYear())
  readonly property int lifeExpectancy: Model.parseLifeExpectancy(setting("lifeExpectancy", 0))
  readonly property real lifeDone: Model.lifeProgress(age, lifeExpectancy)
  readonly property int lifeDonePercent: Model.lifeProgressPercent(age, lifeExpectancy)
  property bool editingLife: false

  // Unset falls through to the locale's own first day, so a fresh install
  // starts out matching the rest of the desktop rather than a hardcoded
  // convention. Clicking the grid's "W" heading writes the choice back to
  // shell.json.
  readonly property int weekStart: Model.normalizedWeekStart(setting("weekStartDay", null), labelLocale.firstDayOfWeek)
  // Names and the default week start follow the Omarchy language rather than
  // the system locale, which only catches up at the next login.
  readonly property var labelLocale: Qt.locale(Commons.I18n.formatLocale)
  // Qt's MMMM is the genitive form ("октября"), right beside a day but not
  // in a month heading, so the title takes the standalone name ("октябрь")
  // and lets each language order it against the year.
  readonly property string monthYearLabel: Commons.I18n.t("clock.monthYear")
    .arg(labelLocale.standaloneMonthName(viewMonth, Locale.LongFormat))
    .arg(viewDate.toLocaleDateString(labelLocale, "yyyy"))
  readonly property string nextWeekStartLabel: labelLocale.dayName(Model.toggledWeekStart(weekStart), Locale.LongFormat)
  readonly property var weekdays: Model.weekdayOrder(weekStart)
  readonly property var weeks: Model.monthGrid(viewYear, viewMonth, weekStart, todayKey)


  // Guarded so the widget renders before the bar is injected (the bar-widget
  // contract instantiates it bare).
  readonly property color contentForeground: bar ? bar.foreground : Commons.Color.foreground
  readonly property string contentFontFamily: bar ? bar.fontFamily : Style.font.family

  readonly property var glassPanel: panel
  readonly property color rim: root.bar?.glassRim ?? contentForeground
  readonly property color flash: root.bar?.glassFlash ?? Commons.Color.accent
  readonly property color spark: root.bar?.glassPalette?.accent ?? Commons.Color.accent
  readonly property int cellWidth: Math.min(Style.space(44), Math.max(Style.space(32),
      Math.floor((panel.contentWidth-panel.padding*2 - Style.space(5) - weekColumnWidth-gutterWidth-cellSpacing*8)/7)))
  readonly property int cellHeight: Style.space(32)
  readonly property int cellSpacing: Style.space(2)
  readonly property int weekColumnWidth: Style.space(26)
  readonly property int gutterWidth: Style.space(10)

  function open() {
    refresh()
    root.controller.show()
  }

  function close() {
    // Dismissing the panel mid-edit would otherwise leave the inputs up,
    // waiting behind a closed popup for the next time it opens.
    if (root.editingLife) root.cancelEditingLife()
    root.controller.hide()
  }

  function toggle() {
    if (root.opened) root.close()
    else root.open()
  }

  function switchPanel(direction) {
    if (root.bar && typeof root.bar.switchPanelFrom === "function")
      return root.bar.switchPanelFrom(root.barIdentity, direction)
    return false
  }

  function refresh() {
    root.today = new Date()
    root.goToToday()
  }

  // The same catch-up for the calendar's own clock, which is how today moves
  // after a sleep that crossed midnight. Its onDateChanged keeps a browsed
  // month, where refresh() would send it back to today.
  function resync() {
    clock.resync()
  }

  function goToToday() {
    root.viewYear = today.getFullYear()
    root.viewMonth = today.getMonth()
  }

  property real page: 1
  property int stepDirection: 1
  NumberAnimation {
    id: pageMotion
    target: root; property: "page"; from: 0; to: 1
    duration: Style.duration(132); easing.type: Easing.OutCubic
  }
  function moveMonth(delta) {
    var next = Model.stepMonth(viewYear, viewMonth, delta)
    root.viewYear = next.year
    root.viewMonth = next.month
    if (root.opened && !Style.reduceMotion) { stepDirection = Math.sign(delta); pageMotion.restart() }
  }

  function moveYear(delta) {
    moveMonth(delta * 12)
  }

  // Applied locally first so the panel redraws on the click itself; the
  // shell.json write comes back through the bar as the same value. With no
  // writable entry (the widget is not in the layout) it stays a session-only
  // preference rather than doing nothing. The host widget builds its own
  // entry when the label format is cycled, so it has to be kept in step or
  // it would write this key straight back out from a stale copy.
  function persistSettings(values) {
    var entry = { id: root.moduleName }
    for (var existing in root.settings) if (existing !== "id") entry[existing] = root.settings[existing]
    for (var key in values) entry[key] = values[key]

    root.settings = entry
    if (root.hostWidget && "settings" in root.hostWidget) root.hostWidget.settings = entry
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
  }

  function setWeekStart(day) {
    var next = Model.normalizedWeekStart(day, root.weekStart)
    if (next === root.weekStart) return
    persistSettings({ weekStartDay: Model.weekStartSettingName(next) })
  }

  function startEditingLife() {
    root.editingLife = true
    Qt.callLater(function() {
      var content = panel.loadedContent
      if (!content) return
      var bornField = content.bornField
      var expectancyField = content.expectancyField
      bornField.text = root.birthYear > 0 ? String(root.birthYear) : ""
      expectancyField.text = String(root.lifeExpectancy)
      bornField.selectAll()
      bornField.forceActiveFocus()
    })
  }

  function cancelEditingLife() {
    root.editingLife = false
    Qt.callLater(function() { if (panel.loadedContent) panel.loadedContent.forceActiveFocus() })
  }

  // Shared by both fields: Tab hops to the other one, Enter commits the pair,
  // Escape drops the lot.
  function handleLifeKey(event, other) {
    if (event.key === Qt.Key_Escape) {
      root.cancelEditingLife()
      event.accepted = true
    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      root.commitLife()
      event.accepted = true
    } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
      other.selectAll()
      other.forceActiveFocus()
      event.accepted = true
    }
  }

  // Double-tapping the life bar puts it away again. The expectancy stays in
  // the config so setting a birth year again brings your own number back
  // rather than the default.
  function clearLife() {
    if (root.birthYear <= 0) return
    persistSettings({ birthYear: 0 })
  }

  function commitLife() {
    var content = panel.loadedContent
    if (!content) return
    var bornField = content.bornField
    var expectancyField = content.expectancyField
    var born = Model.parseBirthYear(bornField.text, today.getFullYear())
    var span = Model.parseLifeExpectancy(expectancyField.text)
    if (born !== root.birthYear || span !== root.lifeExpectancy)
      persistSettings({ birthYear: born, lifeExpectancy: span })
    cancelEditingLife()
  }

  function toggleWeekStart() {
    setWeekStart(Model.toggledWeekStart(root.weekStart))
  }

  // English short day names, matching the rest of the interface.
  function weekdayLabel(weekday) {
    return String(labelLocale.dayName(weekday, Locale.ShortFormat)).toUpperCase()
  }

  WallClock {
    id: clock
    onDateChanged: {
      if (Model.keyForDate(clock.date) === String(root.todayKey)) return
      var followToday = root.viewingCurrentMonth
      root.today = clock.date
      if (followToday) root.goToToday()
    }
  }

  GlassPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.barIdentity
    bar: root.bar
    open: root.opened
    // Anchor under the widget rather than the middle of the bar, so the
    // popup follows wherever the widget is placed.
    centerOnBar: false
    focusTarget: panel.loadedContent
    padding: Style.space(15)
    contentWidth: panel.fittedContentWidth(Style.space(394))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      id: keyCatcher
      property alias bornField: bornField
      property alias expectancyField: expectancyField
      implicitHeight: calendarColumn.implicitHeight
      anchors.fill: parent
      blocked: root.editingLife
      onMoveRequested: function(dx, dy) {
        if (dx !== 0) root.moveMonth(dx)
        if (dy !== 0) root.moveYear(dy)
      }
      onActivateRequested: root.goToToday()
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t) {
        if (t === "[") root.moveMonth(-1)
        else if (t === "]") root.moveMonth(1)
        else if (t === "{") root.moveYear(-1)
        else if (t === "}") root.moveYear(1)
        else if (t === "t" || t === "T") root.goToToday()
        else if (t === "w" || t === "W") root.toggleWeekStart()
      }

      Flickable {
        id: calendarScroll
        anchors.fill: parent
        contentWidth: calendarColumn.width
        contentHeight: calendarColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height || contentWidth > width

        Column {
          id: calendarColumn
          // Never narrower than the grid. The popup width is capped to what
          // the screen allows, and a fixed seven-column grid would otherwise
          // lose its last days off the edge instead of scrolling.
          width: Math.max(calendarScroll.width, gridColumn.width)
          spacing: Style.space(8)

          // Date and navigation stay still as the six-week grid changes.
          Item {
            id: calendarHead
            width: gridColumn.width
            anchors.horizontalCenter: parent.horizontalCenter
            height: Math.max(Style.space(44), titleBlock.implicitHeight)
            Item {
              id: dayButton
              anchors.left: parent.left
              anchors.right: arrows.left
              anchors.rightMargin: Style.space(10)
              height: parent.height
              Rectangle {
                id: stamp
                width: Style.space(38)
                height: width
                radius: width*.31
                anchors.verticalCenter: parent.verticalCenter
                border.width: Style.spacing.hairline
                border.color: Qt.alpha(root.rim, .42)
                gradient: Gradient {
                  GradientStop { position: 0; color: Qt.alpha(root.flash,.49) }
                  GradientStop { position: .39; color: Qt.alpha(root.flash,.18) }
                  GradientStop { position: 1; color: Qt.alpha(root.rim,.064) }
                }
                scale: heroMouse.pressed ? .91 : heroMouse.containsMouse ? 1.045 : 1
                Behavior on scale { NumberAnimation { duration: Style.duration(98); easing.type: Easing.OutCubic } }
                Rectangle {
                  y: parent.height*.28; x: Style.space(5)
                  width: parent.width-x*2; height: Style.spacing.hairline
                  color: Qt.alpha(root.rim,.46)
                }
                Repeater {
                  model: 2
                  Rectangle {
                    required property int index
                    width: Style.space(3); height: Style.space(6); radius: width/2
                    y: Style.space(2)
                    x: stamp.width*(index ? .685 : .315)-width/2
                    color: Qt.alpha(root.rim,.92)
                  }
                }
                Text {
                  anchors.centerIn: parent
                  anchors.verticalCenterOffset: Style.space(5)
                  text: root.today.toLocaleDateString(root.labelLocale,"d")
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.space(16); font.weight: Font.DemiBold
                  color: root.contentForeground
                }
              }
              Column {
                id: titleBlock
                anchors.left: stamp.right
                anchors.leftMargin: Style.space(12)
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(1)
                Text {
                  width: parent.width
                  text: root.monthYearLabel
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.space(20)
                  font.weight: Font.DemiBold
                  fontSizeMode: Text.Fit
                  minimumPixelSize: Style.space(14)
                  textFormat: Text.PlainText
                  elide: Text.ElideRight
                  color: root.contentForeground
                }
                Text {
                  width: parent.width
                  text: root.viewingCurrentMonth ? root.today.toLocaleDateString(root.labelLocale, "dddd")
                       : Commons.I18n.t("clock.backToToday")
                  color: heroMouse.containsMouse ? root.rim : Qt.alpha(root.contentForeground,.78)
                  textFormat: Text.PlainText
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.bodySmall
                  elide: Text.ElideRight
                }
              }
              MouseArea {
                id: heroMouse
                anchors.fill: parent
                enabled: !root.viewingCurrentMonth
                hoverEnabled: enabled
                cursorShape: Qt.PointingHandCursor
                onClicked: root.goToToday()
                Accessible.role: Accessible.Button
                Accessible.name: Commons.I18n.t("clock.backToToday")
                Accessible.onPressAction: root.goToToday()
              }
            }

            Rectangle {
              id: arrows
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(76)
              height: Style.space(34)
              radius: height/2
              border.color: Qt.alpha(root.rim,.24)
              gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha(root.rim,.125) }
                GradientStop { position: 1; color: Qt.alpha(root.rim,.036) }
              }
              Rectangle {
                anchors.centerIn: parent
                height: parent.height*.42; width: Style.spacing.hairline
                color: Qt.alpha(root.rim,.19)
              }
              Row {
                anchors.fill: parent
                Repeater {
                  model: 2
                  MouseArea {
                    id: arrow
                    required property int index
                    readonly property int step: index ? 1 : -1
                    readonly property int direction: Commons.I18n.rightToLeft ? -step : step
                    width: arrows.width/2; height: arrows.height
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onClicked: root.moveMonth(step)
                    Accessible.role: Accessible.Button
                    Accessible.name: Commons.I18n.t(index ? "clock.nextMonth" : "clock.previousMonth")
                    Accessible.onPressAction: root.moveMonth(step)
                    Rectangle {
                      anchors.centerIn: parent
                      width: Math.min(parent.height,parent.width)-Style.space(5)
                      height: width
                      radius: height/2
                      color: Qt.alpha(root.rim,arrow.pressed ? .27 : .14)
                      opacity: arrow.containsMouse ? 1 : 0
                      Behavior on opacity { NumberAnimation { duration: Style.duration(78) } }
                    }
                    Item {
                      anchors.centerIn: parent
                      anchors.horizontalCenterOffset: (arrow.containsMouse ? 1 : 0)*arrow.direction
                      width: Style.space(12); height: width
                      scale: arrow.pressed ? .81 : 1
                      Behavior on scale { NumberAnimation { duration: Style.duration(85); easing.type: Easing.OutCubic } }
                      Repeater {
                        model: 2
                        Rectangle {
                          required property int index
                          width: parent.width*.61; height: Math.max(1.65,Style.space(2)*.9)
                          radius: height/2
                          x: (parent.width-width)*.5
                          y: (parent.height-height)/2 + (index ? .18 : -.18)*parent.height
                          rotation: arrow.direction*(index ? -44 : 44)
                          antialiasing: true
                          color: root.contentForeground
                        }
                      }
                    }
                  }
                }
              }
            }
          }

          // ---- Month grid: week numbers down a gutter on the left, then
          //      the seven day columns. Always six rows, so the popup is
          //      exactly as tall in February as it is in August.
          Item {
            width: parent.width
            height: gridColumn.y + gridColumn.height

            WheelHandler {
              onWheel: function(event) {
                var wheel = Util.wheelSteps(root.wheelAccumulator, event.angleDelta.y)
                root.wheelAccumulator = wheel.remainder
                if (wheel.steps !== 0) root.moveMonth(-wheel.steps)
              }
            }

            Column {
              id: gridColumn
              y: Style.space(9)
              opacity: .72+.28*root.page
              transform: Translate { x: root.stepDirection*Style.space(8)*(1-root.page) }
              anchors.horizontalCenter: parent.horizontalCenter
              spacing: Style.space(3)

              Row {
                id: headerRow
                spacing: root.cellSpacing

                // The week-number heading doubles as the week-start toggle.
                // It is the one control in the panel whose meaning is not
                // self-evident, so it carries a tooltip naming the day the
                // click will switch to.
                Rectangle {
                  width: root.weekColumnWidth
                  height: Style.space(16)
                  radius: Style.cornerRadius
                  color: weekStartMouse.containsMouse
                    ? Style.hoverFillFor(root.contentForeground, Commons.Color.accent)
                    : "transparent"

                  Text {
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: Commons.I18n.t("clock.weekShort")
                    color: weekStartMouse.containsMouse
                      ? Style.hoverStateColor(root.contentForeground, Commons.Color.accent)
                      : Qt.alpha(root.contentForeground,.63)
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.caption
                    font.letterSpacing: 1
                    font.bold: true
                  }

                  MouseArea {
                    id: weekStartMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleWeekStart()
                  }

                  PanelToolTip {
                    visible: weekStartMouse.containsMouse
                    text: Commons.I18n.t("clock.startWeeksOn").arg(root.nextWeekStartLabel)
                    fontFamily: root.contentFontFamily
                  }
                }

                Item {
                  width: root.gutterWidth
                  height: Style.space(16)
                }

                Repeater {
                  model: root.weekdays

                  Text {
                    textFormat: Text.PlainText
                    required property var modelData
                    width: root.cellWidth
                    height: Style.space(16)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: root.weekdayLabel(modelData)
                    color: Qt.alpha(root.contentForeground,.79)
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.caption
                    font.letterSpacing: 1
                    font.bold: true
                  }
                }
              }

              Repeater {
                model: root.weeks

                Row {
                  required property var modelData
                  spacing: root.cellSpacing

                  Text {
                    textFormat: Text.PlainText
                    width: root.weekColumnWidth
                    height: root.cellHeight
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: Commons.I18n.formatNumber(modelData.week)
                    color: Qt.alpha(root.contentForeground,.63)
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.caption
                  }

                  Item {
                    width: root.gutterWidth
                    height: root.cellHeight
                  }

                  Repeater {
                    model: modelData.days

                    Rectangle {
                      required property var modelData

                      width: root.cellWidth
                      height: root.cellHeight
                      radius: Style.cornerRadius
                      id: dateTile
                      color: "transparent"
                      Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(parent.width,parent.height)
                        height: width
                        radius: width/2
                        visible: dateTile.modelData.today || dateHover.hovered || opacity > 0
                        opacity: dateTile.modelData.today || dateHover.hovered ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Style.duration(86); easing.type: Easing.OutCubic } }
                        border.width: Style.spacing.hairline
                        border.color: dateTile.modelData.today ? Qt.alpha(root.spark,.93) : Qt.alpha(root.rim,.17)
                        gradient: Gradient {
                          GradientStop { position: 0; color: dateTile.modelData.today ? Qt.alpha(root.flash,.46) : Qt.alpha(root.rim,.13) }
                          GradientStop { position: 1; color: dateTile.modelData.today ? Qt.alpha(root.flash,.17) : Qt.alpha(root.rim,.052) }
                        }
                      }
                      HoverHandler { id: dateHover; blocking: false }
                      Text {
                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: Commons.I18n.formatNumber(modelData.day)
                        color: modelData.today ? root.contentForeground : modelData.inMonth
                          ? (modelData.weekend ? Qt.alpha(root.contentForeground,.79) : root.contentForeground)
                          : Qt.alpha(root.contentForeground,.58)
                        font.family: root.contentFontFamily
                        font.pixelSize: Style.font.body
                        font.bold: modelData.today
                      }
                    }
                  }
                }
              }
            }

            // Hairline down the week-number gutter, drawn only beside the
            // day rows so it does not cut through the header band. Placed
            // by x, so it follows the rows to the right edge when mirrored.
            Rectangle {
              readonly property real gutterOffset: root.weekColumnWidth + root.cellSpacing + Math.round((root.gutterWidth - width) / 2)
              x: LayoutMirroring.enabled
                ? gridColumn.x + gridColumn.width - gutterOffset - width
                : gridColumn.x + gutterOffset
              y: gridColumn.y + headerRow.height + gridColumn.spacing
              width: Style.spacing.hairline
              height: gridColumn.height - headerRow.height - gridColumn.spacing
              color: root.contentForeground
              opacity: 0.1
            }
          }

          // The year meter remains editable by double click.
          Item {
            width: parent.width
            height: yearBlock.y + yearBlock.height

            Item {
              id: yearBlock
              y: Style.space(6)
              anchors.horizontalCenter: parent.horizontalCenter
              width: gridColumn.width
              height: Math.max(yearLabel.implicitHeight, Style.space(10))

              TapHandler {
                enabled: !root.editingLife
                onDoubleTapped: root.startEditingLife()
              }

              Row {
                visible: root.editingLife
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(10)

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: Commons.I18n.t("clock.born")
                  textFormat: Text.PlainText
                  color: Qt.alpha(root.contentForeground,.79)
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.bodySmall
                  font.letterSpacing: 1
                }

                TextField {
                  id: bornField
                  width: Style.space(70)
                  anchors.verticalCenter: parent.verticalCenter
                  placeholderText: Commons.I18n.t("clock.year")
                  foreground: root.contentForeground
                  font.family: root.contentFontFamily
                  inputMethodHints: Qt.ImhDigitsOnly

                  Keys.onPressed: function(event) { root.handleLifeKey(event, expectancyField) }
                }

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  anchors.verticalCenterOffset: 0
                  leftPadding: Style.space(6)
                  text: Commons.I18n.t("clock.liveTo")
                  textFormat: Text.PlainText
                  color: Qt.alpha(root.contentForeground,.79)
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.bodySmall
                  font.letterSpacing: 1
                }

                TextField {
                  id: expectancyField
                  width: Style.space(60)
                  anchors.verticalCenter: parent.verticalCenter
                  placeholderText: "90"
                  foreground: root.contentForeground
                  font.family: root.contentFontFamily
                  inputMethodHints: Qt.ImhDigitsOnly

                  Keys.onPressed: function(event) { root.handleLifeKey(event, bornField) }
                }
              }

              Text {
                id: yearLabel
                textFormat: Text.PlainText
                visible: !root.editingLife
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: Commons.I18n.formatNumber(root.today.getFullYear())
                color: Qt.alpha(root.contentForeground,.79)
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
                font.letterSpacing: 1
              }

              Text {
                id: yearPercent
                textFormat: Text.PlainText
                visible: !root.editingLife
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: Commons.I18n.formatNumber(root.yearDonePercent) + "%"
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }

              Rectangle {
                id: yearTrack
                visible: !root.editingLife
                anchors.left: yearLabel.right
                anchors.right: yearPercent.left
                anchors.leftMargin: Style.space(12)
                anchors.rightMargin: Style.space(12)
                anchors.verticalCenter: parent.verticalCenter
                height: Style.space(4)
                radius: Style.cornerRadius > 0 ? height / 2 : 0
                color: Qt.rgba(root.contentForeground.r, root.contentForeground.g, root.contentForeground.b, 0.12)

                Rectangle {
                  width: Math.round(parent.width * root.yearDone)
                  height: parent.height
                  radius: parent.radius
                  gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.alpha(root.spark,.72) }
                    GradientStop { position: 1; color: root.flash }
                  }

                  Behavior on width { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
                }
              }
            }
          }

          // ---- Memento mori. Only here once someone has gone looking and
          //      given an age; the same rail as the year above it, measured
          //      against a nominal lifetime.
          Item {
            visible: root.birthYear > 0
            width: parent.width
            height: visible ? lifeBlock.height : 0

            Item {
              id: lifeBlock
              anchors.horizontalCenter: parent.horizontalCenter
              width: gridColumn.width
              height: Math.max(lifeLabel.implicitHeight, Style.space(10))

              Text {
                id: lifeLabel
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: Commons.I18n.t("clock.life")
                textFormat: Text.PlainText
                color: Qt.alpha(root.contentForeground,.79)
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
                font.letterSpacing: 1
              }

              Text {
                id: lifePercent
                textFormat: Text.PlainText
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: Commons.I18n.formatNumber(root.lifeDonePercent) + "%"
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }

              Rectangle {
                anchors.left: lifeLabel.right
                anchors.right: lifePercent.left
                anchors.leftMargin: Style.space(12)
                anchors.rightMargin: Style.space(12)
                anchors.verticalCenter: parent.verticalCenter
                height: Style.space(4)
                radius: Style.cornerRadius > 0 ? height / 2 : 0
                color: Qt.rgba(root.contentForeground.r, root.contentForeground.g, root.contentForeground.b, 0.12)

                Rectangle {
                  width: Math.round(parent.width * root.lifeDone)
                  height: parent.height
                  radius: parent.radius
                  gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.alpha(root.spark,.72) }
                    GradientStop { position: 1; color: root.flash }
                  }

                  Behavior on width { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
                }
              }

              TapHandler {
                onDoubleTapped: root.clearLife()
              }

              MouseArea {
                id: lifeMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.NoButton

                PanelToolTip {
                  visible: lifeMouse.containsMouse
                  text: "Memento Mori"
                  fontFamily: root.contentFontFamily
                }
              }
            }
          }

        }
      }
    }
  }
}
