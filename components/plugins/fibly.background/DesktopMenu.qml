pragma ComponentBehavior: Bound
import QtQuick 6.11
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui

PanelWindow {
    id: menu
    required property var service
    required property Item sourceItem
    property bool opened: false
    // A full-screen picker can occlude the menu before the compositor
    // returns its final frame callback. Bound the exit even in that case.
    property bool closing: false
    Timer {
        id: release
        interval: Style.duration(120)
        onTriggered: menu.closing=false
    }
    property int cursor: -1
    property int pointX: 0
    property int pointY: 0
    readonly property bool custom: service.shell?.barConfig?.id==="fibly.bar"
    readonly property bool locked: !!service.shell?.sessionLocked
    readonly property int inset: Style.space(8)
    readonly property int rowH: Style.space(36)
    readonly property int count: custom?3:2
    readonly property int gutter: Style.space(10)
    readonly property var labels:[strings.t("wallpaper"),strings.t("themes"),strings.t("bar")]
    readonly property var icons:[
        "M5 4 H19 Q22 4 22 7 V17 Q22 20 19 20 H5 Q2 20 2 17 V7 Q2 4 5 4 Z M3 17 L9 11 L13 15 L16 12 L21 17 M18 8 A1 1 0 1 1 16 8 A1 1 0 1 1 18 8",
        "M12 2 C4 2 1 8 2.5 14 C4 20 10 23 14 21 C17 19 13 18 15 15 C17 13 22 16 22 10 C22 6 18 2 12 2 Z M6 11 V12 M10 7 V8 M15 6 V7 M18 9 V10 M8 16 V17",
        "M5 4 H19 Q22 4 22 7 V17 Q22 20 19 20 H5 Q2 20 2 17 V7 Q2 4 5 4 Z M2 10 H22 M6 7 H8 M17 7 H18"
    ]
    visible: opened || closing
    screen:sourceItem.QsWindow.window?.screen ?? null
    color:"transparent"
    anchors { left:true;top:true }
    exclusionMode:ExclusionMode.Ignore
    WlrLayershell.namespace:"fibly-desktop-menu"
    WlrLayershell.layer:WlrLayer.Overlay
    WlrLayershell.keyboardFocus:opened?WlrKeyboardFocus.Exclusive:WlrKeyboardFocus.None
    implicitWidth:Style.space(241)
    implicitHeight:inset*2+count*rowH+(custom?Style.space(9):0)
    margins.left:Math.max(gutter,Math.min(pointX,sourceItem.width-implicitWidth-gutter))
    margins.top:Math.max(gutter,Math.min(pointY,sourceItem.height-implicitHeight-gutter))
    mask:Region { item: menu.opened?card:null }
    onLockedChanged: if (locked) close()
    function showAt(x,y) {
        if (locked || !sourceItem.visible) return
        release.stop()
        cursor=-1
        pointX=Math.round(x)
        pointY=Math.round(y)
        opened=true
        closing=false
        Qt.callLater(function(){ if (menu.opened) card.forceActiveFocus() })
    }
    function close() {
        if (!opened) return
        closing=!Style.reduceMotion && !locked && sourceItem.visible
        opened=false
        if (closing) release.restart()
    }
    function choose(i) {
        if (!opened || locked || i<0 || i>=count) return
        close()
        if (i===0) service.openSelector()
        else if (i===1) service.openThemeSwitcher()
        else Util.execArgv(["omarchy-shell","glassbar","customize"])
    }
    HyprlandFocusGrab {
        active:menu.opened && menu.backingWindowVisible
        windows:[menu]
        onCleared:menu.close()
    }
    Translations {id:strings;directory:Qt.resolvedUrl("i18n")}
    GlassPalette {id:tones}
    Ui.BorderSurface {
        id:card
        anchors.fill:parent
        radius:Style.space(17)
        color:Qt.alpha("#191822",.74)
        borderSpec:Border.withWidth(Border.surfaceSpec("popups","border",Commons.Color.popups.border,1),1)
        property real amount:menu.opened?1:0
        opacity:amount
        scale:.967+.033*amount
        transformOrigin:Item.TopLeft
        Behavior on amount {
            NumberAnimation {
                duration: Style.duration(menu.opened?130:106)
                easing.type:menu.opened ? Easing.OutCubic : Easing.InQuad
            }
        }
        focus:true
        Keys.onEscapePressed:menu.close()
        Keys.onDownPressed:menu.cursor=(menu.cursor+1)%menu.count
        Keys.onUpPressed:menu.cursor=menu.cursor<1?menu.count-1:menu.cursor-1
        Keys.onReturnPressed:menu.choose(menu.cursor)
        Keys.onEnterPressed:menu.choose(menu.cursor)
        GlassPlate {
            anchors.fill:parent;anchors.margins:1
            curve:card.radius;tint:tones.glow;reflected:tones.reflection;shade:.16
        }
        Rectangle {
            visible:menu.custom
            x:menu.inset+Style.space(9); y:menu.inset+menu.rowH*2+Style.space(4)
            width:parent.width-2*x; height:1; color:"#35d8e7ff"
        }
        Repeater {
            model:menu.count
            Rectangle {
                id:row
                required property int index
                x:menu.inset
                y:menu.inset+menu.rowH*index+(index===2?Style.space(9):0)
                height:menu.rowH; width:card.width-2*x
                radius:Style.space(10)
                color:Qt.alpha(tones.accent,hit.pressed?.27:menu.cursor===index?.17:0)
                Behavior on color { ColorAnimation {duration:Style.duration(91)} }
                Accessible.role:Accessible.MenuItem
                Accessible.name:label.text
                Accessible.onPressAction: menu.choose(row.index)
                Item {
                    id:icon
                    anchors.verticalCenter:parent.verticalCenter
                    x:Style.space(11); width:Style.space(17);height:width
                    Shape {
                        anchors.centerIn:parent; width:24;height:24;scale:icon.width/24
                        preferredRendererType:Shape.CurveRenderer
                        ShapePath {
                            strokeColor:Qt.tint("#eaf3ff",Qt.alpha(tones.accent,.47))
                            strokeWidth:1.9;joinStyle:ShapePath.RoundJoin;capStyle:ShapePath.RoundCap
                            fillColor:"transparent"
                            PathSvg {path:menu.icons[row.index]}
                        }
                    }
                }
                Text {
                    id:label
                    x:icon.x+icon.width+Style.space(12);height:parent.height;width:parent.width-x-Style.space(9)
                    verticalAlignment:Text.AlignVCenter
                    text:menu.labels[row.index];color:"#f8f9ff"
                    font.family:"Adwaita Sans";font.pixelSize:Style.space(14)
                    elide:Text.ElideRight;textFormat:Text.PlainText
                }
                MouseArea {
                    id:hit
                    anchors.fill:parent; hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                    onPositionChanged:menu.cursor=row.index
                    onEntered:menu.cursor=row.index
                    onExited:if(menu.cursor===row.index)menu.cursor=-1
                    onClicked:menu.choose(row.index)
                }
            }
        }
    }
}
