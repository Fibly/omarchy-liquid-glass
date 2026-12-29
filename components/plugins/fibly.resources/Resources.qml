import QtQuick 6.11
import QtQuick.Shapes
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
    id: root
    moduleName: "fibly.resources"
    implicitWidth: button.implicitWidth
    implicitHeight: button.implicitHeight
    property bool opened: false
    property Component glassComponent: null
    GlassPalette { id: localTones }
    property color glassTint: localTones.accent
    readonly property color bright: Qt.tint("#fbfdff",Qt.alpha(glassTint,.29))
    readonly property var glassPanel: glassComponent ? popup.item : null
    property bool popoutSwitchClosing: false
    signal customize()
    function closeForPopoutSwitch() {
        popoutSwitchClosing=true
        close()
        Qt.callLater(function(){ root.popoutSwitchClosing=false })
    }
    function open() { popup.active=true; opened=true }
    function close() { opened=false }
    function fraction(v) { return Number.isFinite(v) ? Math.max(0, Math.min(1, v)) : 0 }
    function pct(v) { return v < 0 || !Number.isFinite(v) ? "–" : I18n.formatNumber(Math.round(fraction(v)*100))+"%" }
    function size(bytes) { return strings.t("gib").arg(I18n.formatNumber(bytes/1073741824,bytes<107374182400?1:0)) }
    function pair(x) { return x ? strings.t("used").arg(size(x.used)).arg(size(x.total)) : "–" }
    function speed(x) {
        if (x<0) return "–"
        return x>=1048576 ? strings.t("mb").arg(I18n.formatNumber(x/1048576,1)) : strings.t("kb").arg(I18n.formatNumber(Math.round(x/1024)))
    }
    Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
    Sampler {
        id: stats
        awake: !!root.bar && !root.bar.sessionLocked && !root.bar.barHidden && !root.underFullscreen
        details: root.opened
    }
    BarIconButton {
        id: button
        bar: root.bar
        tooltipText: strings.t("tip").arg(root.pct(stats.cpu)).arg(root.pct(stats.ram)).arg(root.pct(stats.storage))
        onPressed: b => {
            if (b===Qt.RightButton && root.glassComponent) root.customize()
            else if (b===Qt.LeftButton || b===Qt.RightButton) { if(root.opened)root.close();else root.open() }
        }
        iconComponent: Component {
            Item {
                implicitWidth: 18; implicitHeight: 18
                width: 18; height: 18
                Column {
                    anchors.centerIn: parent
                    spacing: 2.3
                    Repeater {
                        model: 3
                        Rectangle {
                            id: rail
                            required property int index
                            property real amount: index===0 ? stats.cpu : index===1 ? stats.ram : stats.storage
                            width: 16; height: 2.7; radius: height/2
                            color: Qt.alpha(root.bar?.foreground ?? "white",amount >= 0 ? .35 : .18)
                            Rectangle {
                                height: parent.height
                                width: rail.width * root.fraction(rail.amount)
                                visible: width > 0
                                radius: Math.min(width, height) / 2
                                antialiasing: true
                                color: parent.index===0 ? root.bright : parent.index===1 ? Qt.tint(root.glassTint,"#66ffffff") : root.bar?.foreground ?? "white"
                                Behavior on width {
                                    enabled: rail.amount >= 0
                                    NumberAnimation { duration: Style.duration(245); easing.type:Easing.OutCubic }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    Loader {
        id: popup
        active:false
        sourceComponent: root.glassComponent ?? nativePanel
        onLoaded: {
            const p=item
            p.anchorItem=root
            p.bar=Qt.binding(()=>root.bar)
            p.owner=root
            p.padding=Style.space(18)
            p.content=body
            p.contentWidth=Qt.binding(()=>p.fittedContentWidth(Style.space(366)))
            p.contentHeight=Qt.binding(()=>p.fittedContentHeight(p.loadedContentHeight))
            p.focusTarget=Qt.binding(()=>p.loadedContent)
            p.open=Qt.binding(()=>root.opened)
        }
    }
    Component { id:nativePanel; KeyboardPanel { bar:null; anchorItem:null } }
    component Label: Text {
        font.family:"Adwaita Sans"
        font.pixelSize:Style.space(14)
        textFormat:Text.PlainText
        color:"#f7f9ff"
        elide:Text.ElideRight
        horizontalAlignment:Text.AlignLeft
        verticalAlignment:Text.AlignVCenter
    }
    component Meter: Column {
        id: row
        required property string title
        required property string detail
        required property real amount
        required property color tint
        spacing:Style.space(7)
        Item {
            width:row.width; height:Style.space(20)
            Label {
                id: caption
                text:row.title; font.weight:Font.DemiBold
                anchors.verticalCenter:parent.verticalCenter
            }
            Label {
                anchors {left:caption.right; leftMargin:Style.space(9);right:value.left;rightMargin:Style.space(7);verticalCenter:parent.verticalCenter}
                text:row.detail; color:"#c5e3ebf8";font.pixelSize:Style.space(12)
            }
            Label {
                id:value
                anchors {right:parent.right;verticalCenter:parent.verticalCenter}
                text:root.pct(row.amount)
                font.weight:Font.DemiBold; font.features: ({"tnum":1})
            }
        }
        Rectangle {
            width:row.width; height:Style.space(6);radius:height/2
            color:"#42ffffff"
            Rectangle {
                width: parent.width * root.fraction(row.amount)
                visible: width > 0
                height: parent.height
                radius: Math.min(width, height) / 2
                gradient:Gradient {
                    orientation:Gradient.Horizontal
                    GradientStop {position:0;color:row.tint}
                    GradientStop {position:1;color:Qt.tint(row.tint,"#8cffffff")}
                }
                Behavior on width {
                    enabled: row.amount >= 0
                    NumberAnimation { duration:Style.duration(245);easing.type:Easing.OutCubic }
                }
            }
        }
    }
    Component {
        id: body
        Column {
            id: card
            anchors.fill:parent
            spacing:Style.space(17)
            Keys.onEscapePressed:root.close()
            Item {
                width:card.width;height:Style.space(27)
                Label {
                    text:strings.t("title");font.pixelSize:Style.space(19);font.weight:Font.DemiBold
                    anchors.verticalCenter:parent.verticalCenter
                }
                Rectangle {
                    visible:stats.temperature>0
                    anchors {right:parent.right;verticalCenter:parent.verticalCenter}
                    width:reading.implicitWidth+Style.space(18);height:Style.space(24);radius:height/2
                    color:Qt.alpha(root.glassTint,.16);border.color:Qt.alpha(root.bright,.18)
                    Label {
                        id:reading
                        text:strings.t("temp").arg(I18n.formatNumber(stats.temperature))
                        anchors.centerIn:parent;color:root.bright;font.pixelSize:Style.space(13)
                    }
                }
            }
            Meter {
                width:card.width
                title:strings.t("processor")
                amount:stats.cpu
                detail:stats.previous?.threads ? strings.t("threads").arg(I18n.formatNumber(stats.previous.threads)) : strings.t("loading")
                tint:root.glassTint
            }
            Meter {
                width:card.width
                title:strings.t("memory")
                amount:stats.ram;detail:root.pair(stats.memory)
                tint:Qt.tint(root.glassTint,"#62d2ddff")
            }
            Meter {
                width:card.width
                title:strings.t("storage")
                amount:stats.storage;detail:root.pair(stats.disk)
                tint:Qt.tint("#9fcfff",Qt.alpha(root.glassTint,.36))
            }
            Rectangle { width:card.width;height:Style.spacing.hairline;color:"#38ffffff" }
            Item {
                width:card.width;height:Style.space(19)
                Label { id:name; text:strings.t("network");font.weight:Font.DemiBold; anchors.verticalCenter:parent.verticalCenter }
                Row {
                    anchors {left:name.right;leftMargin:Style.space(8);right:parent.right;verticalCenter:parent.verticalCenter}
                    Repeater {
                        model:2
                        Label {
                            required property int index
                            width: parent.width/2
                            text: index===0 ? "↓ "+root.speed(stats.download) : "↑ "+root.speed(stats.upload)
                            horizontalAlignment:Text.AlignRight
                            font.pixelSize:Style.space(13)
                            font.features:({"tnum":1})
                            color:root.bright
                        }
                    }
                }
            }
            Rectangle {
                visible: !!root.glassComponent
                width:card.width; height:Style.space(36); radius:Style.space(13)
                color:Qt.alpha(root.glassTint,edit.pressed ? .35 : edit.containsMouse ? .24 : .13)
                border.color:Qt.alpha(root.bright,.22)
                Behavior on color {ColorAnimation{duration:Style.duration(90)}}
                Label {anchors.centerIn:parent;text:strings.t("edit");font.weight:Font.Medium}
                MouseArea { id:edit;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor;onClicked:root.customize() }
            }
        }
    }
}
