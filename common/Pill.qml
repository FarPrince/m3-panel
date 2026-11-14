// The rounded container each widget sits in on the panel, like caelestia's
// bar groups. Lays its children out along the panel.
import QtQuick

Rectangle {
    id: pill
    property bool vertical: false
    property real thickness: 32
    property real padding: 4
    property real spacing: 2
    // Optional progress (0..1; below 0 hides it): a tonal pill under the
    // content that starts as a circle at the near end and grows to the far
    // end. Its length is rounded to quarter pixels (the rounded edge is
    // antialiased, so a quarter step still shows as smooth motion), so a
    // frequent progress update only redraws the panel when the fill moves.
    property real progress: -1
    property color progressColor: Qt.alpha(M3.primary, 0.24)
    // Off while the owner moves the fill smoothly itself, so the easing
    // doesn't fight it.
    property bool animateProgress: true
    default property alias content: row.data
    readonly property alias row: row

    implicitWidth: vertical ? thickness : row.implicitWidth + padding * 2
    implicitHeight: vertical ? row.implicitHeight + padding * 2 : thickness
    radius: Math.min(width, height) / 2
    color: M3.container

    Rectangle {
        readonly property real span: pill.vertical ? pill.height : pill.width
        readonly property real base: Math.min(pill.width, pill.height)
        readonly property real reach: Math.round((base + Math.min(1, pill.progress) * (span - base)) * 4) / 4
        visible: pill.progress >= 0
        width: pill.vertical ? pill.width : reach
        height: pill.vertical ? reach : pill.height
        radius: base / 2
        color: pill.progressColor
        Behavior on color { ColorAnimation { duration: M3.durMedium } }
        Behavior on width { enabled: !pill.vertical && pill.animateProgress; NumberAnimation { duration: M3.durMedium; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.effects } }
        Behavior on height { enabled: pill.vertical && pill.animateProgress; NumberAnimation { duration: M3.durMedium; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.effects } }
    }

    Grid {
        id: row
        anchors.centerIn: parent
        rows: pill.vertical ? -1 : 1
        columns: pill.vertical ? 1 : -1
        spacing: pill.spacing
        verticalItemAlignment: Grid.AlignVCenter
        horizontalItemAlignment: Grid.AlignHCenter
    }
}
