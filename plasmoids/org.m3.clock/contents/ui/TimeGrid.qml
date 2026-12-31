// Day, 3-day and week views (ported from m3-widgets): a heading per day,
// all-day chips, and hour tiles. Unlike the desktop card, the hours scroll
// here, so the tiles stay tall enough to read in a popup; it opens on the
// hour before now (or 08:00 on other days).
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import "common"

Item {
    id: grid

    required property var store
    required property date start
    property int days: 1
    property bool twelveHour: false
    signal eventClicked(var event)
    readonly property bool compact: days > 3
    readonly property real pt: Kirigami.Theme.defaultFont.pointSize
    readonly property real hourHeight: Kirigami.Units.gridUnit * (compact ? 2.2 : 2.6)
    readonly property real gutter: Kirigami.Units.gridUnit * 2.6
    readonly property real columnWidth: (width - gutter) / days
    readonly property var dates: {
        const out = [];
        for (let i = 0; i < days; i++) out.push(store.addDays(start, i));
        return out;
    }
    readonly property var allDay: {
        store.revision;
        return dates.map(d => store.eventsFor(d).filter(e => e.allDay || e.type === "todo"));
    }
    readonly property int allDayRows: Math.min(compact ? 3 : 4, Math.max.apply(null, allDay.map(l => l.length).concat([0])))
    readonly property real chipHeight: Kirigami.Units.gridUnit * (compact ? 1.1 : 1.4)

    function hourLabel(h) {
        if (!twelveHour) return (h < 10 ? "0" : "") + h + ":00";
        return (h % 12 || 12) + (h < 12 ? " am" : " pm");
    }

    Row {
        id: header
        x: grid.gutter
        Repeater {
            model: grid.dates
            Column {
                id: head
                required property var modelData
                readonly property bool isToday: grid.store.sameDay(modelData, grid.store.today)
                readonly property real disc: Kirigami.Units.gridUnit * (grid.compact ? 1.7 : 2.2)
                width: grid.columnWidth
                spacing: 2
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDate(head.modelData, "ddd")
                    color: head.isToday ? M3.primary : M3.textOnSurfaceVariant
                    font.pointSize: grid.pt * (grid.compact ? 0.8 : 0.9)
                    font.weight: Font.Medium
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: head.disc
                    height: width
                    radius: width / 2
                    color: head.isToday ? M3.primary : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: head.modelData.getDate()
                        color: head.isToday ? M3.textOnPrimary : M3.textOnSurface
                        font.pointSize: grid.pt * (grid.compact ? 1.05 : 1.35)
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
    }

    Row {
        id: strip
        x: grid.gutter
        y: header.height + (grid.allDayRows ? 6 : 0)
        height: grid.allDayRows ? grid.allDayRows * (grid.chipHeight + 3) - 3 : 0
        Repeater {
            model: grid.allDay
            Column {
                id: dayStrip
                required property var modelData
                width: grid.columnWidth
                spacing: 3
                Repeater {
                    model: dayStrip.modelData.slice(0, grid.allDayRows)
                    Rectangle {
                        id: chip
                        required property var modelData
                        readonly property bool task: modelData.type === "todo"
                        readonly property color tint: modelData.color || M3.primary
                        x: 2
                        width: dayStrip.width - 4
                        height: grid.chipHeight
                        radius: grid.compact ? 6 : 9
                        // Tasks are neutral chips with a tick, as in Google Calendar.
                        color: task ? M3.containerHigh : tint
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: chip.task ? M3.textOnSurface : grid.store.contentOn(chip.tint)
                            opacity: chipArea.pressed ? 0.14 : chipArea.containsMouse ? 0.08 : 0
                            Behavior on opacity { NumberAnimation { duration: M3.durFast } }
                        }
                        MouseArea {
                            id: chipArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: grid.eventClicked(chip.modelData)
                        }
                        Text {
                            anchors { fill: parent; leftMargin: grid.compact ? 4 : 8; rightMargin: 3 }
                            verticalAlignment: Text.AlignVCenter
                            text: (chip.task ? "✓ " : "") + chip.modelData.title
                            textFormat: Text.PlainText
                            color: chip.task ? M3.textOnSurface : grid.store.contentOn(chip.tint)
                            font.pointSize: grid.pt * (grid.compact ? 0.75 : 0.85)
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }

    Flickable {
        id: hours
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; top: strip.bottom; topMargin: 6 }
        contentHeight: 24 * grid.hourHeight + 14
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        WheelScroll { id: wheel; view: hours }
        QQC2.ScrollBar.vertical: ScrollThumb {}
        // Placed once the Flickable has its height (a Component.onCompleted
        // runs before the layout sizes it, so it sometimes stayed at 00:00).
        onHeightChanged: if (!grid.placed && height > 0) grid.scrollToNow()

        // Hour labels sit on the boundary between two tiles.
        Repeater {
            model: 23
            Text {
                required property int index
                y: 7 + (index + 1) * grid.hourHeight - height / 2
                width: grid.gutter - 6
                horizontalAlignment: Text.AlignRight
                text: grid.hourLabel(index + 1)
                color: M3.textOnSurfaceVariant
                font.pointSize: grid.pt * 0.75
            }
        }
        Row {
            x: grid.gutter
            y: 7
            Repeater {
                model: grid.dates
                DayColumn {
                    required property var modelData
                    store: grid.store
                    date: modelData
                    width: grid.columnWidth
                    hourHeight: grid.hourHeight
                    compact: grid.compact
                    twelveHour: grid.twelveHour
                    onEventClicked: event => grid.eventClicked(event)
                }
            }
        }
    }

    // Shows the hour before now, or 08:00 when today isn't in view. Called
    // on first layout and every time the popup opens.
    property bool placed: false
    function scrollToNow() {
        if (hours.height <= 0) return;
        const showsToday = dates.some(d => store.sameDay(d, store.today));
        const h = showsToday ? Math.max(0, store.now.getHours() - 1) : 8;
        hours.cancelFlick();
        hours.contentY = Math.max(0, Math.min(hours.contentHeight - hours.height, h * hourHeight));
        placed = true;
    }
}
