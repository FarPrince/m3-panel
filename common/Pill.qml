// The rounded container each widget sits in on the panel, like caelestia's
// bar groups. Lays its children out along the panel.
import QtQuick

Rectangle {
    id: pill
    property bool vertical: false
    property real thickness: 32
    property real padding: 4
    property real spacing: 2
    default property alias content: row.data
    readonly property alias row: row

    implicitWidth: vertical ? thickness : row.implicitWidth + padding * 2
    implicitHeight: vertical ? row.implicitHeight + padding * 2 : thickness
    radius: Math.min(width, height) / 2
    color: M3.container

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
