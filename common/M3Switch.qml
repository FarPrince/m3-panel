// Material 3 switch: a 52×32 track whose thumb grows and gains a check mark
// when on.
import QtQuick

Item {
    id: sw
    property bool checked: false
    signal toggled(bool checked)

    implicitWidth: 52
    implicitHeight: 32

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: sw.checked ? M3.primary : M3.container
        border.width: sw.checked ? 0 : 2
        border.color: M3.textOnSurfaceVariant
        Behavior on color { ColorAnimation { duration: M3.durFast } }
    }
    Rectangle {
        id: thumb
        property real d: mouse.pressed ? 28 : sw.checked ? 24 : 16
        width: d
        height: d
        radius: d / 2
        anchors.verticalCenter: parent.verticalCenter
        x: sw.checked ? sw.width - 4 - d : (sw.height - d) / 2
        color: sw.checked ? M3.textOnPrimary : M3.textOnSurfaceVariant
        Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatial } }
        Behavior on d { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatialFast } }
        MIcon {
            anchors.centerIn: parent
            visible: sw.checked
            name: "check"
            size: 16
            color: M3.primary
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        // Report only; the owner updates `checked`, so it stays bound to the real state.
        onClicked: sw.toggled(!sw.checked)
    }
}
