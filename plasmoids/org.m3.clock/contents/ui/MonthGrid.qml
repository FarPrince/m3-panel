// The side rail's month: M3 day discs, today filled, the days the main view
// shows joined into one tonal band, and up to three dots for a day's events.
// Clicking a day (the neighbouring months' too) moves the main view there.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "common"

ColumnLayout {
    id: grid

    required property var store
    property date month: new Date()       // any day in the month shown
    property date rangeStart: new Date()  // the main view's days, for the band
    property int rangeDays: 1
    property bool weekNumbers: false
    signal picked(date day)
    signal monthStep(int months)

    readonly property real pt: Kirigami.Theme.defaultFont.pointSize
    readonly property int firstDay: Qt.locale().firstDayOfWeek % 7
    readonly property date first: new Date(month.getFullYear(), month.getMonth(), 1)
    // The Monday (or locale's first day) on or before the 1st; six full weeks.
    readonly property date gridStart: store.addDays(first, -((first.getDay() - firstDay + 7) % 7))
    readonly property var cells: {
        const out = [];
        for (let i = 0; i < 42; i++) out.push(store.addDays(gridStart, i));
        return out;
    }
    readonly property real cell: (width - (weekNumbers ? weekCol : 0)) / 7
    readonly property real weekCol: Kirigami.Units.gridUnit * 1.4

    function inRange(d) {
        const s = store.startOfDay(rangeStart).getTime(), t = d.getTime();
        return t >= s && t < store.addDays(rangeStart, rangeDays).getTime();
    }
    // ISO 8601 week number. A row is named after its Monday: with weeks that
    // start on Sunday or Saturday the row's first days end the week before.
    readonly property int mondayAt: (8 - firstDay) % 7
    function weekOf(d) {
        const t = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 3 - (d.getDay() + 6) % 7);
        const jan4 = new Date(t.getFullYear(), 0, 4);
        return 1 + Math.round(((t - jan4) / 86400000 - 3 + (jan4.getDay() + 6) % 7) / 7);
    }

    spacing: 2

    // Scrolling over the month steps a month at a time (the main view
    // follows, and its heading names the month, so the grid needs none).
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        property WheelSteps steps: WheelSteps {}
        onWheel: event => {
            const n = steps.add(event);
            if (n) grid.monthStep(-n);
        }
    }

    // Weekday initials.
    Row {
        Layout.leftMargin: grid.weekNumbers ? grid.weekCol : 0
        Repeater {
            model: 7
            Text {
                required property int index
                width: grid.cell
                horizontalAlignment: Text.AlignHCenter
                text: Qt.locale().dayName((grid.firstDay + index) % 7, Locale.NarrowFormat)
                color: M3.textOnSurfaceVariant
                font.pointSize: grid.pt * 0.8
                font.weight: Font.Medium
            }
        }
    }

    Grid {
        id: days
        Layout.fillWidth: true
        columns: grid.weekNumbers ? 8 : 7

        Repeater {
            model: grid.weekNumbers ? 48 : 42
            Item {
                id: slot
                required property int index
                readonly property bool isWeek: grid.weekNumbers && index % 8 === 0
                readonly property int dayIndex: grid.weekNumbers ? index - Math.floor(index / 8) - 1 : index
                readonly property date day: grid.cells[Math.max(0, dayIndex)]
                readonly property bool inMonth: day.getMonth() === grid.month.getMonth()
                readonly property bool isToday: grid.store.sameDay(day, grid.store.today)
                readonly property bool band: !isWeek && grid.inRange(day)
                // Joins the band with its neighbours inside a week row.
                readonly property bool bandLeft: band && dayIndex % 7 !== 0 && grid.inRange(grid.store.addDays(day, -1))
                readonly property bool bandRight: band && dayIndex % 7 !== 6 && grid.inRange(grid.store.addDays(day, 1))
                readonly property var events: {
                    grid.store.revision;
                    return isWeek || !inMonth ? [] : grid.store.eventsFor(day);
                }
                width: isWeek ? grid.weekCol : grid.cell
                height: Math.round(grid.cell * 0.92)

                Text {
                    visible: slot.isWeek
                    anchors.centerIn: parent
                    text: slot.isWeek ? grid.weekOf(grid.cells[slot.dayIndex + 1 + grid.mondayAt]) : ""
                    color: Qt.alpha(M3.textOnSurfaceVariant, 0.6)
                    font.pointSize: grid.pt * 0.75
                }

                Rectangle {
                    visible: slot.band
                    anchors.verticalCenter: parent.verticalCenter
                    x: slot.bandLeft ? 0 : (parent.width - height) / 2
                    width: (slot.bandRight ? parent.width : (parent.width + height) / 2) - x
                    height: Math.min(parent.width, parent.height) - 2
                    topLeftRadius: slot.bandLeft ? 0 : height / 2
                    bottomLeftRadius: topLeftRadius
                    topRightRadius: slot.bandRight ? 0 : height / 2
                    bottomRightRadius: topRightRadius
                    color: Qt.alpha(M3.primaryContainer, 0.75)
                }

                Rectangle {
                    id: disc
                    visible: !slot.isWeek
                    anchors.centerIn: parent
                    width: Math.min(parent.width, parent.height) - 2
                    height: width
                    radius: width / 2
                    color: slot.isToday ? M3.primary : area.containsMouse ? M3.hover : "transparent"
                    scale: area.pressed ? 0.9 : 1
                    Behavior on scale { NumberAnimation { duration: M3.durFast; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatialFast } }
                    Text {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: slot.events.length ? -2 : 0
                        text: slot.day.getDate()
                        color: slot.isToday ? M3.textOnPrimary : slot.band ? M3.textOnPrimaryContainer
                             : slot.inMonth ? M3.textOnSurface : Qt.alpha(M3.textOnSurfaceVariant, 0.45)
                        font.pointSize: grid.pt * 0.9
                        font.weight: slot.isToday ? Font.Bold : Font.Normal
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: parent.height * 0.14
                        spacing: 2
                        Repeater {
                            model: slot.events.slice(0, 3)
                            Rectangle {
                                required property var modelData
                                width: 4; height: 4; radius: 2
                                color: slot.isToday ? M3.textOnPrimary : modelData.color || M3.primary
                            }
                        }
                    }
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    enabled: !slot.isWeek
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: grid.picked(slot.day)
                }
            }
        }
    }
}
