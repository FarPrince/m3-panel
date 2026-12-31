// The next timed event from Plasma's calendar plugins, for the clock's pill:
// from `lead` minutes before it starts until five minutes after. It keeps one
// month grid of its own rather than sharing the popup's EventStore, which holds
// four and only exists once the popup has been opened.
import QtQuick
import org.kde.plasma.workspace.calendar as PlasmaCalendar

Item {
    id: next
    visible: false

    property var plugins: []
    property date now: new Date()
    property int lead: 60
    property bool twelveHour: false
    property bool demo: false        // an invented event, for screenshots only

    // Bindings go by the minute, so a seconds display doesn't search the
    // calendar every second.
    readonly property real minute: Math.floor(now.getTime() / 60000) * 60000
    readonly property date today: new Date(new Date(minute).setHours(0, 0, 0, 0))
    property int revision: 0

    // { title, color, when } or null.
    readonly property var event: {
        revision;
        const found = demo ? { title: "Design review", color: "#e67c73", start: new Date(minute + 12 * 60000) } : pick();
        return found ? { title: found.title, color: found.color, when: whenText(found.start.getTime()) } : null;
    }

    function pick() {
        let best = null;
        // Tomorrow as well, for an event just after midnight.
        for (const day of [today, new Date(today.getFullYear(), today.getMonth(), today.getDate() + 1)]) {
            let list = [];
            try { list = calendar.daysModel.eventsForDate(day) || []; } catch (e) { continue; }
            for (const e of list) {
                // Plugins name the type in display text; only timed events count.
                if (e.isAllDay || !e.title || /^(holiday|to-?do|task)/i.test(String(e.eventType))) continue;
                const start = e.startDateTime.getTime();
                if (start > minute + lead * 60000 || start <= minute - 5 * 60000) continue;
                if (!best || start < best.start.getTime()) best = { title: e.title, color: String(e.eventColor || ""), start: e.startDateTime };
            }
        }
        return best;
    }
    function whenText(start) {
        const m = Math.ceil((start - minute) / 60000);
        return m <= 0 ? "now" : m < 60 ? "in " + m + " min" : "at " + Qt.formatTime(new Date(start), twelveHour ? "h:mm AP" : "HH:mm");
    }

    PlasmaCalendar.EventPluginsManager { id: manager; enabledPlugins: next.plugins }
    // Six weeks round the current month, so tomorrow is always in it.
    PlasmaCalendar.Calendar {
        id: calendar
        days: 7; weeks: 6
        today: next.today
        displayedDate: next.today
        Component.onCompleted: daysModel.setPluginsManager(manager)
    }
    // Plugins answer in bursts; fold each into one search.
    Timer { id: settle; interval: 60; onTriggered: next.revision++ }
    Connections { target: calendar.daysModel; function onAgendaUpdated() { settle.restart(); } }
    Connections { target: manager; function onDataReady() { settle.restart(); } }
}
