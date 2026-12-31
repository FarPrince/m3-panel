// M3 Expressive clock for a Plasma panel, after caelestia's bar clock: the
// time in heavy digits in the desktop font and the date beside it. The popup
// is the m3-widgets calendar: a side rail with the month, a timer and world
// clocks, and a main pane with Schedule, Day, 3 days and Week views of the
// events from Plasma's calendar plugins (read-only).
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support
import "common"

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property var cfg: Plasmoid.configuration
    preferredRepresentation: compactRepresentation
    property bool demo: false        // sample events; only the test hook sets it

    // ---- time -----------------------------------------------------------------

    property date now: new Date()
    // Fires on the next whole second or minute. The wait stands still while the
    // computer sleeps, so after a wake (or a change of the system time) it would
    // end late; the time engine below reports those, and the clock starts afresh.
    Timer {
        id: tick
        running: true
        repeat: false
        interval: 1000
        onTriggered: root.refresh()
    }
    function refresh() {
        now = new Date();
        const ms = cfg.showSeconds ? 1000 - now.getMilliseconds()
                                   : (60 - now.getSeconds()) * 1000 - now.getMilliseconds();
        tick.interval = Math.max(50, ms + 20);
        tick.restart();
    }
    Connections { target: root.cfg; function onShowSecondsChanged() { root.refresh(); } }

    readonly property bool twelveHour: cfg.hourFormat === 2
        || (cfg.hourFormat === 0 && Qt.locale().timeFormat(Locale.ShortFormat).toLowerCase().indexOf("a") >= 0)
    // Qt only formats 12-hour hours when the format also has AP in it.
    readonly property string hours: twelveHour ? Qt.formatTime(now, "h AP").split(" ")[0] : Qt.formatTime(now, "hh")
    readonly property string minutes: Qt.formatTime(now, "mm")
    readonly property string seconds: Qt.formatTime(now, "ss")
    readonly property string ampm: twelveHour ? Qt.formatTime(now, "AP") : ""

    // The desktop's own font (System Settings → Fonts → General), in bold so
    // the digits still read as the heavy caelestia-style time.
    readonly property string family: Kirigami.Theme.defaultFont.family
    function digitFont(px) {
        return Qt.font({ family: family, pixelSize: Math.round(px), weight: Font.Bold });
    }

    // ---- other time zones ---------------------------------------------------------

    // Plasma's time engine, as KDE's Digital Clock uses it: each zone's UTC
    // offset (seconds) and city name. Times are worked out from `now`, so the
    // zones tick with the clock.
    P5Support.DataSource {
        id: zones
        engine: "time"
        connectedSources: ["Local"].concat(root.cfg.timeZones || [])
        interval: 60000
        intervalAlignment: P5Support.Types.AlignToMinute
        onNewData: source => { if (source === "Local") root.refresh(); }
    }
    function zoneInfo(id) {
        const d = zones.data[id], local = zones.data["Local"];
        if (!d || !local) return null;
        const hours = (d["Offset"] - local["Offset"]) / 3600;
        // The zone's wall clock, read through the UTC getters: as a local time
        // it would shift by an hour around our own daylight-saving change.
        const there = new Date(now.getTime() + d["Offset"] * 1000);
        const when = new Date(2000, 0, 1, there.getUTCHours(), there.getUTCMinutes());
        const dayDiff = Math.round((Date.UTC(there.getUTCFullYear(), there.getUTCMonth(), there.getUTCDate())
                                    - Date.UTC(now.getFullYear(), now.getMonth(), now.getDate())) / 86400000);
        return {
            city: String(d["Timezone City"] || id.split("/").pop()).replace(/_/g, " "),
            time: Qt.formatTime(when, twelveHour ? "h:mm AP" : "hh:mm"),
            diff: hours === 0 ? "Same time" : (hours > 0 ? "+" : "−") + Math.abs(hours) + " h",
            day: dayDiff > 0 ? "Tomorrow" : dayDiff < 0 ? "Yesterday" : ""
        };
    }
    readonly property var zoneList: {
        now; zones.data;
        return (cfg.timeZones || []).map(id => zoneInfo(id)).filter(z => z);
    }

    toolTipMainText: Qt.formatTime(now, Qt.locale().timeFormat(Locale.LongFormat))
    toolTipSubText: [Qt.formatDate(now, Qt.locale().dateFormat(Locale.LongFormat))]
        .concat(zoneList.map(z => z.city + "  " + z.time + (z.day ? " (" + z.day.toLowerCase() + ")" : ""))).join("\n")

    // ---- timer ----------------------------------------------------------------

    // Lives here, not in the popup, so it keeps counting while the popup is
    // closed. It counts towards an end time rather than ticking down, so a
    // late tick or a suspend can't make it drift.
    QtObject {
        id: countdown
        property real total: root.cfg.timerSeconds * 1000
        property real end: 0            // ms since epoch while running
        property real heldLeft: 0       // ms left while paused
        property real clock: Date.now()
        property bool finished: false
        readonly property bool running: end > 0
        readonly property bool paused: !running && heldLeft > 0
        readonly property real left: running ? Math.max(0, end - clock) : paused ? heldLeft : total
        readonly property bool active: running || paused || finished

        function text(ms) {
            const s = Math.ceil(ms / 1000), h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), two = n => (n < 10 ? "0" : "") + n;
            return h > 0 ? h + ":" + two(m) + ":" + two(s % 60) : m + ":" + two(s % 60);
        }
        function set(seconds) { reset(); root.cfg.timerSeconds = seconds; total = seconds * 1000; }
        function start() {
            silence();
            finished = false;
            clock = Date.now();
            end = clock + (paused ? heldLeft : total);
            heldLeft = 0;
            save();
        }
        // Towards a time of day rather than for a length, which stays as set.
        function startUntil(time) {
            reset();
            clock = Date.now();
            total = Math.max(1000, time - clock);
            end = clock + total;
            save();
        }
        readonly property string endText: {
            if (!running) return "";
            const at = new Date(end);
            return Qt.formatTime(at, root.twelveHour ? "h:mm AP" : "hh:mm") + (at.getDate() !== root.now.getDate() ? " tomorrow" : "");
        }
        function pause() { if (running) { heldLeft = Math.max(1, end - Date.now()); end = 0; save(); } }
        function add(minutes) {
            silence();
            const ms = minutes * 60000;
            total += ms;
            if (running) end += ms; else if (paused) heldLeft += ms;
            clock = Date.now();
            save();
        }
        function reset() { end = 0; heldLeft = 0; finished = false; total = root.cfg.timerSeconds * 1000; silence(); save(); }
        function done() {
            end = 0; heldLeft = 0; finished = true;
            save();
            const r = ring.get();
            if (r) { r.text = text(total) + " is up"; r.sendEvent(); }
            if (root.cfg.timerSound) { const a = alarm.get(); if (a) a.ring(); }
        }
        // Stops the alarm: starting again, resetting or adding time all count.
        function silence() { if (alarm.object) alarm.object.hush(); }

        // The timer is kept in the settings while it runs or is paused, so it
        // outlives a restart of Plasma. It goes straight to disk: Plasma saves
        // settings a little later by itself, too late if it is killed.
        function save() {
            const state = running || paused ? JSON.stringify({ end: end, held: heldLeft, total: total }) : "";
            if (root.cfg.timerState === state) return;
            root.cfg.timerState = state;
            root.cfg.writeConfig();
        }
        // Called once at start. A timer that ran out while Plasma was away
        // rings if that was in the last ten minutes; an older one only shows
        // "Done", so yesterday's timer doesn't sound an alarm at login.
        function restore() {
            let state = null;
            try { state = JSON.parse(root.cfg.timerState || "null"); } catch (e) {}
            if (!state || !(state.total > 0)) return;
            total = state.total;
            clock = Date.now();
            if (state.held > 0) heldLeft = Math.min(state.held, total);
            // Never longer than the timer itself, should the system clock have gone back.
            else if (state.end > clock) end = Math.min(state.end, clock + total);
            else if (clock - state.end < 600000) done();
            else { finished = true; save(); }
        }
    }
    // Four ticks a second keep the ring smooth; the pill's text only changes
    // once a second.
    Timer {
        interval: 250
        repeat: true
        running: countdown.running
        onTriggered: {
            countdown.clock = Date.now();
            if (countdown.clock >= countdown.end) countdown.done();
        }
    }
    // Do Not Disturb while it runs, if asked for. Loaded the first time it is
    // needed and kept, so that it can end what it began.
    Loader {
        id: quiet
        readonly property bool wanted: root.cfg.timerQuiet && countdown.running
        onWantedChanged: if (wanted) active = true
        active: false
        source: "common/QuietHold.qml"
        onLoaded: { item.reason = "A timer is running in the M3 clock"; item.active = Qt.binding(() => quiet.wanted); }
    }
    Lazy { id: ring; source: Qt.resolvedUrl("TimerRing.qml") }
    Lazy { id: alarm; source: Qt.resolvedUrl("TimerAlarm.qml") }

    // ---- next event ---------------------------------------------------------------

    // Only loaded when switched on: it reads the calendars from login on.
    Loader {
        id: nextEvent
        active: root.cfg.showNextEvent && (root.cfg.calendarPlugins.length > 0 || root.demo)
        source: "NextEvent.qml"
        onLoaded: {
            item.plugins = Qt.binding(() => root.cfg.calendarPlugins);
            item.now = Qt.binding(() => root.now);
            item.lead = Qt.binding(() => root.cfg.nextEventLead);
            item.twelveHour = Qt.binding(() => root.twelveHour);
            item.demo = Qt.binding(() => root.demo);
        }
    }
    readonly property var upcoming: nextEvent.item ? nextEvent.item.event : null

    // ---- panel ----------------------------------------------------------------

    // On a panel the pill follows its thickness; on the desktop it uses a panel-like size.
    readonly property real thickness: Plasmoid.formFactor === PlasmaCore.Types.Planar ? Kirigami.Units.gridUnit * 2.2 : vertical ? width : height
    readonly property real slot: M3.slot(thickness)
    // The size of the pill's secondary text (countdown, next event, date).
    readonly property int smallText: Math.round(slot * 0.4)

    compactRepresentation: MouseArea {
        id: compact
        implicitWidth: pill.implicitWidth
        implicitHeight: pill.implicitHeight
        Layout.preferredWidth: root.vertical ? -1 : pill.implicitWidth
        Layout.preferredHeight: root.vertical ? pill.implicitHeight : -1
        Layout.minimumWidth: root.vertical ? -1 : Layout.preferredWidth
        Layout.minimumHeight: root.vertical ? Layout.preferredHeight : -1
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.expanded = !root.expanded

        Pill {
            id: pill
            anchors.centerIn: parent
            vertical: root.vertical
            thickness: root.slot + 8
            padding: Math.round(root.slot * 0.4)
            spacing: root.vertical ? 4 : Math.round(root.slot * 0.3)
            color: compact.containsMouse || root.expanded ? M3.containerHigh : M3.container
            Behavior on color { ColorAnimation { duration: M3.durFast } }
            // While the timer runs the pill fills as it counts down.
            progress: countdown.running || countdown.paused ? 1 - countdown.left / Math.max(1, countdown.total) : -1
            progressColor: Qt.alpha(M3.primary, countdown.running ? 0.24 : 0.14)
            // The fill already steps four times a second while running; an
            // easing on top would restart on every step and keep the panel
            // redrawing every frame for the whole countdown.
            animateProgress: !countdown.running

            // The countdown, ahead of the time while the timer is on.
            Row {
                visible: countdown.active
                spacing: 2
                MIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: countdown.finished ? "alarm" : countdown.paused ? "pause" : "timer"
                    size: root.slot * 0.55
                    color: countdown.finished ? M3.error : M3.textOnSurface
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !root.vertical
                    text: countdown.finished ? "Done" : countdown.text(countdown.left)
                    color: countdown.finished ? M3.error : M3.textOnSurfaceVariant
                    font.family: root.family
                    font.pixelSize: root.smallText
                    font.weight: Font.Medium
                    font.features: { "tnum": 1 }
                }
            }

            // The next event, shortly before it starts: a dot in its calendar's
            // colour, its name and when. A vertical panel only has room for an icon.
            MIcon {
                visible: root.vertical && !!root.upcoming
                name: "event"
                size: root.slot * 0.6
                color: M3.textOnSurface
            }
            Row {
                visible: !root.vertical && !!root.upcoming
                spacing: Math.round(root.slot * 0.16)
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(root.slot * 0.24)
                    height: width
                    radius: width / 2
                    color: root.upcoming && root.upcoming.color ? root.upcoming.color : M3.primary
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, Kirigami.Units.gridUnit * 9)
                    text: root.upcoming ? root.upcoming.title : ""
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: M3.textOnSurface
                    font.family: root.family
                    font.pixelSize: root.smallText
                    font.weight: Font.Medium
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.upcoming ? root.upcoming.when : ""
                    color: M3.textOnSurfaceVariant
                    font.family: root.family
                    font.pixelSize: root.smallText
                    font.weight: Font.Medium
                    font.features: { "tnum": 1 }
                }
            }

            MIcon {
                visible: root.cfg.showIcon
                name: "calendar_month"
                size: root.slot * 0.62
                color: M3.textOnSurface
            }

            // Date: one line on a horizontal panel, weekday over day on a vertical one.
            Text {
                visible: root.cfg.showDate
                text: root.vertical ? Qt.formatDate(root.now, "ddd\nd") : Qt.formatDate(root.now, "ddd d")
                horizontalAlignment: Text.AlignHCenter
                color: M3.textOnSurfaceVariant
                font.family: root.family
                font.pixelSize: root.smallText
                font.weight: Font.Medium
                lineHeight: 0.9
            }

            // Time: "12:34" in a row, or hours stacked over minutes.
            Text {
                text: root.vertical
                    ? root.hours + "\n" + root.minutes + (root.cfg.showSeconds ? "\n" + root.seconds : "")
                    : root.hours + ":" + root.minutes + (root.cfg.showSeconds ? ":" + root.seconds : "")
                horizontalAlignment: Text.AlignHCenter
                color: M3.textOnSurface
                font: root.digitFont(root.slot * (root.vertical ? 0.5 : 0.56))
                lineHeight: 0.85
            }
            Text {
                visible: root.ampm !== ""
                text: root.ampm
                color: M3.textOnSurfaceVariant
                font.family: root.family
                font.pixelSize: Math.round(root.slot * 0.32)
                font.weight: Font.Medium
            }
        }
    }

    // ---- popup: side rail and calendar views -------------------------------------

    readonly property var views: [
        { key: "schedule", label: "Schedule", days: 1, width: 23 },
        { key: "day", label: "Day", days: 1, width: 23 },
        { key: "three", label: "3 days", days: 3, width: 30 },
        { key: "week", label: "Week", days: 7, width: 46 }
    ]
    readonly property var view: views.find(v => v.key === cfg.view) || views[0]

    fullRepresentation: Item {
        id: full

        readonly property real pt: Kirigami.Theme.defaultFont.pointSize
        readonly property real pad: Kirigami.Units.largeSpacing
        readonly property real railWidth: Kirigami.Units.gridUnit * 15
        // The main pane takes the shape of its view: a slim column for the
        // schedule and a single day, wider for 3 days, widest for the week.
        readonly property real mainWidth: Kirigami.Units.gridUnit * root.view.width
        implicitWidth: railWidth + mainWidth + pad * 3
        // Tall enough for everything on the side rail (it only scrolls when
        // the screen is too short for that).
        implicitHeight: Math.max(Kirigami.Units.gridUnit * 26, rail.implicitHeight + pad * 4)
        Layout.preferredWidth: implicitWidth
        Layout.preferredHeight: implicitHeight
        Layout.minimumWidth: Layout.preferredWidth
        Layout.maximumWidth: Layout.preferredWidth
        Layout.minimumHeight: Kirigami.Units.gridUnit * 26

        // First day the main view shows (today when the popup opens).
        property date start: calStore.today
        readonly property int stride: root.view.key === "three" ? 3 : root.view.key === "week" ? 7 : 1
        readonly property bool atToday: calStore.sameDay(start, calStore.today)

        function go(day) {
            details.event = null;
            const d = calStore.startOfDay(day), dir = d > start ? 1 : d < start ? -1 : 0;
            start = d;
            if (month.month.getMonth() !== d.getMonth() || month.month.getFullYear() !== d.getFullYear())
                month.month = new Date(d.getFullYear(), d.getMonth(), 1, 12);
            if (dir !== 0) { slideIn.from = Kirigami.Units.gridUnit * 2 * dir; travel.restart(); }
        }
        function pick(key) {
            if (key === root.cfg.view) return;
            details.event = null;
            root.cfg.view = key;
            slideIn.from = 0;
            travel.restart();
        }

        Connections {
            target: root
            function onExpandedChanged() {
                details.event = null;
                if (!root.expanded) return;
                full.start = calStore.today;
                month.month = calStore.today;
                if (countdown.finished) countdown.reset();
                // After the bindings above settle, put the view on now.
                Qt.callLater(() => { if (viewLoader.item && viewLoader.item.scrollToNow) viewLoader.item.scrollToNow(); });
            }
        }

        EventStore {
            id: calStore
            plugins: root.cfg.calendarPlugins
            month: month.month
            viewStart: full.start
            clock: root.now
            demo: root.demo
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: full.pad
            spacing: full.pad

            // ---- side rail ----
            Rectangle {
                Layout.preferredWidth: full.railWidth
                Layout.fillHeight: true
                radius: Kirigami.Units.gridUnit
                color: M3.container

                Flickable {
                    id: railView
                    anchors.fill: parent
                    anchors.margins: full.pad
                    contentHeight: rail.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    WheelScroll { view: railView }

                    ColumnLayout {
                        id: rail
                        width: parent.width
                        spacing: Kirigami.Units.largeSpacing * 1.5

                        // The day in view: today when the popup opens, then whichever
                        // day the main view starts on (with the year when it isn't
                        // this one). It is the popup's only date heading.
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 4
                            spacing: 0
                            readonly property bool thisYear: full.start.getFullYear() === root.now.getFullYear()
                            Text {
                                text: full.atToday ? Qt.formatDate(root.now, "dddd") : Qt.formatDate(full.start, "dddd")
                                color: M3.primary
                                font.pointSize: full.pt
                                font.weight: Font.DemiBold
                            }
                            Text {
                                Layout.fillWidth: true
                                text: Qt.formatDate(full.atToday ? root.now : full.start, parent.thisYear ? "d MMMM" : "d MMMM yyyy")
                                elide: Text.ElideRight
                                color: M3.textOnSurface
                                font.family: root.family
                                font.pointSize: full.pt * 1.8
                                font.weight: Font.Bold
                            }
                        }

                        MonthGrid {
                            id: month
                            Layout.fillWidth: true
                            store: calStore
                            rangeStart: full.start
                            rangeDays: full.stride
                            weekNumbers: root.cfg.showWeekNumbers
                            onPicked: day => full.go(day)
                            onMonthStep: n => full.go(new Date(full.start.getFullYear(), full.start.getMonth() + n, 1))
                        }

                        TimerCard {
                            Layout.fillWidth: true
                            visible: root.cfg.showTimer
                            timer: countdown
                            twelveHour: root.twelveHour
                            quiet: root.cfg.timerQuiet
                            onQuietToggled: root.cfg.timerQuiet = !root.cfg.timerQuiet
                        }

                        // World clocks.
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                Layout.leftMargin: 4
                                Layout.bottomMargin: 2
                                text: "World clocks"
                                color: M3.primary
                                font.pointSize: full.pt * 0.85
                                font.weight: Font.DemiBold
                            }
                            Repeater {
                                model: root.zoneList
                                Rectangle {
                                    id: zone
                                    required property var modelData
                                    required property int index
                                    Layout.fillWidth: true
                                    implicitHeight: zoneRow.implicitHeight + 14
                                    // A connected M3 list: big corners outside, small inside.
                                    topLeftRadius: zone.index === 0 ? 14 : 4
                                    topRightRadius: topLeftRadius
                                    bottomLeftRadius: zone.index === root.zoneList.length - 1 ? 14 : 4
                                    bottomRightRadius: bottomLeftRadius
                                    color: Kirigami.Theme.backgroundColor
                                    RowLayout {
                                        id: zoneRow
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        spacing: 8
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 0
                                            Text {
                                                Layout.fillWidth: true
                                                text: zone.modelData.city
                                                color: M3.textOnSurface
                                                font.pointSize: full.pt * 0.95
                                                font.weight: Font.Medium
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                text: [zone.modelData.day, zone.modelData.diff].filter(s => s).join(" · ")
                                                color: M3.textOnSurfaceVariant
                                                font.pointSize: full.pt * 0.8
                                            }
                                        }
                                        Text {
                                            text: zone.modelData.time
                                            color: M3.primary
                                            font.family: root.family
                                            font.pointSize: full.pt * 1.3
                                            font.weight: Font.Bold
                                        }
                                    }
                                }
                            }
                            PopupButton {
                                visible: root.zoneList.length === 0
                                tone: "plain"
                                icon: "add"
                                text: "Add a time zone"
                                size: Kirigami.Units.gridUnit * 1.9
                                onClicked: Plasmoid.internalAction("configure").trigger()
                            }
                        }
                    }
                }
            }

            // ---- main pane ----
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Kirigami.Units.largeSpacing

                // The views and, beside them, Today / back / forward. No month
                // heading: the side rail's date names the day in view.
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    ViewSwitch {
                        Layout.fillWidth: true
                        options: root.views
                        current: root.view.key
                        onPicked: key => full.pick(key)
                    }
                    PopupButton {
                        icon: "today"
                        tone: full.atToday ? "plain" : "tonal"
                        enabled: !full.atToday
                        size: Kirigami.Units.gridUnit * 2
                        tooltip: "Today"
                        onClicked: full.go(calStore.today)
                    }
                    PopupButton { icon: "chevron_left"; size: Kirigami.Units.gridUnit * 2; tooltip: "Back"; onClicked: full.go(calStore.addDays(full.start, -full.stride)) }
                    PopupButton { icon: "chevron_right"; size: Kirigami.Units.gridUnit * 2; tooltip: "Forward"; onClicked: full.go(calStore.addDays(full.start, full.stride)) }
                }

                Loader {
                    id: viewLoader
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    transform: Translate { id: slide }
                    ParallelAnimation {
                        id: travel
                        NumberAnimation { id: slideIn; target: slide; property: "x"; to: 0; duration: M3.durMedium; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatial }
                        NumberAnimation { target: viewLoader; property: "opacity"; from: 0.2; to: 1; duration: M3.durMedium; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.effects }
                    }
                    sourceComponent: root.view.key === "schedule" ? scheduleView : timeGrid

                    // A clicked event, in full.
                    EventDetails {
                        id: details
                        anchors.fill: parent
                        z: 1
                        store: calStore
                        twelveHour: root.twelveHour
                    }

                    // Nothing enabled to read events from: say so over the empty view.
                    ColumnLayout {
                        anchors.centerIn: parent
                        visible: root.cfg.calendarPlugins.length === 0 && !root.demo
                        MIcon { Layout.alignment: Qt.AlignHCenter; name: "event_busy"; size: Kirigami.Units.gridUnit * 2.2; color: M3.textOnSurfaceVariant }
                        Text { Layout.alignment: Qt.AlignHCenter; text: "No calendars enabled"; color: M3.textOnSurfaceVariant; font.pointSize: full.pt }
                    }
                }
                Component {
                    id: scheduleView
                    ScheduleView { store: calStore; start: full.start; twelveHour: root.twelveHour; onEventClicked: event => details.event = event }
                }
                Component {
                    id: timeGrid
                    TimeGrid { store: calStore; start: full.start; days: root.view.days; twelveHour: root.twelveHour; onEventClicked: event => details.event = event }
                }
            }
        }
    }

    Component.onCompleted: { refresh(); countdown.restore(); }
}
