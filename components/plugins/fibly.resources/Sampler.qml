import QtQuick 6.11
import Quickshell
import Quickshell.Io
import "Metrics.js" as Read

Item {
    id: stats
    required property bool awake
    required property bool details
    property var previous: null
    property var previousNet: null
    property real cpu: -1
    property var memory: null
    property var disk: null
    property real download: -1
    property real upload: -1
    property int temperature: 0
    property string sensor: ""
    readonly property real ram: memory ? memory.used/memory.total : -1
    readonly property real storage: disk ? Read.pct(disk.used/disk.total) : -1
    // Keep the bar cheap. Read small kernel counters without a subprocess.
    // Storage capacity changes slowly and only needs a periodic update.
    FileView {
        id: processor
        path: "/proc/stat"; printErrors: false
        onLoaded: {
            const cur=Read.cpu(text())
            const fraction=Read.load(stats.previous,cur)
            if(fraction!==null) stats.cpu=fraction
            stats.previous=cur
        }
    }
    FileView {
        id: mem
        path: "/proc/meminfo"; printErrors: false
        onLoaded: stats.memory=Read.memory(text())
    }
    FileView {
        id: net
        path: "/proc/net/dev"; printErrors: false
        onLoaded: {
            const cur=Read.network(text(),Date.now()), prev=stats.previousNet
            if(prev && cur.time>prev.time) {
                const scale=1000/(cur.time-prev.time)
                stats.download=Math.max(0,cur.down-prev.down)*scale
                stats.upload=Math.max(0,cur.up-prev.up)*scale
            }
            stats.previousNet=cur
        }
    }
    FileView {
        id: temp
        path: stats.sensor; printErrors:false
        onLoaded: {
            const v=Math.round(Number(text().trim())/1000)
            stats.temperature=v>0 && v<150?v:0
        }
        onLoadFailed: stats.temperature=0
    }
    Process {
        id: probe
        command:["bash","-c",'for h in /sys/class/hwmon/hwmon*; do read -r kind < "$h/name" || continue; case "$kind" in coretemp|k10temp|zenpower|cpu_thermal) if [[ -r "$h/temp1_input" ]]; then printf "%s" "$h/temp1_input"; break;fi;; esac; done']
        running:true
        stdout: StdioCollector { onStreamFinished: stats.sensor=text.trim() }
    }
    Process {
        id: capacity
        command:["df","-B1","--output=size,used",Quickshell.env("HOME") || "/"]
        stdout: StdioCollector { onStreamFinished: stats.disk=Read.disk(text) }
    }
    function refresh() {
        processor.reload()
        mem.reload()
        net.reload()
        if (details && sensor) temp.reload()
    }
    Timer {
        interval:stats.details ? 1000 : 2150
        running:stats.awake
        repeat:true
        onTriggered: stats.refresh()
    }
    Timer {
        running:stats.awake
        interval:45000
        repeat:true; triggeredOnStart:true
        onTriggered: capacity.running=true
    }
    Timer {
        id: early
        interval:280
        onTriggered: if(stats.awake)stats.refresh()
    }
    onAwakeChanged: {
        previous=null
        previousNet=null
        if(awake) early.restart()
    }
    onDetailsChanged: if(details) {
        refresh()
        capacity.running=true
        early.restart()
    }
    Component.onCompleted: early.start()
}
