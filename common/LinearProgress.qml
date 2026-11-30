// M3's linear progress indicator: a rounded track with the part done in the
// accent colour. `value` runs from 0 to 1.
import QtQuick

Item {
    id: bar
    property real value: 0
    implicitWidth: 120
    implicitHeight: 4

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Qt.alpha(M3.primary, 0.24)
    }
    Rectangle {
        width: bar.width * Math.max(0, Math.min(1, bar.value))
        height: bar.height
        radius: height / 2
        color: M3.primary
        Behavior on width { NumberAnimation { duration: M3.durFast } }
    }
}
