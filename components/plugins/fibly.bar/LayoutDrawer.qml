pragma ComponentBehavior: Bound
import QtQuick 6.11
import Quickshell
import Quickshell.Io
import qs.Commons
import "clock" as Clock
import "LayoutKit.js" as Kit

Item {
    id: edit
    required property var host
    readonly property bool isLayoutDrawer: true
    readonly property var glassPanel: panel
    readonly property string moduleName: "fibly.layout"
    property bool opened: false
    property bool popoutSwitchClosing: false
    property bool drawer: false
    property string zone: "left"
    property var moving: null
    property var landing: null
    property bool dragCancelled: false
    property point finger: Qt.point(0,0)
    readonly property bool dragging: !!moving
    function view(section) {
        zone=section
        selected=-1
        list.positionViewAtBeginning()
        transition.restart()
    }
    function dragPoint(point) {
        finger=point
        if (!moving || point.x<0 || point.x>body.width) { landing=null;return }
        if (point.y>=tabs.y && point.y<tabs.y+tabs.height && point.x>tabs.width/2) { landing={remove:true};return }
        if (point.y>=zones.y && point.y<=zones.y+zones.height) {
            landing={jump:zones.names[Math.min(2,Math.floor(point.x*3/zones.width))]}
            return
        }
        const y=point.y-list.y
        if (y<0 || y>list.height) { landing=null;return }
        const where=list.contentY+Math.min(y,list.contentHeight-1)
        const item=list.itemAt(Style.space(18),Math.min(where,list.originY+list.contentHeight-1))
        const row=item?.dataRow
        if (!row || !Kit.allowed(moving.entry,row.section)) { landing=null;return }
        const after=row.header || where-item.y>item.height/2
        let at=row.header ? 0 : row.position+(after?1:0)
        if (row.section===moving.section && moving.position<at) at--
        landing={to:row.section,at:at,y:Math.round(item.y-list.contentY+(after?item.height:0)),inside:item.inside}
    }
    function stopDrag(apply) {
        const pick=moving,drop=landing
        if (!apply) dragCancelled=true
        moving=null; landing=null
        if (!apply || !pick || !drop) return
        if (drop.remove) remove(pick)
        else if (drop.jump) move(pick,drop.jump,-1)
        else if (drop.to!==pick.section || drop.at!==pick.position) move(pick,drop.to,drop.at)
    }
    Timer {
        interval: 20; repeat:true; running:edit.dragging
        onTriggered: {
            const y=edit.finger.y-list.y
            if (y<0 || y>list.height) return
            const speed=y<25?-7:y>list.height-25?7:0
            if (!speed) return
            list.contentY=Math.max(list.originY,Math.min(list.originY+list.contentHeight-list.height,list.contentY+speed))
            edit.dragPoint(edit.finger)
        }
    }
    property var placement: null
    property string destination: ""
    property var plugins: []
    property var history: []
    property string feedback: ""
    property real savedY: 0
    property int selected: -1
    readonly property color ink: "#f5f7ff"
    readonly property color muted: "#b9c1d3"
    readonly property color accent: host.glassAccent
    readonly property color light: Qt.tint("#fff",Qt.alpha(accent,.54))
    readonly property var layout: host.layoutConfig
    readonly property var removed: host.barConfig.removedWidgets || []
    readonly property var catalog: Kit.catalogue(plugins,host.barWidgetRegistry.widgets,removed)
    readonly property var choices: Kit.available(layout,removed,catalog)
    // Size from the model, not from a partially materialized ListView.
    // Keep the field still as the user filters a long drawer.
    function rowHeight(r) {
        return Style.space(r.header ? 33 : r.saved!==undefined ? 44 : r.target ? 42 : 36)
    }
    readonly property int desiredHeight: {
        const chrome=Style.space(placement || destination ? 156 : 203)
        const contents=drawer && !placement ?
            Style.space(44)*choices.length + Style.space(33)*(Number(choices.some(r=>r.saved>=0))+Number(choices.some(r=>r.saved<0))) :
            rows.reduce((h,r)=>h+rowHeight(r),0)
        return Math.min(Style.space(742),chrome+Math.max(Style.space(96),contents))
    }
    readonly property var rows: {
        const result = []
        function group(text,section) { result.push({header:true,title:text,section:section||""}) }
        if (placement) {
            let popouts=false
            for (const k of Kit.main.concat(["quick","tray"])) {
                if (!Kit.allowed(placement.entry,k,catalog)) continue
                if (k==="left") group(labels.t("sections"))
                if (!popouts && !Kit.main.includes(k)) { group(labels.t("popouts")); popouts=true }
                result.push({title:region(k),target:k,here:k===placement.section})
            }
        } else if (drawer) {
            const query = search.text.trim().toLowerCase()
            for (const saved of [true,false]) {
                const subset = choices.filter(c=>(c.saved>=0)===saved && (!destination || Kit.allowed(c.entry,destination))
                    && (!query || c.title.toLowerCase().includes(query) || c.key.toLowerCase().includes(query)))
                if (!subset.length) continue
                group(labels.t(saved?"saved":"available"))
                for (const c of subset) result.push(c)
            }
        } else {
            const append = function(k) {
                const list = layout[k] || []
                group(k===zone && zone!=="center" ? labels.t("onBar") : region(k),k)
                list.forEach((entry,index)=>{
                    result.push({title:Kit.heading(entry,catalog),key:Kit.token(entry),entry:entry,
                            section:k,position:index,last:index+1===list.length})
                    const child = Kit.host(entry)
                    if (child && Kit.main.includes(k)) append(child)
                })
            }
            for (const k of zone==="center" ? ["centerBegin","center","centerEnd"] : [zone]) append(k)
        }
        return result
    }
    Translations { id: labels; directory: Qt.resolvedUrl("i18n") }
    Process {
        id: registryScan
        command: ["omarchy-shell","shell","listPlugins"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const items = JSON.parse(text)
                    if (Array.isArray(items)) edit.plugins=items
                } catch (e) { console.warn("Widget list unavailable",e) }
            }
        }
    }
    Timer { id: message; interval: 2250; onTriggered: edit.feedback="" }
    function region(k) {
        return labels.t(host.vertical && (k==="left"||k==="right") ? k==="left"?"top":"bottom" : k)
    }
    function show() {
        if (opened) { close(); return }
        if (!registryScan.running) registryScan.running=true
        feedback=""
        page(false,"")
        opened=true
    }
    function close() { stopDrag(false); opened=false }
    function closeForPopoutSwitch() {
        popoutSwitchClosing=true
        close()
        Qt.callLater(function(){ edit.popoutSwitchClosing=false })
    }
    function note(s) { feedback=s; message.restart() }
    function restoreY(y) {
        Qt.callLater(function(){
            list.forceLayout()
            list.contentY=list.originY+Math.max(0,Math.min(y,list.contentHeight-list.height))
        })
    }
    function page(library,k) {
        placement=null
        destination=k||""
        drawer=library
        search.text=""
        body.forceActiveFocus()
        selected=-1
        list.positionViewAtBeginning()
        transition.restart()
    }
    function back() {
        if (placement || destination) { page(false,""); restoreY(savedY) }
        else if (drawer && search.text) search.clear()
        else if (drawer) page(false,"")
        else close()
    }
    function change(op,desc,undo) {
        const y=list.contentY-list.originY
        let changed=false
        host.writeLayout(null,function(config) {
            const bar=config.bar
            const before={layout:Kit.copy(bar.layout),removed:Kit.copy(bar.removedWidgets || [])}
            const store=Kit.copy(before.removed)
            if (undo) {
                const action=edit.history[edit.history.length-1]
                if (!action || !Kit.equal(action.after,before)) {
                    edit.history=[]
                    return false
                }
                bar.layout=Kit.copy(action.before.layout)
                bar.removedWidgets=Kit.copy(action.before.removed)
                edit.history=edit.history.slice(0,-1)
            } else {
                if (!op(bar.layout,store)) return false
                bar.removedWidgets=store
                const after={layout:Kit.copy(bar.layout),removed:Kit.copy(store)}
                edit.history=edit.history.slice(-19).concat([{before,after}])
            }
            changed=true
            return true
        })
        if (changed && (placement || destination)) { page(false,""); restoreY(savedY) }
        else restoreY(y)
        note(changed?desc:labels.t("warning"))
        return changed
    }
    function undo() {
        if (history.length) change(null,labels.t("undone"),true)
    }
    function move(row,k,pos) {
        const ok=change((l,s)=>Kit.token(l[row.section][row.position])===row.key &&
            Kit.move(l,s,row.section,row.position,k,pos),labels.t("moved").arg(row.title).arg(region(k)))
        if (ok && selected>=0 && k===row.section) {
            selected+=pos-row.position
            list.positionViewAtIndex(selected,ListView.Contain)
        }
    }
    function remove(row) {
        change((l,s)=>Kit.token(l[row.section][row.position])===row.key &&
            Kit.remove(l,s,row.section,row.position),labels.t("removed").arg(row.title))
        selected=-1
    }
    function activate(value) {
        // Delegates may supply a QVariantMap with Qt sequence wrappers.
        const row=Kit.copy(value)
        feedback=""
        savedY=placement || destination ? savedY : list.contentY-list.originY
        if (row.header) {
            if (row.section) page(true,row.section)
        } else if (placement) {
            if (row.here) back()
            else move(placement,row.target,-1)
        } else if (drawer) {
            const k=destination||row.region
            const added=change((l,s)=>Kit.add(l,s,row,k,k===row.region ? row.index : -1),
                   labels.t("added").arg(row.title).arg(region(k)))
            // Keep useful multi-result filters, but don't leave the user
            // looking at a failed-search state after a successful restore.
            if (added && drawer && search.text) Qt.callLater(function() {
                if (edit.drawer && !edit.rows.length) search.clear()
            })
        } else {
            placement=row
            selected=-1
            list.positionViewAtBeginning()
            transition.restart()
        }
    }
    function step(offset) {
        if (!rows.length) return
        let j=selected<0 && offset<0 ? rows.length : selected
        for (let i=0;i<rows.length;i++) {
            j=(j+rows.length+offset)%rows.length
            if (!rows[j].header) { selected=j; list.positionViewAtIndex(j,ListView.Contain); return }
        }
    }
    component Label: Text {
        font.family: "Adwaita Sans"
        font.pixelSize: Style.space(14)
        color: edit.ink
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }
    component Action: Rectangle {
        id: btn
        property string icon: ""
        property string text: ""
        property string help: text
        property bool primary: false
        property bool caution: false
        readonly property bool over: actionMouse.containsMouse
        signal hit()
        implicitWidth: text ? btnText.implicitWidth+Style.space(24) : Style.space(30)
        implicitHeight: Style.space(30)
        radius: height/2
        color: primary ? Qt.alpha(edit.accent,actionMouse.pressed?.41:over?.32:.21)
             : Qt.alpha(caution ? "#ff8e93" : edit.ink,actionMouse.pressed?.19:over?.1:0)
        border.width: primary ? 1 : 0
        border.color: Qt.alpha(edit.light,.2)
        property bool secondary: false
        opacity: enabled ? (secondary ? (icon==="remove"?.52:0) : 1) : (secondary ? 0 : .26)
        Behavior on opacity { NumberAnimation { duration: Style.duration(87) } }
        scale: actionMouse.pressed?.93:1
        Behavior on color { ColorAnimation { duration: Style.duration(86) } }
        Behavior on scale { NumberAnimation { duration: Style.duration(92) } }
        Accessible.role: Accessible.Button
        Accessible.name: help
        Accessible.onPressAction: if (enabled) hit()
        DrawerIcon {
            anchors.centerIn: parent
            name: btn.icon
            visible: !!name
            width: Style.space(16); height: width
            ink: btn.over ? btn.caution ? "#ffb5b2" : edit.light : edit.muted
        }
        Label {
            id: btnText
            anchors.centerIn: parent
            text: btn.text
            font.pixelSize: Style.space(13); font.weight: Font.DemiBold
            color: btn.primary ? edit.light : edit.ink
        }
        MouseArea {
            id: actionMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.hit()
        }
    }
    Clock.GlassPanel {
        id: panel
        anchorItem: edit
        owner: edit
        bar: edit.host
        open: edit.opened
        padding: Style.space(16)
        contentWidth: fittedContentWidth(Style.space(410))
        contentHeight: cappedContentHeight(edit.desiredHeight)
        minimumSpan: cappedContentHeight(Style.space(742))
        fitDuringResize: true
        focusTarget: body

        Item {
            id: body
            anchors.fill: parent
            focus: true
            Keys.onPressed: e => {
                const row = edit.rows[edit.selected]
                if (edit.dragging) { if(e.key===Qt.Key_Escape) edit.stopDrag(false) }
                else if (e.key===Qt.Key_Escape) edit.back()
                else if (!edit.drawer && !edit.placement && (e.key===Qt.Key_Left || e.key===Qt.Key_Right)) {
                    edit.view(zones.names[(zones.names.indexOf(edit.zone)+(e.key===Qt.Key_Right?1:2))%3])
                }
                else if (e.key===Qt.Key_Z && e.modifiers & Qt.ControlModifier) edit.undo()
                else if (e.key===Qt.Key_Tab) edit.page(!edit.drawer,"")
                else if (e.key===Qt.Key_Up || e.key===Qt.Key_Down) {
                    const d = e.key===Qt.Key_Up ? -1 : 1
                    if ((e.modifiers & Qt.AltModifier) && row && row.section && !row.header) {
                        if ((d===-1 && row.position>0) || (d===1 && !row.last)) edit.move(row,row.section,row.position+d)
                    } else edit.step(d)
                } else if (e.key===Qt.Key_Delete && row && row.section && !row.header) edit.remove(row)
                else if (e.key===Qt.Key_Return || e.key===Qt.Key_Enter) {
                    if (row && !row.header) edit.activate(row)
                    else if (edit.drawer && search.text) {
                        const first=edit.rows.find(r=>!r.header)
                        if (first) edit.activate(first)
                    } else edit.close()
                } else if (edit.drawer && e.text && !search.activeFocus && !(e.modifiers & (Qt.ControlModifier|Qt.AltModifier))) {
                    search.forceActiveFocus()
                    search.insert(search.length,e.text)
                } else return
                e.accepted=true
            }
            Row {
                id: actions
                anchors.right: parent.right
                spacing: Style.space(7)
                Action { icon:"undo"; help:labels.t("undo"); enabled: edit.history.length>0; onHit: edit.undo() }
                Action { text:labels.t("done"); primary:true; onHit: edit.close() }
            }
            Action {
                id: backButton
                visible: !!edit.placement || !!edit.destination
                help:labels.t("back")
                icon:"back"
                onHit: edit.back()
            }
            Label {
                x: backButton.visible ? backButton.width+Style.space(4) : Style.space(3)
                width: actions.x-x-Style.space(5)
                height: actions.height
                font.pixelSize: Style.space(18)
                font.weight: Font.DemiBold
                text: edit.placement ? labels.t("moveTo") : edit.destination ? labels.t("add").arg(edit.region(edit.destination)) : labels.t("title")
            }
            Rectangle {
                id: tabs
                y: actions.height+Style.space(14)
                visible: !backButton.visible
                width: parent.width
                height: visible ? Style.space(38) : 0
                radius: height/2
                color: "#46040813"
                border.color: Qt.alpha(edit.ink,.09)
                Rectangle {
                    x: Style.space(3)+(edit.drawer?width:0); y: Style.space(3)
                    width: (parent.width-Style.space(6))/2
                    height: Math.max(0,parent.height-y*2)
                    radius: height/2
                    color: Qt.tint("#13ffffff",Qt.alpha(edit.accent,.14))
                    border.color: Qt.alpha(edit.light,.17)
                    Behavior on x { NumberAnimation { duration: Style.duration(169); easing.type: Easing.OutCubic } }
                }
                Repeater {
                    model: [labels.t("layout"), labels.t("drawer")]
                    Item {
                        id: tab
                        required property int index
                        required property string modelData
                        readonly property bool chosen: edit.drawer===(index===1)
                        width: tabs.width/2; height: tabs.height
                        x: width*index
                        Accessible.role: Accessible.PageTab
                        Accessible.name: modelData
                        Accessible.selected: chosen
                        Accessible.onPressAction: edit.page(index===1,"")
                        Row {
                            spacing: Style.space(7)
                            anchors.centerIn: parent
                            DrawerIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: tab.index===1?"drawer":"layout"
                                ink: tab.chosen?edit.light:edit.muted
                                width: Style.space(16); height: width
                            }
                            Label {
                                text: tab.index===1 && edit.landing?.remove ? labels.t("removeLabel") : tab.modelData
                                color: tab.chosen || tabMouse.containsMouse ? edit.ink : edit.muted
                                font.weight: Font.DemiBold
                                font.pixelSize: Style.space(13)
                            }
                            Label {
                                visible: tab.index===1
                                text: String(edit.choices.length)
                                color: edit.light
                                font.pixelSize: Style.space(12)
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        MouseArea {
                            id: tabMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (!tab.chosen) edit.page(tab.index===1,"")
                        }
                    }
                }
            }
            BarZones {
                id: zones
                editor: edit
                y:tabs.y+tabs.height+Style.space(9)
                width:parent.width; height:visible?Style.space(36):0
                visible:!edit.placement && !edit.drawer
                onChoose:section=>edit.view(section)
            }
            Rectangle {
                id: field
                visible: edit.drawer || !!edit.placement
                y: tabs.y+tabs.height+(tabs.visible ? Style.space(10) : 0)
                height: visible ? Style.space(36) : 0
                width: parent.width
                radius: Style.space(12)
                color: Qt.alpha(edit.ink,.054)
                border.color: Qt.alpha(edit.light,search.activeFocus?.53:.13)
                DrawerIcon {
                    x: Style.space(11); anchors.verticalCenter: parent.verticalCenter
                    width: Style.space(17); height: width
                    name: edit.placement?.key || "find"
                    ink: edit.placement ? edit.light : edit.muted
                }
                Label {
                    x: search.x; width: search.width; height: field.height
                    text: edit.placement?.title || labels.t("find")
                    visible: !search.text
                    color: edit.placement ? edit.ink : edit.muted
                }
                TextInput {
                    id: search
                    Accessible.name: labels.t("find")
                    visible: edit.drawer
                    x: Style.space(37)
                    width: Math.max(0,field.width-2*x); height: field.height
                    color: edit.ink
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: "Adwaita Sans"; font.pixelSize:Style.space(14)
                    clip: true
                    selectionColor: Qt.alpha(edit.accent,.5)
                    onTextChanged: { edit.selected=-1; list.positionViewAtBeginning() }
                }
                Action {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !!search.text
                    help: labels.t("reset"); icon:"clear"
                    onHit: search.clear()
                }
            }
            Label {
                id: footer
                height: Style.space(27)
                anchors.bottom: parent.bottom
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignBottom
                color: edit.feedback ? edit.light : edit.muted
                text: edit.dragging ? labels.t(edit.landing?.remove ? "release" : "drop") : edit.feedback || labels.t(edit.placement ? "moveHint" : edit.destination ? "placeHint" : edit.drawer ? "addHint" : "hint")
                font.pixelSize: Style.space(12)
            }
            Rectangle {
                anchors.bottom: footer.top
                width: parent.width; height: 1
                color: Qt.alpha(edit.ink,.12)
            }
            ListView {
                id: list
                y: (zones.visible ? zones.y+zones.height : field.y+field.height)+Style.space(5)
                width: parent.width
                height: Math.max(0,footer.y-y-Style.space(5))
                boundsBehavior: Flickable.StopAtBounds
                currentIndex: -1
                clip: true
                cacheBuffer: edit.dragging ? Math.ceil(list.contentHeight) : Style.space(90)
                model: edit.rows
                NumberAnimation {
                    id: transition
                    target: list; property:"opacity"; from:.42; to:1
                    duration: Style.duration(115); easing.type:Easing.OutCubic
                }
                delegate: DrawerRow {
                    id: row
                    required property var modelData
                    required property int index
                    dataRow: modelData
                    highlighted: edit.selected===index
                    width: list.width-Style.space(6)
                }
            }
            Rectangle {
                anchors.right: parent.right
                width: Style.space(3)
                radius: width/2
                height: Math.max(12,list.height*list.visibleArea.heightRatio)
                y: list.y+list.height*list.visibleArea.yPosition
                visible: list.contentHeight>list.height
                color: Qt.alpha(edit.ink,list.moving?.43:.19)
            }
            Rectangle {
                visible: edit.dragging && !!edit.landing?.to
                y: list.y+(edit.landing?.y||0)-height/2
                x: Style.space(edit.landing?.inside ? 20 : 6)
                width: list.width-x-Style.space(7)
                height: Style.space(2)
                radius: height/2
                color: edit.light
            }
            Rectangle {
                // The selected row and its insertion rule carry the gesture
                // inside the list. Show a label only over another destination.
                visible: edit.dragging && !edit.landing?.to
                width: Math.min(body.width-22,tag.implicitWidth+Style.space(32))
                height: Style.space(32);radius:height/2
                x: Math.max(4,Math.min(body.width-width-5,edit.finger.x+13))
                y: Math.max(0,Math.min(body.height-height,edit.finger.y-height-6))
                color: Qt.tint("#202231",Qt.alpha(edit.accent,.21))
                border.color: Qt.alpha(edit.light,.68)
                Label {
                    id:tag; anchors.centerIn:parent
                    width:Math.max(0,parent.width-Style.space(26))
                    text:edit.moving?.title||""
                    font.pixelSize: Style.space(13)
                }
            }
            Label {
                anchors.centerIn: list
                visible: !list.count
                text: labels.t(search.text?"none":"empty")
                color: edit.muted
            }
        }
    }
    component DrawerRow: Item {
        id: line
        required property var dataRow
        required property bool highlighted
        readonly property bool header: !!dataRow.header
        readonly property bool inside: ["quick","tray"].includes(dataRow.section)
        readonly property bool placed: !header && !!dataRow.section
        readonly property bool choice: !header && dataRow.saved!==undefined
        readonly property bool target: !!dataRow.target
        readonly property bool canAct: !!dataRow.section || !header
        readonly property real indent: inside ? Style.space(14) : 0
        height: edit.rowHeight(dataRow)
        Rectangle {
            visible: line.inside
            x: Style.space(7)
            y: line.header ? parent.height/2 : 0
            height: line.header || line.dataRow.last ? parent.height/2 : parent.height
            width: 1
            color: Qt.alpha(edit.light,.29)
        }
        Rectangle {
            x: line.indent; y: Style.space(1)
            height: parent.height-2*y
            width: parent.width-x
            radius: Style.space(10)
            color: Qt.alpha(edit.accent,hitArea.pressed?.23:line.highlighted?.16:watch.hovered && line.canAct?.11:0)
            Behavior on color { ColorAnimation { duration: Style.duration(75) } }
        }
        HoverHandler { id:watch; blocking:false; onHoveredChanged: if (hovered) edit.selected=-1 }
        MouseArea {
            id: hitArea
            anchors.fill: parent
            enabled: line.canAct
            cursorShape: Qt.PointingHandCursor
            Accessible.name: line.dataRow.title
            Accessible.role: Accessible.Button
            Accessible.onPressAction: edit.activate(line.dataRow)
            onClicked: edit.activate(line.dataRow)
        }
        MouseArea {
            id:grip
            visible:line.placed
            width: Style.space(26); height:line.height; x:line.indent
            cursorShape:pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            hoverEnabled:true
            preventStealing:true
            property point gripOrigin
            onPressed: mouse=>{ edit.dragCancelled=false; gripOrigin=mapToItem(body,mouse.x,mouse.y) }
            onPositionChanged:mouse=>{
                if (!pressed || edit.dragCancelled) return
                const p=mapToItem(body,mouse.x,mouse.y)
                if (!edit.moving && Math.hypot(p.x-gripOrigin.x,p.y-gripOrigin.y)>4)
                    edit.moving=Kit.copy(line.dataRow)
                if (edit.moving) edit.dragPoint(p)
            }
            onCanceled:edit.stopDrag(false)
            onReleased:edit.stopDrag(true)
            Grid {
                anchors.centerIn:parent;columns:2;spacing:Style.space(2)
                Repeater {
                    model:grip.visible?6:0
                    Rectangle {
                        width:Style.space(2); height:width; radius:width/2
                        color:Qt.alpha(edit.ink,grip.containsMouse ? .9 : .49)
                    }
                }
            }
        }
        DrawerIcon {
            id: symbol
            anchors.verticalCenter: parent.verticalCenter
            x: line.indent+Style.space(line.placed?29:9)
            visible: !line.header && !line.target
            width: Style.space(17); height: width
            name: line.dataRow.key || ""
            ink: edit.ink
            accent: edit.light
        }
        Label {
            id: caption
            x: line.indent+Style.space(line.header||line.target ? 9 : line.placed ? 56 : 36)
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0,endButtons.x-x-Style.space(4))
            text: line.dataRow.title
            color: line.header ? edit.light : edit.ink
            font.pixelSize: Style.space(line.header?12:14)
            font.weight: line.header ? Font.DemiBold : Font.Medium
        }
        Row {
            id:endButtons
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)
            Label {
                visible: line.placed && ["RemoteSession", "PasswordlessLogin"].includes(line.dataRow.key)
                anchors.verticalCenter: parent.verticalCenter
                text: labels.t("automatic")
                font.pixelSize: Style.space(12)
                color: edit.muted
                Accessible.description: labels.t("hidden")
                HoverHandler { blocking: false; onHoveredChanged: if (hovered) edit.note(labels.t("hidden")) }
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: (line.choice && !edit.destination) || !!line.dataRow.here
                font.pixelSize: Style.space(12)
                color: edit.muted
                text: line.choice ? edit.region(edit.destination || line.dataRow.region) : labels.t("here")
            }
            Action {
                visible: line.header && line.canAct || line.choice
                icon: line.dataRow.saved>=0 && !edit.destination ? "undo" : "add"
                help: labels.t(icon==="undo"?"restore":"addWidget")
                onHit: edit.activate(line.dataRow)
            }
            Action {
                visible: line.placed
                secondary: !watch.hovered && !line.highlighted && !over
                enabled: line.dataRow.position>0
                icon:"up"; help:labels.t("reorderUp")
                onHit: edit.move(line.dataRow,line.dataRow.section,line.dataRow.position-1)
            }
            Action {
                visible: line.placed
                secondary: !watch.hovered && !line.highlighted && !over
                enabled: !line.dataRow.last
                icon:"down"; help:labels.t("reorderDown")
                onHit: edit.move(line.dataRow,line.dataRow.section,line.dataRow.position+1)
            }
            Action {
                visible: line.placed
                secondary: !watch.hovered && !line.highlighted && !over
                caution:true
                icon:"remove"; help:labels.t("remove")
                onHit: edit.remove(line.dataRow)
            }
            Action {
                visible: line.placed || line.target
                icon:line.dataRow.here?"done":"next"; help:labels.t("moveButton")
                onHit: edit.activate(line.dataRow)
            }
        }
    }
}
