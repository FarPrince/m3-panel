// M3 Expressive wavy seek bar, ported from material-3-expressive-qt's
// WavySlider: the played part is a travelling wave while playing that
// flattens when it stops, then a gap, a rounded handle, a gap and a quiet
// track. Click or drag along it to seek; the seek happens on release.
//
// The wave is drawn once, a little wider than the bar, into a layer; it
// travels by moving that layer behind a clip, so a step changes a transform
// and nothing is drawn again. One 24 fps clock moves the wave and, between
// the player's once-a-second position reports, the bar itself.
import QtQuick
import QtQuick.Shapes
import "common"

Item {
    id: s

    property real value: 0              // 0..1
    property bool animate: true         // playing
    property bool seekable: true
    property real advance: 0            // how far value moves per second while playing
    property color active: M3.primary
    property color inactive: Qt.alpha(M3.textOnSurface, 0.24)
    signal seek(real fraction)

    implicitHeight: 28

    readonly property real stroke: 4
    readonly property real waveLen: 34
    readonly property real amplitude: 3
    readonly property real gap: 6

    readonly property bool dragging: area.pressed && area.dragged
    property real dragValue: 0
    readonly property bool waving: animate && !dragging && enabled
    readonly property bool travelling: waving && visible && Window.window !== null && Window.window.visible

    property real elapsed: 0
    property real valueAt: 0
    property real since: 0
    property real phase: 0
    onValueChanged: { valueAt = elapsed; since = 0; }
    Timer {
        interval: 42
        repeat: true
        running: s.travelling
        property real last: 0
        onRunningChanged: last = Date.now()
        onTriggered: {
            const now = Date.now();
            s.elapsed += Math.min(now - last, 200);
            last = now;
            s.phase = s.elapsed / 1000 * 26;
            s.since = Math.min(Math.max(0, s.elapsed - s.valueAt), 2000) / 1000;
        }
    }
    readonly property real fraction: Math.max(0, Math.min(1, area.pressed ? dragValue : value + (travelling ? advance * since : 0)))

    property real amp: waving ? 1 : 0
    Behavior on amp { NumberAnimation { duration: 270; easing.type: Easing.OutCubic } }
    property real press: area.pressed ? 1 : 0
    Behavior on press { NumberAnimation { duration: 270; easing.type: Easing.OutCubic } }

    readonly property real hw: 4 + (2.5 - 4) * press
    readonly property real hx: fraction * (width - hw) + hw / 2

    // Played part.
    Item {
        width: Math.max(0, s.hx - s.hw / 2 - s.gap)
        height: parent.height
        clip: true
        Rectangle {           // flat line, shown while the wave fades out
            width: parent.width
            y: (parent.height - s.stroke) / 2
            height: s.stroke
            radius: s.stroke / 2
            color: s.active
            opacity: 1 - s.amp
            visible: opacity > 0.01
        }
        Item {
            id: wave
            visible: s.amp > 0.01
            opacity: s.amp
            height: parent.height
            width: s.width + 2 * s.waveLen
            x: (s.phase % s.waveLen) - s.waveLen
            layer.enabled: true
            layer.samples: 4
            Shape {
                anchors.fill: parent
                ShapePath {
                    strokeColor: s.active
                    strokeWidth: s.stroke
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathPolyline {
                        path: {
                            const pts = [], k = 2 * Math.PI / s.waveLen, cy = wave.height / 2;
                            for (let x = 0; x <= wave.width; x += 2)
                                pts.push(Qt.point(x, cy + s.amplitude * Math.sin(k * x)));
                            return pts;
                        }
                    }
                }
            }
        }
    }
    // The rest: a straight, quiet line.
    Rectangle {
        x: s.hx + s.hw / 2 + s.gap
        width: Math.max(0, s.width - x)
        y: (parent.height - s.stroke) / 2
        height: s.stroke
        radius: s.stroke / 2
        color: s.inactive
        visible: width > s.stroke
    }
    // Handle.
    Rectangle {
        x: s.hx - s.hw / 2
        width: s.hw
        height: 20
        y: (parent.height - height) / 2
        radius: s.hw / 2
        color: s.active
    }
    MouseArea {
        id: area
        anchors.fill: parent
        enabled: s.seekable
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        preventStealing: true
        property bool dragged: false
        function at(x) { return Math.max(0, Math.min(1, x / s.width)); }
        onPressed: m => { dragged = false; s.dragValue = at(m.x); }
        onPositionChanged: m => { if (pressed) { dragged = true; s.dragValue = at(m.x); } }
        onReleased: m => { s.dragValue = at(m.x); s.seek(s.dragValue); dragged = false; }
    }
}
