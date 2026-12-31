// One day's timed events over a column of hour tiles, overlapping events
// side by side (ported from m3-widgets). Height is 24 * hourHeight.
import QtQuick
import org.kde.kirigami as Kirigami
import "common"

Item {
    id: col

    required property var store
    required property date date
    property real hourHeight: 48
    property bool compact: false
    property bool twelveHour: false
    signal eventClicked(var event)
    readonly property bool isToday: store.sameDay(date, store.today)
    readonly property real pt: Kirigami.Theme.defaultFont.pointSize

    readonly property var blocks: {
        store.revision;
        const dayStart = store.startOfDay(date), dayEnd = store.addDays(dayStart, 1);
        // Wall-clock minutes, so days with a clock change still line up with the hour labels.
        const minutes = d => d <= dayStart ? 0 : d >= dayEnd ? 1440 : d.getHours() * 60 + d.getMinutes();
        const items = store.eventsFor(date).filter(e => !e.allDay && e.type !== "todo").map(e => {
            const s = minutes(e.start);
            return { event: e, s: s, e: Math.min(1440, Math.max(minutes(e.end), s + 25)), col: 0, cols: 1 };
        }).sort((a, b) => a.s - b.s || b.e - a.e);
        // Group events that overlap, then give each a column within its group.
        let group = [], groupEnd = -1;
        const close = () => { const n = Math.max.apply(null, group.map(b => b.col)) + 1; group.forEach(b => b.cols = n); };
        for (const b of items) {
            if (group.length && b.s >= groupEnd) { close(); group = []; groupEnd = -1; }
            const used = group.filter(o => o.e > b.s).map(o => o.col);
            while (used.indexOf(b.col) !== -1) b.col++;
            group.push(b);
            groupEnd = Math.max(groupEnd, b.e);
        }
        if (group.length) close();
        return items;
    }

    height: hourHeight * 24
    readonly property real gap: compact ? 2 : 4

    Repeater {
        model: 24
        Rectangle {
            required property int index
            x: col.gap / 2
            y: index * col.hourHeight + col.gap / 2
            width: col.width - col.gap
            height: col.hourHeight - col.gap
            radius: col.compact ? 5 : 8
            color: col.isToday ? Qt.alpha(M3.primary, 0.07) : Qt.alpha(M3.textOnSurface, 0.04)
        }
    }

    Repeater {
        model: col.blocks
        Rectangle {
            id: block
            required property var modelData
            readonly property color tint: modelData.event.color || M3.primary
            readonly property color content: col.store.contentOn(tint)
            readonly property bool tight: height < Kirigami.Units.gridUnit * 1.6
            x: modelData.col * col.width / modelData.cols + col.gap / 2
            y: modelData.s / 60 * col.hourHeight + col.gap / 2
            width: col.width / modelData.cols - col.gap
            height: (modelData.e - modelData.s) / 60 * col.hourHeight - col.gap
            radius: Math.min(col.compact ? 5 : 8, height / 2)
            color: tint
            clip: true
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: block.content
                opacity: blockArea.pressed ? 0.14 : blockArea.containsMouse ? 0.08 : 0
                Behavior on opacity { NumberAnimation { duration: M3.durFast } }
            }
            MouseArea {
                id: blockArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: col.eventClicked(block.modelData.event)
            }

            Column {
                anchors { fill: parent; leftMargin: col.compact ? 4 : 8; rightMargin: 2; topMargin: block.tight ? 0 : 3 }
                Text {
                    width: parent.width
                    height: block.tight ? block.height : implicitHeight
                    verticalAlignment: block.tight ? Text.AlignVCenter : Text.AlignTop
                    text: block.modelData.event.title
                    textFormat: Text.PlainText
                    color: block.content
                    font.pointSize: col.pt * (col.compact ? 0.78 : 0.9)
                    font.weight: Font.DemiBold
                    wrapMode: col.compact && !block.tight ? Text.Wrap : Text.NoWrap
                    maximumLineCount: col.compact && !block.tight ? 3 : 1
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    visible: !col.compact && block.height > Kirigami.Units.gridUnit * 2.2
                    readonly property string f: col.twelveHour ? "h:mm AP" : "HH:mm"
                    text: Qt.formatTime(block.modelData.event.start, f) + " – " + Qt.formatTime(block.modelData.event.end, f)
                    color: block.content
                    opacity: 0.85
                    font.pointSize: col.pt * 0.8
                    elide: Text.ElideRight
                }
            }
        }
    }

    // Now.
    Rectangle {
        visible: col.isToday
        y: (col.store.now.getHours() * 60 + col.store.now.getMinutes()) / 60 * col.hourHeight - 1
        width: col.width
        height: 2
        color: M3.error
        Rectangle { width: 8; height: 8; radius: 4; color: M3.error; x: -4; y: -3 }
    }
}
