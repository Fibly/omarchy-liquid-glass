import QtQuick
import QtTest
import "../examples" as Examples

Item {
    width: 320
    height: 310

    Examples.FocusView {
        id: timer
        anchors.fill: parent
    }
    TestCase {
        name: "FocusTimer"
        when: windowShown
        function test_keyboard() {
            const minutes = findChild(timer, "minutes")
            const start = findChild(timer, "start")
            const reset = findChild(timer, "reset")
            const still = findChild(timer, "still")
            const solid = findChild(timer, "solid")
            const remaining = findChild(timer, "remaining")
            compare(remaining.text, "25:00")
            minutes.forceActiveFocus(Qt.TabFocusReason)
            minutes.selectAll()
            keyClick(Qt.Key_0)
            verify(minutes.invalid)
            verify(!start.enabled)
            minutes.selectAll()
            keyClick(Qt.Key_1)
            compare(remaining.text, "01:00")
            keyClick(Qt.Key_Return)
            verify(timer.running)
            verify(start.activeFocus)
            keyClick(Qt.Key_Escape)
            compare(timer.session.phase, "Paused")
            keyClick(Qt.Key_Return)
            verify(timer.running)
            keyClick(Qt.Key_Tab)
            verify(reset.activeFocus)
            keyClick(Qt.Key_Space)
            compare(timer.session.phase, "Ready")
            verify(minutes.activeFocus)
            verify(!minutes.readOnly)
            keyClick(Qt.Key_Tab)
            verify(start.activeFocus)
            keyClick(Qt.Key_Tab)
            verify(solid.activeFocus)
            keyClick(Qt.Key_Space)
            verify(solid.checked)
            keyClick(Qt.Key_Tab)
            verify(still.activeFocus)
            keyClick(Qt.Key_Space)
            verify(still.checked)
            const pos = still.mapToItem(timer, 0, still.height)
            verify(pos.y <= timer.height)
        }
    }
}
