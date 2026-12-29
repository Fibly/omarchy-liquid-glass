pragma ComponentBehavior: Bound
import QtQuick 6.11
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui

// Selection and filesystem actions stay in ImagePicker so the overlay and
// command-line selector share the same keyboard and result-file lifecycle.
Item {
    id: gallery
    required property var picker
    property bool preview: false
    property bool grid: false
    property bool ready: false
    property real arrival: 0
    property real magnify: preview ? 1 : 0
    property int direction: 1
    property int previous: -1
    property var palette: ({})
    property string failedFile: ""
    property bool second: false
    property real mixAmount: 1
    readonly property bool themes: picker.themeMode || picker.themeRequest
    readonly property bool filterable: picker.filterable
    readonly property bool files: !themes && !picker.backgroundMode
    readonly property var matches: picker.matchingImageIndices
    readonly property int index: matches.indexOf(picker.selectedIndex)
    readonly property int count: matches.length
    readonly property var entry: index>=0 ? picker.imageArray[matches[index]] : null
    readonly property string path: entry?.thumbnailPath || ""
    readonly property string file: entry?.filePath || ""
    readonly property string appliedPath: picker.backgroundMode ? picker.currentBackgroundPath : picker.selectedImage
    readonly property bool activeSelection: !!file && file===appliedPath
    readonly property bool rtl: Commons.I18n.rightToLeft
    readonly property int side: rtl ? -1 : 1
    readonly property real aspect: width/Math.max(1,height)
    readonly property int rim: Style.space(14)
    readonly property int controlsH: Style.space(shortScreen?46:56)
    readonly property bool shortScreen: height<605
    readonly property bool narrow: width<680
    readonly property int filmH: Style.space(shortScreen?58:79)
    readonly property real ratio: themes ? 16/9 : Math.min(2.35,Math.max(1.36,aspect))
    readonly property int available: Math.max(108,height-Style.space(72)-controlsH-filmH-rim)
    readonly property real frameW: Math.min(Math.max(240,width-Style.space(narrow?32:80)),
                     Math.max(Style.space(535),Math.min(Style.space(898),Math.round(available*ratio)+2*rim)))
    readonly property int photoH: Math.round(Math.min(available,(frameW-rim*2)/ratio))
    readonly property int fullHeight: photoH + controlsH + filmH + rim
    readonly property int columns: count===1 ? 1 : Math.min(Math.max(2,Math.min(6,Math.round((frameW-2*rim)/Style.space(168)))),
        count<=4 && count!==3 ? 2 : count<=6 || count===9 ? 3 : count<=8 ? 4 : 6)
    readonly property int gridRows: Math.max(1,Math.ceil(count/columns))
    readonly property int gridCell: Math.floor((frameW-2*rim+Style.space(8))/columns)
    readonly property int gridHeight: {
        const room=Math.floor((fullHeight-controlsH-Style.space(10))/gridRows)
        const normal=Math.round(gridCell*.61+Style.space(24))
        const max=Math.round(gridCell*.75+Style.space(24))
        return room>=normal ? Math.min(max,room) : Math.min(normal,fullHeight-controlsH-Style.space(10))
    }
    property real frameH: grid && !filterable ? Math.min(fullHeight,controlsH+gridHeight*gridRows+Style.space(10)) : fullHeight
    Behavior on frameH { enabled:gallery.ready; NumberAnimation {duration:Style.duration(177);easing.type:Easing.OutCubic} }
    readonly property color white: "#f7f9ff"
    property color tint: palette.accent || picker.selectedBorder || "#cbb6fa"
    readonly property color pearl: Qt.tint("#f5f8ff",Qt.alpha(tint,.4))
    readonly property bool loaded: !!file && (second ? b : a).file===path && (second?b:a).status===Image.Ready
    readonly property real snap: (1-arrival)*Style.space(13)
    readonly property real frameX: Math.round((width-frameW)/2)
    readonly property real frameY: Math.round((height-frameH)/2)+snap
    readonly property var edge: Border.withWidth(Border.surfaceSpec("popups","border", Commons.Color.popups.border,1),1)
    Behavior on tint { ColorAnimation { duration:Style.duration(168) } }
    Behavior on magnify { NumberAnimation { duration:Style.duration(230); easing.type:Easing.InOutCubic } }
    Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

    function title(i) {
        const row=picker.imageArray[matches[i]]
        if (!row) return ""
        if (themes) return picker.labelForPath(row.filePath)
        if (files) return row.fileName
        const raw=picker.nameForPath(row.filePath)
        const clean=raw.replace(/^\d+\s*[-_]\s*(?=\S)/,"").replace(/\s+-\s+\d{5,}$/,"").replace(/[_-]+/g," ").trim()
        const numbered=raw.match(/\s+-\s+(\d{5,})$/)
        if (!clean || /^[#\s.]+$/.test(clean))
            return strings.t("wall").arg(numbered?numbered[1]:i+1)
        return clean[0].toUpperCase()+clean.slice(1)
    }
    function n(i) { return String(i).padStart(2,"0") }
    function select(i) {
        if(count>0 && picker.opened) picker.select(matches[(i+count)%count])
    }
    function togglePreview() { if (grid) grid=false; preview=!preview }
    function toggleGrid() { preview=false; grid=!grid }
    property bool firstPosition: true
    function showSelection() {
        if (!count || !ready) return
        if (grid) {
            if (all.count>index) all.positionViewAtIndex(index,GridView.Contain)
        } else if (strip.count>index) {
            const desired=strip.originX+(index+.5)*strip.step-strip.width/2
            const x=Math.max(strip.originX,Math.min(strip.originX+strip.contentWidth-strip.width,desired))
            scroll.stop()
            if (firstPosition || Math.abs(x-strip.contentX)>strip.width*1.5 || Style.reduceMotion) strip.contentX=x
            else { scroll.to=x; scroll.restart() }
            firstPosition=false
        }
    }
    function key(event) {
        const k=Util.readingKey(event)
        if (filterable && picker.opened) {
            if (event.key===Qt.Key_Delete && !(event.modifiers & (Qt.ControlModifier|Qt.AltModifier|Qt.MetaModifier))) {
                if (count && picker.layoutSettled && !preview) picker.requestDeleteSelectedTheme()
                return true
            }
            if (Util.editsFilter(event,picker.filterText)) {
                picker.updateFilter(Util.editedFilter(event,picker.filterText))
                return true
            }
            if (event.text && event.text.length===1 && event.text.charCodeAt(0)>=32 && event.text.charCodeAt(0)!==127
                && (event.modifiers===Qt.NoModifier || event.modifiers===Qt.ShiftModifier)
                && (event.key!==Qt.Key_Space || picker.filterText)) {
                preview=false
                picker.updateFilter(picker.filterText+event.text)
                return true
            }
        }
        if (event.key===Qt.Key_Escape) {
            if (preview) preview=false
            else if (filterable && picker.filterText) picker.updateFilter("")
            else if (grid) grid=false
            else picker.cancel()
        } else if (!picker.opened || !count) return true
        else if (event.key===Qt.Key_Space) togglePreview()
        else if (event.key===Qt.Key_G) toggleGrid()
        else if (event.key===Qt.Key_Home) select(0)
        else if (event.key===Qt.Key_End) select(count-1)
        else if (event.key===Qt.Key_Up || event.key===Qt.Key_Down) {
            const d=event.key===Qt.Key_Up ? -1 : 1
            if (grid) select(Math.min(count-1,Math.max(0,index+columns*d)))
            else select(index+d)
        } else if (k===Qt.Key_Left || event.key===Qt.Key_Backtab || event.key===Qt.Key_Tab && event.modifiers&Qt.ShiftModifier) select(index-1)
        else if (k===Qt.Key_Right || event.key===Qt.Key_Tab) select(index+1)
        else if (event.key===Qt.Key_Return || event.key===Qt.Key_Enter) {
            if (picker.layoutSettled && file && (!picker.backgroundMode || failedFile!==file)) apply()
        } else return false
        return true
    }
    function apply() {
        if (activeSelection && !picker.requestActive) picker.cancel()
        else picker.applySelected()
    }
    Component.onCompleted: {
        ready=true
        arrival=1
        refresh()
    }
    Connections {
        target: gallery.picker
        function onOpenedChanged() {
            gallery.arrival=gallery.picker.opened?1:0
            if (!gallery.picker.opened) { prepare.stop(); load.stop() }
            else { gallery.firstPosition=true; gallery.refresh(); Qt.callLater(gallery.showSelection) }
        }
    }
    Behavior on arrival {
        NumberAnimation { duration:Style.duration(gallery.picker.opened?182:128); easing.type:Easing.OutCubic }
    }
    onGridChanged: Qt.callLater(showSelection)
    onFrameWChanged: if (ready) Qt.callLater(showSelection)
    onPathChanged: if (ready) refresh()
    onIndexChanged: if (ready) { Qt.callLater(showSelection); refresh() }
    function refresh() {
        if (previous>=0 && count>1 && previous!==index) {
            let delta=index-previous
            if (Math.abs(delta)>count/2) delta-=Math.sign(delta)*count
            direction=Math.sign(delta)*side
        }
        if (previous<0) Qt.callLater(showSelection)
        previous=index
        failedFile=""
        if (!path || !picker.opened) return
        load.restart()
        prepare.restart()
    }
    Timer {
        id: prepare
        interval: 175
        onTriggered: {
            if (!gallery.picker.opened || !gallery.file) return
            if (gallery.picker.backgroundMode && !gallery.activeSelection && !Util.isVideoPath(gallery.file))
                Util.execArgv(["omarchy-shell","background","prepare",gallery.file])
            if (sample.running) { restart(); return }
            sample.path=gallery.path
            sample.running=true
        }
    }
    Process {
        id: sample
        property string path
        command: ["/usr/bin/python3", Quickshell.env("HOME")+"/.config/quickshell/command-palette/wallpaper.py",path]
        stdout: StdioCollector {
            onStreamFinished: {
                if (sample.path!==gallery.path) return
                try { gallery.palette=JSON.parse(text)||{} } catch (_) { gallery.palette={} }
            }
        }
    }
    Timer {
        id: load
        interval: 12
        onTriggered: {
            if (!gallery.path || !gallery.picker.opened) return
            if (glide.running && gallery.mixAmount<.94) { restart(); return }
            if (gallery.loaded) return
            const next=gallery.second?a:b
            if (next.file===gallery.path && next.status===Image.Ready) next.reveal()
            else {
                if (next.status===Image.Error) next.file=""
                next.file=gallery.path
            }
        }
    }
    NumberAnimation {
        id: glide; target:gallery; property:"mixAmount"; from:0; to:1
        duration: Style.duration(174); easing.type:Easing.OutCubic
    }
    component Label: Text {
        color:gallery.white; textFormat:Text.PlainText
        font.family:"Adwaita Sans"; font.pixelSize:Style.space(14)
        elide:Text.ElideRight; verticalAlignment:Text.AlignVCenter
    }
    component Photo: Image {
        id: photo
        property string file: ""
        readonly property bool current:(photo===b)===gallery.second
        anchors.fill:parent
        source: file ? Util.fileUrl(file) : ""
        // The picker uses the indexed thumbnail. The background service
        // preloads the actual original separately for a full-resolution swap.
        sourceSize: Qt.size(Math.min(2560,Math.round(gallery.width*Screen.devicePixelRatio)),Math.min(1800,Math.round(gallery.height*Screen.devicePixelRatio)))
        fillMode:Image.PreserveAspectCrop
        asynchronous:true; cache:true; smooth:true
        visible: current || gallery.mixAmount<1
        z: current?1:0
        opacity: current ? gallery.mixAmount : 1
        scale: 1+Math.abs(current?1-gallery.mixAmount:gallery.mixAmount)*.039
        transform: Translate { x: gallery.direction*(photo.current?1-gallery.mixAmount:-gallery.mixAmount)*photo.width*.015 }
        function reveal() {
            if (!file || file!==gallery.path || status!==Image.Ready) return
            const first=(gallery.second?b:a).status!==Image.Ready
            glide.stop()
            gallery.second=photo===b
            if (first || Style.reduceMotion) gallery.mixAmount=1
            else glide.start()
        }
        onStatusChanged: {
            if (status===Image.Ready) reveal()
            if (status===Image.Error && file===gallery.path) gallery.failedFile=gallery.file
        }
    }
    component Rounded: ShaderEffect {
        required property real radius
        required property size viewport
        property var source
        fragmentShader: String(Qt.resolvedUrl("Round.frag.qsb")).replace(/^qs:/,"file:")
    }
    component Tile: Item {
        id: tile
        required property int index
        property bool overview: false
        readonly property var row:gallery.picker.imageArray[gallery.matches[index]]
        readonly property bool selected:index===gallery.index
        readonly property bool applied: !!row && row.filePath===gallery.appliedPath
        readonly property bool video: !!row && Util.isVideoPath(row.filePath)
        readonly property real pad: Style.space(5)
        Accessible.role: Accessible.ListItem
        Accessible.name: gallery.title(index)
        Accessible.selected: selected
        Accessible.onPressAction: gallery.select(index)
        Rectangle {
            id: window
            x:tile.pad; y:tile.pad
            width: Math.max(0,parent.width-2*x)
            height: Math.max(0,parent.height-y*2-(tile.overview ? Style.space(23) : 0))
            radius:Style.space(10)
            color:Qt.alpha(gallery.inkShade,.7)
            scale: thumb.pressed ? .96 : thumb.containsMouse && !tile.selected ? 1.027 : 1
            Behavior on scale { NumberAnimation { duration:Style.duration(110); easing.type:Easing.OutCubic } }
            Rectangle {
                anchors.fill:parent
                radius:parent.radius
                visible:tileImage.opacity<.98 && tileImage.status!==Image.Ready
                gradient:Gradient {
                    orientation:Gradient.Horizontal
                    GradientStop { position:0; color:Qt.alpha(gallery.pearl,.06) }
                    GradientStop { position:1; color:Qt.alpha(gallery.tint,.2) }
                }
                Label {
                    anchors.centerIn:parent
                    text:tileImage.status===Image.Error?"!":gallery.n(tile.index+1)
                    color:gallery.pearl
                    font.pixelSize:Style.space(12)
                }
            }
            Image {
                id:tileImage
                anchors.fill:parent
                source: tile.row?.thumbnailPath ? Util.fileUrl(tile.row.thumbnailPath) : ""
                sourceSize:Qt.size(340,215)
                asynchronous:true; smooth:true
                fillMode:Image.PreserveAspectCrop
                layer.enabled: true
                layer.effect: Rounded { radius: window.radius; viewport: Qt.size(window.width,window.height) }
                opacity:status!==Image.Ready?0:tile.selected||thumb.containsMouse||tile.overview?1:.78
                Behavior on opacity { NumberAnimation { duration:Style.duration(103) } }
            }
            Rectangle {
                anchors.fill:parent
                radius:parent.radius; color:"transparent"
                border.color:Qt.alpha("white",.14)
            }
            Rectangle {
                anchors.fill:parent
                anchors.margins:-Style.space(3)
                radius:parent.radius+Style.space(3)
                border.width:Style.space(2)
                border.color:gallery.pearl
                color:"transparent"
                opacity:tile.selected?1:0
                Behavior on opacity { NumberAnimation { duration:Style.duration(95) } }
            }
            Rectangle {
                visible: tile.applied || tile.video
                x:Style.space(5); y:Style.space(5)
                width:Style.space(19); height:width; radius:width/2
                color:tile.applied?gallery.pearl:"#ae10131c"
                border.color:"#45ffffff"
                Label {
                    anchors.centerIn:parent
                    color:tile.applied?"#161623":"white"
                    text:tile.applied?"✓":"▶"
                    font.pixelSize:Style.space(tile.applied?13:10)
                    font.weight:Font.Bold
                }
            }
        }
        Label {
            visible:tile.overview
            y:window.y+window.height+Style.space(4)
            x:window.x+1; width:Math.max(0,window.width-2)
            font.pixelSize:Style.space(12)
            font.weight:tile.selected?Font.DemiBold:Font.Medium
            color:tile.selected?gallery.pearl:gallery.white
            text:gallery.title(tile.index)
        }
        MouseArea {
            id:thumb
            anchors.fill:parent; hoverEnabled:true; cursorShape:Qt.PointingHandCursor
            onClicked: {
                if (gallery.grid && tile.selected) gallery.grid=false
                else gallery.select(tile.index)
            }
            onDoubleClicked: {
                gallery.select(tile.index)
                gallery.grid=false
            }
        }
    }
    readonly property color inkShade: Qt.tint("#10101d",Qt.alpha(tint,.075))
    // Keep the dark scrim below the compositor's glass threshold. Only the
    // rounded sheet picks up the live application or wallpaper underneath.
    Rectangle {
        anchors.fill:parent
        color:"#100f1b"; opacity:.235*gallery.arrival
    }
    MouseArea {
        anchors.fill:parent; acceptedButtons:Qt.LeftButton|Qt.RightButton
        onClicked: if(gallery.preview) gallery.preview=false; else gallery.picker.cancel()
        onWheel: e=>gallery.wheel(e)
    }
    function wheel(e) {
        const d=e.angleDelta.y||e.angleDelta.x||e.pixelDelta.y||e.pixelDelta.x
        if (!d || wheelGate.running) return
        select(index+(d>0?-1:1))
        wheelGate.restart()
    }
    Timer { id:wheelGate; interval:85 }
    Ui.BorderSurface {
        id: sheet
        x:gallery.frameX; y:gallery.frameY; width:gallery.frameW; height:gallery.frameH
        radius:Style.space(23)
        color:Qt.alpha(gallery.inkShade,.79)
        borderSpec:gallery.edge
        opacity:gallery.arrival*(1-gallery.magnify)
        enabled:!gallery.preview
        Rectangle {
            anchors.fill:parent
            anchors.margins:1;radius:parent.radius-1
            gradient:Gradient {
                GradientStop {position:0;color:Qt.alpha(gallery.pearl,.13)}
                GradientStop {position:.09;color:Qt.alpha(gallery.pearl,.029)}
                GradientStop {position:.47;color:Qt.alpha(gallery.tint,.028)}
                GradientStop {position:.94;color:Qt.alpha(gallery.tint,.089)}
                GradientStop {position:1;color:Qt.alpha(gallery.pearl,.12)}
            }
        }
        MouseArea {
            anchors.fill:parent; acceptedButtons:Qt.LeftButton|Qt.RightButton
            onClicked: mouse=>{ if (mouse.button===Qt.RightButton) gallery.picker.cancel() }
            onWheel: e=>gallery.wheel(e)
        }
        Item {
            id: head
            x:gallery.rim; width:parent.width-2*x
            height:gallery.controlsH
            Label {
                id:heading
                anchors.verticalCenter:parent.verticalCenter
                x:Style.space(5)
                width:Math.max(0,Math.min(implicitWidth,buttons.x-x-Style.space(8)))
                text:strings.t(gallery.themes?"themes":gallery.files?"files":"title")
                font.pixelSize:Style.space(18);font.weight:Font.DemiBold
            }
            Label {
                id:counter
                width: Math.max(0,(filterHint.visible?filterHint.x:buttons.x)-x-Style.space(6))
                visible:width>implicitWidth-1
                anchors.verticalCenter:parent.verticalCenter
                x:heading.x+heading.width+Style.space(14)
                text: gallery.n(gallery.index+1)+"  /  "+gallery.n(gallery.count)
                font.pixelSize:Style.space(13);font.features:({"tnum":1})
                color:gallery.pearl
            }
            Label {
                id:filterHint
                visible: gallery.filterable && (width>Style.space(127) || gallery.picker.filterText.length>0)
                anchors.verticalCenter:parent.verticalCenter
                horizontalAlignment:Text.AlignHCenter
                width:Math.max(0,Math.min(Style.space(228),buttons.x-heading.x-heading.width-Style.space(22),head.width*.3))
                x:Math.min((head.width-width)/2,buttons.x-width-Style.space(8))
                text:gallery.picker.filterText || strings.t("filter")
                elide:Text.ElideLeft
                font.pixelSize:Style.space(13)
                color:gallery.picker.filterText?gallery.white:gallery.pearl
            }
            Row {
                id:buttons
                spacing:Style.space(gallery.narrow ? 3 : 7)
                anchors.right:parent.right; anchors.verticalCenter:parent.verticalCenter
                GalleryButton {
                    name:gallery.grid?"strip":"grid"
                    label:strings.t(name)
                    tint:gallery.tint; highlighted:gallery.grid
                    onHit:gallery.toggleGrid()
                }
                GalleryButton {
                    name:"preview"; label:strings.t("preview")
                    visible:head.width>Style.space(355)
                    onHit:gallery.togglePreview()
                }
                GalleryButton {
                    name:"done"; label:strings.t(gallery.files?"choose":gallery.activeSelection?"current":"apply")
                    primary:true; tint:gallery.tint
                    enabled:!!gallery.file && (!gallery.picker.backgroundMode || gallery.failedFile!==gallery.file) && gallery.picker.layoutSettled
                    onHit:gallery.apply()
                }
                GalleryButton { name:"close"; label:strings.t("close"); onHit:gallery.picker.cancel() }
            }
        }
        ListView {
            id:strip
            readonly property int slots: Math.max(2,Math.min(9,Math.round((sheet.width-2*gallery.rim)/Style.space(111))))
            readonly property int step: Math.floor((sheet.width-2*gallery.rim+Style.space(4))/slots)
            width: step*Math.min(gallery.count,slots)
            height: Math.min(gallery.filmH-Style.space(5), step*.74)
            anchors.horizontalCenter:parent.horizontalCenter
            y: gallery.controlsH+gallery.photoH+(gallery.filmH+gallery.rim-height)/2-Style.space(3)
            opacity:gallery.grid?0:1
            visible:opacity>0;enabled:!gallery.grid
            model:gallery.count
            orientation:ListView.Horizontal
            boundsBehavior:Flickable.StopAtBounds
            clip:true; cacheBuffer:Math.max(0,step*4)
            currentIndex:-1
            onMovementStarted: scroll.stop()
            onCountChanged: if (gallery.ready) Qt.callLater(gallery.showSelection)
            NumberAnimation { id:scroll; target:strip;property:"contentX";duration:Style.duration(177);easing.type:Easing.OutCubic }
            Behavior on opacity {NumberAnimation { duration:Style.duration(122) } }
            delegate:Tile { width:strip.step; height:strip.height }
        }
        GridView {
            id: all
            x:gallery.rim-Style.space(4); width:sheet.width-2*x
            y:gallery.controlsH
            height:sheet.height-y-Style.space(10)
            cellWidth:gallery.gridCell
            cellHeight:gallery.gridHeight
            boundsBehavior:Flickable.StopAtBounds
            model:visible?gallery.count:0
            currentIndex:-1
            cacheBuffer:Math.max(0,cellHeight*2)
            clip:true;enabled:gallery.grid
            opacity:gallery.grid?1:0;visible:opacity>0
            onCountChanged: if (visible) Qt.callLater(gallery.showSelection)
            Behavior on opacity {NumberAnimation { duration:Style.duration(126) } }
            delegate:Tile { overview:true; width:all.cellWidth;height:all.cellHeight }
        }
        Label {
            anchors.centerIn:parent
            visible: !gallery.count
            text:Commons.I18n.t("common.noMatches")
            color:gallery.pearl
        }
    }
    Item {
        id: hero
        x:(gallery.frameX+gallery.rim)*(1-gallery.magnify)
        y:(gallery.frameY+gallery.controlsH)*(1-gallery.magnify)
        width:(gallery.frameW-2*gallery.rim)*(1-gallery.magnify)+gallery.width*gallery.magnify
        height:gallery.photoH*(1-gallery.magnify)+gallery.height*gallery.magnify
        property real shown: gallery.grid?0:1
        Behavior on shown { NumberAnimation { duration:Style.duration(127) } }
        visible:opacity>0 && gallery.count>0
        opacity:shown*gallery.arrival
        enabled:!gallery.grid
        readonly property real curve:Style.space(14)*(1-gallery.magnify)
        Item {
            anchors.fill:parent
            clip:true
            layer.enabled:hero.curve>.01 && visible
            layer.effect:Rounded {radius:hero.curve;viewport:Qt.size(hero.width,hero.height)}
            Rectangle { anchors.fill:parent;color:gallery.inkShade }
            Item {
                anchors.fill:parent
                scale:1+Math.abs(swipe.dragDistance)*.05
                transform:Translate {x:swipe.dragDistance*hero.width*.02}
                Photo { id:a }
                Photo { id:b }
            }
            Label {
                anchors.centerIn:parent
                text: gallery.failedFile===gallery.file?strings.t("failed"):strings.t("load")
                visible: gallery.failedFile===gallery.file || !(a.status===Image.Ready || b.status===Image.Ready)
                Rectangle {
                    z:-1;anchors.fill:parent;anchors.margins:-Style.space(9)
                    radius:Style.space(10);color:"#df161823"
                }
            }
            Rectangle {
                width:parent.width
                anchors.bottom:parent.bottom
                height:Math.min(parent.height*.48,Style.space(128))
                opacity:1-gallery.magnify
                gradient:Gradient {
                    GradientStop {position:0;color:"#00121420"}
                    GradientStop {position:1;color:"#d211101b"}
                }
            }
        }
        Rectangle {
            anchors.fill:parent; radius:hero.curve
            opacity:1-gallery.magnify
            color:"transparent"; border.color:"#38ffffff"
        }
        MouseArea {
            id:swipe
            anchors.fill:parent
            property real start:0
            property real dragDistance:0
            acceptedButtons:Qt.RightButton|Qt.LeftButton
            cursorShape:pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor
            onPressed:mouse=>start=mouse.x
            onPositionChanged: mouse=>{if(pressed)dragDistance=Math.max(-1,Math.min(1,(mouse.x-start)/160))}
            onCanceled:dragDistance=0
            onReleased:mouse=>{
                if(mouse.button===Qt.RightButton) { if (gallery.preview) gallery.preview=false; else gallery.picker.cancel() }
                else if(Math.abs(dragDistance)>.24)gallery.select(gallery.index-Math.sign(dragDistance)*gallery.side)
                else gallery.togglePreview()
                dragDistance=0
            }
            onWheel:e=>gallery.wheel(e)
            Behavior on dragDistance { enabled:!swipe.pressed; NumberAnimation { duration:Style.duration(135);easing.type:Easing.OutCubic } }
        }
        Label {
            anchors.left:parent.left;anchors.leftMargin:Style.space(21)
            anchors.verticalCenter:arrows.verticalCenter
            anchors.right:arrows.left;anchors.rightMargin:Style.space(18)
            text:gallery.title(gallery.index)
            font.pixelSize:Style.space(gallery.narrow?19:23)
            font.weight:Font.DemiBold
            opacity:1-gallery.magnify
        }
        Row {
            id:arrows
            anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.margins:Style.space(15)
            spacing:Style.space(7)
            opacity:1-gallery.magnify
            enabled:!gallery.preview && gallery.count>1
            visible:gallery.count>1
            GalleryButton { name:gallery.rtl?"right":"left"; label:strings.t("previous");raised:true;onHit:gallery.select(gallery.index-1) }
            GalleryButton { name:gallery.rtl?"left":"right"; label:strings.t("next");raised:true;onHit:gallery.select(gallery.index+1) }
        }
        GalleryButton {
            anchors.right:parent.right;anchors.top:parent.top;anchors.margins:Style.space(20)
            name:"returnIcon";label:strings.t("return")
            raised:true;size:Style.space(40)
            opacity:gallery.magnify
            enabled:gallery.preview
            onHit:gallery.preview=false
        }
    }
}
