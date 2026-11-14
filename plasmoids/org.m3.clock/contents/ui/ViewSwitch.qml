// M3 segmented buttons for the calendar views: the chosen one fills with
// the secondary container and gains a tick, as Material's segmented button
// does.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "common"

Rectangle {
    id: sw

    property var options: []         // [{ key, label }]
    property string current
    signal picked(string key)
    readonly property real pt: Kirigami.Theme.defaultFont.pointSize

    implicitHeight: Kirigami.Units.gridUnit * 1.9
    radius: height / 2
    color: "transparent"
    border.width: 1
    border.color: Qt.alpha(M3.textOnSurface, 0.22)
    clip: true

    RowLayout {
        anchors.fill: parent
        spacing: 0
        Repeater {
            model: sw.options
            Rectangle {
                id: seg
                required property var modelData
                required property int index
                readonly property bool chosen: sw.current === modelData.key
                Layout.fillWidth: true
                Layout.fillHeight: true
                // Never narrower than its label; spare width is shared out.
                Layout.minimumWidth: label.implicitWidth + 16
                Layout.preferredWidth: label.implicitWidth + 24
                // Only the outer ends are round; dividers between segments.
                topLeftRadius: index === 0 ? sw.radius : 0
                bottomLeftRadius: topLeftRadius
                topRightRadius: index === sw.options.length - 1 ? sw.radius : 0
                bottomRightRadius: topRightRadius
                color: chosen ? M3.primaryContainer : area.containsMouse ? M3.hover : "transparent"
                Behavior on color { ColorAnimation { duration: M3.durFast } }
                Rectangle {
                    visible: seg.index > 0
                    width: 1
                    height: parent.height
                    color: Qt.alpha(M3.textOnSurface, 0.22)
                }
                Row {
                    anchors.centerIn: parent
                    spacing: 3
                    MIcon {
                        // The tick only when the segment has room for it.
                        visible: seg.chosen && seg.width > label.implicitWidth + width + 16
                        anchors.verticalCenter: parent.verticalCenter
                        name: "check"
                        size: Kirigami.Units.gridUnit * 0.9
                        color: M3.textOnPrimaryContainer
                    }
                    Text {
                        id: label
                        anchors.verticalCenter: parent.verticalCenter
                        text: seg.modelData.label
                        color: seg.chosen ? M3.textOnPrimaryContainer : M3.textOnSurface
                        font.pointSize: sw.pt * 0.88
                        font.weight: Font.Medium
                    }
                }
                MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sw.picked(seg.modelData.key) }
            }
        }
    }
}
