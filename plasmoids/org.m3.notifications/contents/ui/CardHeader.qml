// A card's first line: its title, the unread dot and the time. The close
// button takes the time's place while the card is hovered, so the card keeps
// no empty column for it.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "common"

RowLayout {
    id: header
    property string title
    // A notification's own title, rather than the app's name.
    property bool strong: false
    property bool unread: false
    property string when
    property bool hovered: false
    property string closeTip: "Remove"
    signal close()

    readonly property real pt: Kirigami.Theme.defaultFont.pointSize
    spacing: 6

    Text {
        Layout.fillWidth: true
        elide: Text.ElideRight
        text: header.title
        color: header.strong ? M3.textOnSurface : M3.textOnSurfaceVariant
        font.pointSize: header.strong ? header.pt : header.pt * 0.85
        font.weight: header.strong ? Font.DemiBold : Font.Medium
    }
    Rectangle {
        visible: header.unread
        width: 6; height: 6; radius: 3
        color: M3.primary
    }
    Item {
        implicitWidth: Math.max(time.implicitWidth, closeBtn.width)
        implicitHeight: time.implicitHeight
        Text {
            id: time
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: header.when
            color: M3.textOnSurfaceVariant
            font.pointSize: header.pt * 0.85
            opacity: header.hovered ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: M3.durFast } }
        }
        IconButton {
            id: closeBtn
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            size: 22
            icon: "close"
            opacity: header.hovered ? 1 : 0
            enabled: header.hovered
            Behavior on opacity { NumberAnimation { duration: M3.durFast } }
            tooltip: header.closeTip
            onClicked: header.close()
        }
    }
}
