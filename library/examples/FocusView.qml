pragma ComponentBehavior: Bound
import QtQuick
import "../qml" as FG
import "timer.js" as Countdown

Item {
    id: view
    property var session: Countdown.initial("25")
    readonly property bool running: session.phase === "Running"
    readonly property bool invalid: !session.total

    function toggle() {
        session = Countdown.toggle(session, Date.now())
    }

    function showControl(item) {
        if (!item.activeFocus || !scroll.interactive) return
        const top = item.mapToItem(scroll.contentItem, 0, 0).y
        const low = top + item.height + 8 - scroll.height
        scroll.contentY = Math.max(0, Math.min(scroll.contentHeight - scroll.height,
            Math.max(low, Math.min(scroll.contentY, top - 8))))
    }

    Keys.onEscapePressed: if (running) toggle()
    Timer {
        running: view.running
        repeat: true
        interval: view.session.left % 1000 || 1000
        onTriggered: view.session = Countdown.tick(view.session, Date.now())
    }
    Image {
        anchors.fill: parent
        source: "horizon.svg"
        fillMode: Image.PreserveAspectCrop
        clip: true
    }
    Flickable {
        id: scroll
        anchors.fill: parent
        contentWidth: width
        contentHeight: Math.max(height, card.height + 32)
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        FG.GlassPanel {
            id: card
            width: Math.max(1, Math.min(360, scroll.width - 32))
            height: body.implicitHeight + 2 * inset
            x: Math.round((scroll.width - width) / 2)
            y: Math.round((scroll.contentHeight - height) / 2)
            inset: scroll.width <= 340 ? FG.Tokens.spacePanel : FG.Tokens.spaceXl
            opaque: solid.checked
            reducedMotion: still.checked
            bright: true

            component Label: Text {
                font.family: FG.Tokens.fontSans
                font.pixelSize: FG.Tokens.typeBody
                textFormat: Text.PlainText
                color: FG.Tokens.colorText
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }
            Column {
                id: body
                x: card.inset
                y: card.inset
                width: card.width - 2 * card.inset
                spacing: FG.Tokens.spacePanel

                Item {
                    width: body.width
                    height: Math.max(title.implicitHeight, status.implicitHeight)
                    Label {
                        id: title
                        text: qsTr("Focus timer")
                        font.pixelSize: FG.Tokens.typePanelTitle
                        font.weight: FG.Tokens.weightStrong
                        anchors.left: parent.left
                        anchors.right: status.left
                        anchors.rightMargin: FG.Tokens.spaceSm
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                        id: status
                        text: view.session.phase
                        color: FG.Tokens.colorMuted
                        font.pixelSize: FG.Tokens.typeControl
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                Label {
                    objectName: "remaining"
                    width: body.width
                    font.pixelSize: Math.min(62, Math.max(42, scroll.width * .16))
                    font.weight: FG.Tokens.weightMedium
                    font.features: ({ "tnum": 1 })
                    font.letterSpacing: -1
                    text: Countdown.display(view.session)
                    horizontalAlignment: Text.AlignHCenter
                    Accessible.role: Accessible.StaticText
                    Accessible.name: qsTr("Time remaining") + " " + text
                }
                FG.GlassMeter {
                    width: body.width
                    label: qsTr("Elapsed")
                    value: Countdown.progress(view.session) / 100
                    reducedMotion: still.checked
                }
                Column {
                    width: body.width
                    spacing: FG.Tokens.spaceSm
                    Item {
                        width: body.width
                        height: minutes.implicitHeight
                        Label {
                            anchors.left: parent.left
                            anchors.right: minutes.left
                            anchors.rightMargin: FG.Tokens.spaceSm
                            anchors.verticalCenter: parent.verticalCenter
                            text: minutes.Accessible.name
                        }
                        FG.GlassField {
                            id: minutes
                            objectName: "minutes"
                            anchors.right: parent.right
                            width: 86
                            horizontalAlignment: TextInput.AlignHCenter
                            inputMethodHints: Qt.ImhDigitsOnly
                            Accessible.name: qsTr("Minutes")
                            Accessible.description: invalid ? errorText.text : ""
                            text: "25"
                            readOnly: view.running || view.session.phase === "Paused"
                            invalid: view.invalid
                            reducedMotion: still.checked
                            onTextEdited: view.session = Countdown.initial(text)
                            onActiveFocusChanged: view.showControl(minutes)
                            onAccepted: {
                                if (view.invalid) return
                                view.toggle()
                                primaryButton.forceActiveFocus(Qt.TabFocusReason)
                            }
                        }
                    }
                    Label {
                        id: errorText
                        width: body.width
                        visible: view.invalid
                        text: qsTr("Enter a whole number from 1 to 180.")
                        color: FG.Tokens.colorDanger
                        wrapMode: Text.Wrap
                        font.pixelSize: FG.Tokens.typeControl
                    }
                }
                Row {
                    width: body.width
                    spacing: FG.Tokens.spaceMd
                    FG.GlassButton {
                        id: primaryButton
                        objectName: "start"
                        text: Countdown.label(view.session)
                        primary: true
                        enabled: !view.invalid
                        width: (parent.width - parent.spacing) / 2
                        horizontalPadding: FG.Tokens.spaceSm
                        focus: true
                        reducedMotion: still.checked
                        onClicked: view.toggle()
                        onActiveFocusChanged: view.showControl(primaryButton)
                    }
                    FG.GlassButton {
                        id: reset
                        objectName: "reset"
                        text: qsTr("Reset")
                        enabled: view.session.phase !== "Ready"
                        width: primaryButton.width
                        horizontalPadding: FG.Tokens.spaceSm
                        reducedMotion: still.checked
                        onActiveFocusChanged: view.showControl(reset)
                        onClicked: {
                            if (view.invalid) minutes.text = "25"
                            view.session = Countdown.initial(minutes.text)
                            minutes.forceActiveFocus(Qt.TabFocusReason)
                            minutes.selectAll()
                        }
                    }
                }
                Rectangle { width: body.width; height: 1; color: "#33ffffff" }
                Column {
                    width: body.width
                    spacing: 6
                    FG.GlassSwitch {
                        id: solid
                        objectName: "solid"
                        text: qsTr("Solid panel")
                        width: body.width
                        reducedMotion: still.checked
                        onActiveFocusChanged: view.showControl(solid)
                    }
                    FG.GlassSwitch {
                        id: still
                        objectName: "still"
                        text: qsTr("Reduce motion")
                        width: body.width
                        reducedMotion: checked
                        onActiveFocusChanged: view.showControl(still)
                    }
                }
            }
        }
    }
}
