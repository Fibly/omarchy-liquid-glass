pragma ComponentBehavior: Bound
import QtQuick 6.11
import QtQuick.Shapes
import qs.Commons

Item {
    id: rim
    required property real curve
    required property color ink
    required property color light
    required property bool paused
    required property bool leaving
    required property string arrival
    required property real total
    signal elapsed()

    // One deadline drives expiry and the moving edge. A paused deck keeps
    // the exact remainder, and replacement notifications get a fresh clock.
    property double deadline: 0
    property real remainingMs: 0
    property real progress: 0
    property bool ready: false
    function resume() {
        if (paused || leaving || remainingMs <= 0) return
        deadline = Date.now() + remainingMs
        expire.interval = Math.max(1,Math.ceil(remainingMs))
        expire.restart()
    }
    function reset() {
        expire.stop()
        deadline = 0
        remainingMs = total
        progress = 0
        resume()
    }
    function sample() {
        if (deadline && total > 0)
            progress = Math.max(progress, Math.min(1,1 - (deadline - Date.now())/total))
    }
    Component.onCompleted: { ready = true; reset() }
    onArrivalChanged: if (ready) reset()
    onTotalChanged: if (ready) reset()
    onLeavingChanged: if (leaving) expire.stop()
    onPausedChanged: {
        if (!ready || leaving) return
        if (paused && deadline) {
            sample()
            remainingMs = Math.max(1, Math.min(remainingMs,deadline - Date.now()))
            deadline = 0
            expire.stop()
        } else if (!paused) resume()
    }
    Timer {
        id: expire
        onTriggered: {
            if (!rim.deadline || rim.paused || rim.leaving) return
            const rest = rim.deadline - Date.now()
            if (rest > 0) {
                interval = Math.ceil(Math.min(rest,rim.remainingMs))
                restart()
                return
            }
            rim.progress = 1
            rim.remainingMs = 0
            rim.deadline = 0
            rim.elapsed()
        }
    }
    readonly property bool timed: total > 0 && !Style.reduceMotion
    FrameAnimation {
        running: rim.visible && rim.timed && !rim.paused && !rim.leaving && rim.deadline > 0
        onTriggered: rim.sample()
    }

    // The path starts at the top-left tangent and travels clockwise.
    // Trim by arc length to keep a steady speed through the corners.
    readonly property real inset: 1.25
    readonly property real r: Math.max(.1, Math.min(curve,width/2,height/2) - inset)
    readonly property real length: Math.max(1,2*(width+height-4*inset) + (2*Math.PI-8)*r)
    component Edge: ShapePath {
        strokeWidth: 1.5
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        startX: rim.inset + rim.r; startY: rim.inset
        PathLine { x: rim.width-rim.inset-rim.r; y: rim.inset }
        PathArc { x: rim.width-rim.inset; y: rim.inset+rim.r; radiusX: rim.r; radiusY: rim.r }
        PathLine { x: rim.width-rim.inset; y: rim.height-rim.inset-rim.r }
        PathArc { x: rim.width-rim.inset-rim.r; y: rim.height-rim.inset; radiusX: rim.r; radiusY: rim.r }
        PathLine { x: rim.inset+rim.r; y: rim.height-rim.inset }
        PathArc { x: rim.inset; y: rim.height-rim.inset-rim.r; radiusX: rim.r; radiusY: rim.r }
        PathLine { x: rim.inset; y: rim.inset+rim.r }
        PathArc { x: rim.inset+rim.r; y: rim.inset; radiusX: rim.r; radiusY: rim.r }
        trim.end: rim.progress
    }
    Shape {
        anchors.fill: parent
        visible: rim.timed && rim.progress > 0
        preferredRendererType: Shape.CurveRenderer
        Edge {
            strokeColor: Qt.alpha(rim.ink,.78)
        }
        Edge {
            strokeColor: Qt.alpha(rim.light,.56)
            trim.start: Math.max(0,rim.progress-25/rim.length)
        }
        Edge {
            strokeWidth: 1.95
            strokeColor: Qt.tint("#ffffff",Qt.alpha(rim.light,.28))
            trim.start: Math.max(0,rim.progress-6/rim.length)
        }
    }
    Rectangle {
        visible: !rim.timed
        x: rim.curve; y: .75
        width: Math.max(0,(parent.width - 2*x)*.35); height: 1.5; radius: .75
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: .4; color: rim.light }
            GradientStop { position: 1; color: "transparent" }
        }
    }
}
