// Agenda: the next `span` days that have something on (the first day always
// shows), ported from m3-widgets. Tall and narrow, so the popup gives it a
// slim main pane.
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import "common"

ListView {
    id: view

    required property var store
    required property date start
    property bool twelveHour: false
    property int span: 30
    signal eventClicked(var event)
    readonly property real pt: Kirigami.Theme.defaultFont.pointSize
    readonly property real gutter: Kirigami.Units.gridUnit * 2.8

    readonly property var days: {
        store.revision;
        const out = [];
        for (let i = 0; i < span; i++) {
            const date = store.addDays(start, i);
            const events = store.eventsFor(date);
            if (events.length || i === 0) out.push({ date: date, events: events });
        }
        return out;
    }

    function timeText(e, date) {
        if (e.type === "todo") return "Task";
        if (e.type === "holiday") return "Holiday";
        if (e.allDay) return "All day";
        const f = twelveHour ? "h:mm AP" : "HH:mm";
        const dayStart = store.startOfDay(date), dayEnd = store.addDays(dayStart, 1);
        const from = e.start < dayStart ? "" : Qt.formatTime(e.start, f);
        const to = e.end > dayEnd ? "" : Qt.formatTime(e.end, f);
        return from && to ? from + " – " + to : from ? "From " + from : to ? "Until " + to : "All day";
    }

    model: days
    spacing: Kirigami.Units.largeSpacing * 1.5
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    WheelScroll { view: view }
    QQC2.ScrollBar.vertical: ScrollThumb {}

    // Called when the popup opens. On today, skip past events that have
    // already ended so the list starts at what's on now or next; if all of
    // today is over, start at the next day. Scrolling back up still shows them.
    function scrollToNow() {
        bottomMargin = 0;
        positionViewAtBeginning();
        const first = itemAtIndex(0);
        if (!first || !store.sameDay(start, store.today)) return;
        forceLayout();
        let target = first.nowOffset();
        if (target < 0) {
            const next = itemAtIndex(1);
            if (!next) return;
            target = next.y;
        } else {
            target += first.y;
        }
        // A short list can't scroll that far on its own: pad the end so the
        // target can still reach the top (cleared on the next open).
        bottomMargin = Math.max(0, target + height - contentHeight);
        contentY = originY + target;
    }

    delegate: Item {
        id: day
        required property var modelData
        readonly property bool isToday: view.store.sameDay(modelData.date, view.store.today)
        width: ListView.view.width
        height: Math.max(Kirigami.Units.gridUnit * 2.8, list.height)

        // Where the first event that hasn't ended sits in this day: 0 when
        // nothing timed has ended yet, -1 when every timed event has.
        function nowOffset() {
            const now = view.store.now, events = modelData.events;
            const timed = e => !e.allDay && e.type !== "todo" && e.type !== "holiday";
            if (!events.some(e => timed(e) && e.end <= now)) return 0;
            for (let i = 0; i < events.length; i++) {
                if (timed(events[i]) && events[i].end > now) return list.y + rows.itemAt(i).y;
            }
            return -1;
        }

        Column {
            width: view.gutter
            spacing: 1
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDate(day.modelData.date, "ddd")
                color: day.isToday ? M3.primary : M3.textOnSurfaceVariant
                font.pointSize: view.pt * 0.8
                font.weight: Font.Medium
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Kirigami.Units.gridUnit * 2.1
                height: width
                radius: width / 2
                color: day.isToday ? M3.primary : "transparent"
                Text {
                    anchors.centerIn: parent
                    text: day.modelData.date.getDate()
                    color: day.isToday ? M3.textOnPrimary : M3.textOnSurface
                    font.pointSize: view.pt * 1.25
                    font.weight: Font.DemiBold
                }
            }
        }

        Column {
            id: list
            x: view.gutter + Kirigami.Units.smallSpacing
            width: parent.width - x
            spacing: 4

            Text {
                visible: day.modelData.events.length === 0
                height: Kirigami.Units.gridUnit * 2.8
                verticalAlignment: Text.AlignVCenter
                text: "Nothing planned"
                color: M3.textOnSurfaceVariant
                font.pointSize: view.pt
            }

            Repeater {
                id: rows
                model: day.modelData.events
                Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool task: modelData.type === "todo"
                    readonly property color tint: modelData.color || M3.primary
                    readonly property color content: task ? M3.textOnSurface : view.store.contentOn(tint)
                    width: list.width
                    height: rowText.implicitHeight + Kirigami.Units.largeSpacing * 1.6
                    radius: Kirigami.Units.gridUnit * 0.75
                    color: task ? M3.container : tint
                    // A layer in the text's own colour, as M3's state layers are.
                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: row.content
                        opacity: rowArea.pressed ? 0.14 : rowArea.containsMouse ? 0.08 : 0
                        Behavior on opacity { NumberAnimation { duration: M3.durFast } }
                    }
                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: view.eventClicked(row.modelData)
                    }

                    MIcon {
                        id: mark
                        visible: row.task
                        anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                        name: "radio_button_unchecked"
                        size: Kirigami.Units.gridUnit * 1.1
                        color: row.tint
                    }
                    Column {
                        id: rowText
                        anchors { left: parent.left; leftMargin: row.task ? mark.width + 16 : 12; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        Text {
                            width: parent.width
                            text: row.modelData.title
                            textFormat: Text.PlainText
                            color: row.content
                            font.pointSize: view.pt
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            text: view.timeText(row.modelData, day.modelData.date)
                            color: row.task ? M3.textOnSurfaceVariant : row.content
                            opacity: row.task ? 1 : 0.85
                            font.pointSize: view.pt * 0.85
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
