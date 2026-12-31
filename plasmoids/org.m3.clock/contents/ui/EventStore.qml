// Events from Plasma's calendar plugins, the ones KDE's Digital Clock uses:
// "pimevents" is Akonadi (Google once signed in through KDE's accounts),
// "holidaysevents" KDE's holidays, and so on. Read-only: nothing here can
// change an event. Ported from m3-widgets' PlasmaCalendarBackend and
// CalendarSource.
//
// Each Plasma Calendar object only knows one month grid, so four are kept:
// the month the side rail shows, the month after it, and the month the main
// view starts in and the one after (when they differ; the schedule reads 30
// days ahead). Events seen twice are folded into one.
import QtQuick
import org.kde.plasma.workspace.calendar as PlasmaCalendar

Item {
    id: store

    property var plugins: []
    property date month: new Date()       // any day in the side rail's month
    property date viewStart: new Date()   // first day the main view shows
    property date clock: new Date()       // the clock's own tick
    property bool demo: false             // sample events, for screenshots only

    // The current minute and today's date. Views bind the now-line and
    // "today" to these, so a seconds display never rebuilds an event list.
    readonly property date now: new Date(Math.floor(clock.getTime() / 60000) * 60000)
    readonly property date today: startOfDay(now)
    property int revision: 0              // bumps whenever events may have changed
    // `today` is a new Date every minute; only a new day counts.
    property real todayAt: 0
    onTodayChanged: if (today.getTime() !== todayAt) { todayAt = today.getTime(); revision++; }
    onDemoChanged: revision++
    onPluginsChanged: revision++

    function startOfDay(d) { return new Date(d.getFullYear(), d.getMonth(), d.getDate()); }
    function addDays(d, n) { return new Date(d.getFullYear(), d.getMonth(), d.getDate() + n); }
    function sameDay(a, b) { return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate(); }
    function monthOf(d, n) { return new Date(d.getFullYear(), d.getMonth() + (n || 0), 1, 12); }

    // Text that reads on an event's own colour.
    function contentOn(c) {
        const lum = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
        return lum > 0.55 ? "#1b1b1f" : "#ffffff";
    }

    // Plugins report the type as display text ("Holidays", "Event", "Todo").
    function kind(t) {
        const s = String(t).toLowerCase();
        return s.startsWith("holiday") ? "holiday" : /^(to-?do|task)/.test(s) ? "todo" : "event";
    }

    // Events touching the given day: holidays, all-day, tasks, then by start
    // time. Cached per day until `revision` changes (the time grid asks for
    // each day twice, the month grid for 42 days). The cache is changed in
    // place, never reassigned, so reading it adds no binding dependency.
    readonly property var cache: ({ revision: -1, days: {} })
    function eventsFor(date) {
        const day = startOfDay(date);
        if (cache.revision !== revision) { cache.revision = revision; cache.days = {}; }
        const key = day.getTime();
        if (cache.days[key]) return cache.days[key];
        return cache.days[key] = collect(day);
    }
    function collect(day) {
        const seen = {}, out = demo ? demoFor(day) : [];
        // The third month only counts while the view is outside the first two.
        for (const cal of [first, second, third, fourth].filter(c => c.wanted)) {
            let list = [];
            try { list = cal.daysModel.eventsForDate(day) || []; } catch (e) { continue; }
            for (const e of list) {
                // One plugin serves every calendar in Plasma, and each answer it
                // gives is added to all of them, so even a single calendar holds
                // several copies of an event, and more after each month change.
                // Copies can't be counted as separate events: only a difference
                // the popup can show makes two.
                const key = JSON.stringify([e.title, e.description, Number(e.startDateTime), Number(e.endDateTime), e.isAllDay, e.eventType, e.eventColor]);
                if (seen[key]) continue;
                seen[key] = true;
                out.push({ title: e.title || "", description: e.description || "", start: e.startDateTime, end: e.endDateTime,
                           allDay: e.isAllDay, color: e.eventColor || "", type: kind(e.eventType) });
            }
        }
        const rank = e => e.type === "holiday" ? 0 : e.allDay && e.type !== "todo" ? 1 : e.type === "todo" ? 2 : 3;
        return out.sort((a, b) => rank(a) - rank(b) || a.start - b.start || a.title.localeCompare(b.title));
    }

    // A made-up week for screenshots (set by the test hook, never in use).
    function demoFor(day) {
        const t = today, at = (n, h, m) => new Date(t.getFullYear(), t.getMonth(), t.getDate() + n, h, m);
        const ev = (title, s, e, color, extra) => Object.assign({ title: title, description: "", start: s, end: e, allDay: false, color: color, type: "event" }, extra || {});
        const all = [
            ev("Team standup", at(0, 9, 30), at(0, 10, 15), "#7986cb"),
            ev("Design review", at(0, 10, 0), at(0, 11, 30), "#e67c73",
               { description: "Agenda<br><ul><li>New icons</li><li>Colours &amp; spacing</li></ul>Slides: <a href=\"https://example.org/slides\">Panel design</a><br>Join at https://example.org/meet." }),
            ev("Lunch", at(0, 13, 0), at(0, 14, 0), "#33b679"),
            ev("Gym", at(0, 18, 30), at(0, 19, 45), "#f6bf26"),
            ev("Submit report", at(0, 0, 0), at(0, 0, 0), "#039be5", { allDay: true, type: "todo" }),
            ev("Conference", at(1, 0, 0), at(3, 0, 0), "#0b8043", { allDay: true }),
            ev("Dentist", at(1, 8, 30), at(1, 9, 15), "#d50000"),
            ev("Project sync", at(2, 16, 0), at(2, 17, 0), "#7986cb"),
            ev("Dinner", at(4, 20, 0), at(4, 22, 0), "#33b679"),
            ev("1:1", at(6, 11, 0), at(6, 11, 30), "#7986cb")
        ];
        const end = addDays(day, 1);
        return all.filter(e => e.type === "todo" ? sameDay(e.start, day) : e.start < end && (e.end > day || sameDay(e.start, day)));
    }

    PlasmaCalendar.EventPluginsManager {
        id: manager
        enabledPlugins: store.plugins
    }

    PlasmaCalendar.Calendar {
        id: first
        readonly property bool wanted: true
        days: 7; weeks: 6
        today: store.today
        displayedDate: store.monthOf(store.month, 0)
        Component.onCompleted: daysModel.setPluginsManager(manager)
    }
    PlasmaCalendar.Calendar {
        id: second
        readonly property bool wanted: true
        days: 7; weeks: 6
        today: store.today
        displayedDate: store.monthOf(store.month, 1)
        Component.onCompleted: daysModel.setPluginsManager(manager)
    }
    // Only needed while the main view's months fall outside the rail's two.
    function railHas(d) {
        const v = d.getTime();
        return v === monthOf(month, 0).getTime() || v === monthOf(month, 1).getTime();
    }
    PlasmaCalendar.Calendar {
        id: third
        readonly property bool wanted: !store.railHas(store.monthOf(store.viewStart, 0))
        days: 7; weeks: 6
        today: store.today
        displayedDate: store.monthOf(store.viewStart, 0)
        Component.onCompleted: daysModel.setPluginsManager(manager)
    }
    PlasmaCalendar.Calendar {
        id: fourth
        readonly property bool wanted: !store.railHas(store.monthOf(store.viewStart, 1))
        days: 7; weeks: 6
        today: store.today
        displayedDate: store.monthOf(store.viewStart, 1)
        Component.onCompleted: daysModel.setPluginsManager(manager)
    }

    // Plugins answer a little later for each newly shown month; fold a burst
    // of answers into one rebuild.
    Timer { id: settle; interval: 60; onTriggered: store.revision++ }
    Connections { target: first.daysModel; function onAgendaUpdated() { settle.restart(); } }
    Connections { target: second.daysModel; function onAgendaUpdated() { settle.restart(); } }
    Connections { target: third.daysModel; function onAgendaUpdated() { settle.restart(); } }
    Connections { target: fourth.daysModel; function onAgendaUpdated() { settle.restart(); } }
    Connections { target: manager; function onDataReady() { settle.restart(); } }
    onMonthChanged: settle.restart()
    onViewStartChanged: settle.restart()
}
