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

    // Called when the popup opens: back to the first day.
    function scrollToNow() { positionViewAtBeginning(); }

    delegate: Item {
        id: day
        required property var modelData
        readonly property bool isToday: view.store.sameDay(modelData.date, view.store.today)
        width: ListView.view.width
        height: Math.max(Kirigami.Units.gridUnit * 2.8, list.height)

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
