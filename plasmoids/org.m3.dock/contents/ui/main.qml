// M3 Expressive dock for a Plasma panel, after caelestia's bar dock: pinned
// apps first, then other running apps, in one rounded container. Dots under an
// icon count its windows; the focused app's dot stretches into a bar.
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.plasma.workspace.dbus as DBus
import org.kde.plasma.plasma5support as P5Support
import QtCore
import "common"

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property var cfg: Plasmoid.configuration
    preferredRepresentation: fullRepresentation

    // ---- model ------------------------------------------------------------------

    TaskManager.VirtualDesktopInfo { id: desktops }
    TaskManager.ActivityInfo { id: activityInfo }

    // One model for pinned apps and windows; the dock order below is built
    // from it. `activity` must be set or filterByActivity does nothing.
    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupApplications
        sortMode: TaskManager.TasksModel.SortManual
        separateLaunchers: false
        launchInPlace: true
        hideActivatedLaunchers: true
        groupInline: false
        // "Hidden" here means minimised: filtering it took a minimised
        // window, and its dot, off the dock.
        filterHidden: false
        activity: activityInfo.currentActivity
        filterByActivity: root.cfg.currentActivityOnly
        virtualDesktop: desktops.currentDesktop
        // The dock filters by desktop itself (see sync()). TasksModel's own
        // filter hid a pinned app's launcher whenever the app had a window on
        // another desktop, and at times kept such windows listed, so pinned
        // slots came and went and dots showed for windows elsewhere.
        filterByVirtualDesktop: false
        screenGeometry: Plasmoid.containment ? Plasmoid.containment.screenGeometry : Qt.rect(0, 0, 0, 0)
        filterByScreen: root.cfg.currentScreenOnly
        // Pinning from the menu or reordering changes the list here; keep the
        // saved copy in step (and don't write back an unchanged list). Set by
        // hand rather than bound to the saved copy, as each writes the other.
        Component.onCompleted: launcherList = root.cfg.launchers
        onLauncherListChanged: {
            if (JSON.stringify(launcherList) !== JSON.stringify(root.cfg.launchers))
                root.cfg.launchers = launcherList;
        }
    }

    function isPinned(url) { return !!url && tasks.launcherPosition(url) >= 0; }

    // ---- dock order ---------------------------------------------------------------
    //
    // The dock keeps its own order rather than showing TasksModel's rows as
    // they are. TasksModel swaps a pinned app's launcher row for its window row
    // (and back) as a remove plus an insert, often not in place, and on a
    // desktop switch it removes and re-adds every row; showing that directly
    // moved pinned apps around and made apps slide that hadn't moved. Here each
    // entry has a stable key: "pin:<launcher url>" for pinned apps, in
    // launcherList order, and "app:<app id>" for the others, which keep the
    // order they arrived in. Only entries whose key comes or goes animate.
    ListModel { id: order }
    // Bumped after every rebuild and data change; delegates read the model
    // through it, since `row` alone doesn't change when a role does.
    property int rev: 0
    property int pinnedCount: 0
    // False until the first rebuild, so the apps already open don't pop in.
    property bool ready: false

    // Changes are gathered for a moment before the order is rebuilt: on a
    // desktop switch KWin's updates can arrive over a few event-loop turns, and
    // rebuilding between them would make an app that stays blink out and in.
    function queueSync() { if (!syncTimer.running) syncTimer.start(); }
    Timer { id: syncTimer; interval: 40; onTriggered: root.sync() }
    Timer { id: revTimer; interval: 40; onTriggered: root.rev++ }
    Connections {
        target: tasks
        // Only roles that decide which entries exist or where they go need a
        // rebuild; a title or focus change just refreshes the delegates.
        function onDataChanged(topLeft, bottomRight, roles) {
            const A = TaskManager.AbstractTasksModel;
            const structural = [A.IsOnAllVirtualDesktops, A.VirtualDesktops, A.LauncherUrlWithoutIcon, A.LauncherUrl,
                                A.IsLauncher, A.IsStartup, A.IsWindow, A.AppId, A.AppName, Qt.DisplayRole];
            if (!roles || roles.length === 0 || roles.some(r => structural.indexOf(r) >= 0)) root.queueSync();
            else if (!revTimer.running) revTimer.start();
        }
        function onRowsInserted() { root.queueSync(); }
        function onRowsRemoved() { root.queueSync(); }
        function onRowsMoved() { root.queueSync(); }
        function onModelReset() { root.queueSync(); }
        function onLayoutChanged() { root.queueSync(); }
        function onLauncherListChanged() { root.queueSync(); }
    }
    Connections {
        target: root.cfg
        function onCurrentDesktopOnlyChanged() { root.queueSync(); }
        function onLaunchersChanged() { tasks.launcherList = root.cfg.launchers; }
    }

    // Child rows (or -1 for the row itself) of the windows to show for a
    // TasksModel row: those on the current desktop, or all of them when the
    // dock isn't limited to one desktop.
    function windowsHere(idx) {
        const A = TaskManager.AbstractTasksModel;
        const here = i => {
            if (!root.cfg.currentDesktopOnly || tasks.data(i, A.IsOnAllVirtualDesktops) === true) return true;
            const d = tasks.data(i, A.VirtualDesktops);
            return !d || d.length === 0 || Array.from(d).indexOf(desktops.currentDesktop) >= 0;
        };
        const n = tasks.rowCount(idx);
        if (n === 0) return here(idx) ? [-1] : [];
        const kids = [];
        for (let k = 0; k < n; k++) if (here(tasks.index(k, 0, idx))) kids.push(k);
        return kids;
    }
    function kidList(s) { return s === "" ? [] : s.split(",").map(Number); }
    function kidIndex(row, k) { return k < 0 ? tasks.makeModelIndex(row) : tasks.makeModelIndex(row, k); }

    function sync() {
        const A = TaskManager.AbstractTasksModel;
        const pins = tasks.launcherList;
        const rows = [];
        const best = {};   // pin position -> row index in `rows`
        for (let r = 0; r < tasks.count; r++) {
            const idx = tasks.makeModelIndex(r);
            const url = String(tasks.data(idx, A.LauncherUrlWithoutIcon) || "");
            const launcher = tasks.data(idx, A.IsLauncher) === true;
            const starting = !launcher && tasks.data(idx, A.IsStartup) === true;
            const pos = url ? tasks.launcherPosition(url) : -1;
            const kids = launcher || starting ? [] : windowsHere(idx);
            // A pinned slot prefers the app's windows on this desktop, then a
            // starting app, then the bare launcher, then windows elsewhere
            // (shown like a launcher, so the slot never disappears).
            const score = launcher ? 1 : starting ? 2 : kids.length > 0 ? 3 : 0.5;
            const id = String(tasks.data(idx, A.AppId) || tasks.data(idx, A.AppName) || tasks.data(idx, Qt.DisplayRole) || url || r);
            rows.push({ r, launcher, starting, pos, score, id, kids: kids.join(",") });
            if (pos >= 0 && pos < pins.length && (best[pos] === undefined || score > rows[best[pos]].score))
                best[pos] = rows.length - 1;
        }
        const wanted = [];
        const taken = {};
        for (let p = 0; p < pins.length; p++) {
            if (best[p] === undefined) continue;
            const row = rows[best[p]];
            taken[row.r] = true;
            wanted.push({ key: "pin:" + pins[p], row: row.r, pinned: true, kids: row.kids });
        }
        const fresh = {};
        const freshKeys = [];
        for (const row of rows) {
            // Spare launcher rows of a pinned app are dropped; spare window
            // rows (another group matching the same pin) still show.
            if (taken[row.r] || (row.launcher && row.pos >= 0)) continue;
            // Apps with no window on this desktop stay off the dock.
            if (!row.launcher && !row.starting && row.kids === "") continue;
            let key = "app:" + row.id;
            while (fresh[key] !== undefined) key += "+";
            fresh[key] = row;
            freshKeys.push(key);
        }
        for (let i = 0; i < order.count; i++) {
            const key = order.get(i).key;
            if (fresh[key] !== undefined) { wanted.push({ key, row: fresh[key].r, pinned: false, kids: fresh[key].kids }); delete fresh[key]; }
        }
        for (const key of freshKeys)
            if (fresh[key] !== undefined) wanted.push({ key, row: fresh[key].r, pinned: false, kids: fresh[key].kids });

        // While an app is being dragged the order holds still, but the entries
        // still follow their apps to new rows. One whose app has gone keeps its
        // place, empty, until the release.
        if (dragRow >= 0) {
            const now = {};
            for (const w of wanted) now[w.key] = w;
            for (let i = 0; i < order.count; i++) {
                const e = order.get(i), w = now[e.key], row = w ? w.row : -1, kids = w ? w.kids : "";
                if (e.row !== row) order.setProperty(i, "row", row);
                if (e.kids !== kids) order.setProperty(i, "kids", kids);
            }
            rev++;
            return;
        }

        const keep = {};
        for (const w of wanted) keep[w.key] = true;
        for (let i = order.count - 1; i >= 0; i--)
            if (!keep[order.get(i).key]) order.remove(i);
        for (let i = 0; i < wanted.length; i++) {
            const w = wanted[i];
            let j = -1;
            for (let k = i; k < order.count; k++) if (order.get(k).key === w.key) { j = k; break; }
            if (j < 0) { order.insert(i, w); continue; }
            if (j !== i) order.move(j, i, 1);
            if (order.get(i).row !== w.row) order.setProperty(i, "row", w.row);
            if (order.get(i).pinned !== w.pinned) order.setProperty(i, "pinned", w.pinned);
            if (order.get(i).kids !== w.kids) order.setProperty(i, "kids", w.kids);
        }
        countPins();
        rev++;
        synced();
        if (!ready) Qt.callLater(() => root.ready = true);
    }
    signal synced()
    function countPins() {
        let n = 0;
        while (n < order.count && order.get(n).pinned) n++;
        pinnedCount = n;
    }

    // ---- dragging -----------------------------------------------------------------
    //
    // A pinned app drags among the pinned ones, or off the dock (well clear of
    // its long side) to unpin it. Any other app drags among the others, or in
    // among the pinned ones to pin it there. The dock order follows the
    // pointer, and the launcher list is only written on release.
    property int dragRow: -1            // the dragged entry's place in `order`, or -1
    property bool dragFromPin: false    // it was pinned when the drag began
    property bool dragOff: false        // a pinned app held off the dock: unpinned on release
    property bool dragPin: false        // another app held among the pinned: pinned on release
    property string dragUrl             // the dragged app's launcher, read at the start: it may close meanwhile

    function startDrag(key) {
        // Through entryFor, as a click is: a pending rebuild could leave the
        // row pointing at another app.
        const e = entryFor(key), at = peek(key);
        if (!e || !at) return;
        dragRow = at.index;
        dragFromPin = order.get(dragRow).pinned;
        dragUrl = String(tasks.data(tasks.makeModelIndex(e.row), TaskManager.AbstractTasksModel.LauncherUrlWithoutIcon) || "");
        dragOff = false;
        dragPin = false;
    }
    // `along` and `across` place the pointer in the row of icons.
    function dragMove(along, across) {
        if (dragRow < 0) return;
        const to = (i, lo, hi) => {
            const t = Math.max(lo, Math.min(hi, i));
            if (t !== dragRow) { order.move(dragRow, t, 1); dragRow = t; }
        };
        const setPinned = on => { order.setProperty(dragRow, "pinned", on); countPins(); dragPin = on; };
        if (dragFromPin) {
            dragOff = across < -cell * 0.75 || across > cell * 1.75;
            if (!dragOff) to(Math.floor(along / cell), 0, pinnedCount - 1);
            return;
        }
        // The pinned part ends half way into the gap after it. With nothing
        // pinned yet, the start of the dock pins the first app.
        const end = pinnedCount > 0 ? pinnedCount * cell + (gapShown ? gap / 2 : 0) : cell / 3;
        if (along < end) {
            if (dragPin) { to(Math.floor(along / cell), 0, pinnedCount - 1); return; }
            to(Math.round(along / cell), 0, pinnedCount);
            setPinned(true);
            return;
        }
        if (dragPin) {
            to(pinnedCount - 1, 0, pinnedCount - 1);
            setPinned(false);
        }
        const start = pinnedCount * cell + (gapShown ? gap : 0);
        to(pinnedCount + Math.floor((along - start) / cell), pinnedCount, order.count - 1);
    }
    // On release (`commit`) the new pins and order are saved. A cancelled
    // drag (another window took the pointer) keeps a reorder of the pins but
    // never pins or unpins anything.
    function endDrag(commit) {
        if (dragRow < 0) return;
        const key = order.get(dragRow).key;
        if (dragFromPin && dragOff) { if (commit) tasks.requestRemoveLauncher(key.slice(4)); }
        else if (dragFromPin || (dragPin && commit)) savePinnedOrder();
        dragRow = -1;
        dragOff = false;
        dragPin = false;
        queueSync();
    }
    // Writes the pinned part of the dock order back as the launcher list.
    // Pinned keys hold the exact launcher entries; the app just dragged in
    // among them, the only other one there, gives its own launcher.
    function savePinnedOrder() {
        const list = [];
        for (let i = 0; i < pinnedCount; i++) {
            const e = order.get(i);
            const url = e.key.startsWith("pin:") ? e.key.slice(4) : i === dragRow ? dragUrl : "";
            if (url && list.indexOf(url) < 0) list.push(url);
        }
        for (const url of tasks.launcherList) if (list.indexOf(url) < 0) list.push(url);
        root.cfg.launchers = list;
    }

    // ---- dropping -----------------------------------------------------------------
    //
    // An app dropped on the dock (from Kickoff, or a .desktop file from a file
    // manager) is pinned where it lands. Files dropped on an app open in it.
    function dropUrls(urls, over) {
        const list = Array.from(urls || []).map(String);
        const apps = list.filter(u => /\.desktop$/.test(u)).map(launcherFor);
        if (apps.length > 0) {
            const pins = Array.from(tasks.launcherList);
            // Before the pinned app it landed on, or after the last one.
            let at = pins.length;
            if (over >= 0 && over < pinnedCount) {
                const p = pins.indexOf(order.get(over).key.slice(4));
                if (p >= 0) at = p;
            }
            for (const url of apps) if (!isPinned(url) && pins.indexOf(url) < 0) pins.splice(at++, 0, url);
            root.cfg.launchers = pins;
            return true;
        }
        if (list.length === 0 || over < 0 || over >= order.count) return false;
        const e = entryFor(order.get(over).key);
        if (!e) return false;
        tasks.requestOpenUrls(tasks.makeModelIndex(e.row), list);
        return true;
    }
    // A desktop file in an applications folder is pinned as the menu pins
    // apps, "applications:<name>.desktop"; any other is pinned as it is.
    function launcherFor(url) {
        const m = /^file:\/\/.*\/applications\/([^/]+\.desktop)$/.exec(url);
        return m ? "applications:" + decodeURIComponent(m[1]) : url;
    }
    // Brings forward the window of the entry a drag is held over, so the drag
    // can go on into it.
    function raiseEntry(key) {
        const e = key ? entryFor(key) : null;
        if (e) cycle(e.row, e.kids, 0);
    }

    // Click: start a launcher or bring a window forward (unminimising it).
    // Clicking the app that already has focus does nothing; middle-click
    // opens a new window. An app with several windows here cycles
    // through them, or shows them all if the settings say so. A pinned app
    // whose windows are all on other desktops starts a new one here, as its
    // launcher would.
    function activate(row, kids) {
        const A = TaskManager.AbstractTasksModel;
        const idx = tasks.makeModelIndex(row);
        if (tasks.data(idx, A.IsStartup) === true) return;
        if (tasks.data(idx, A.IsLauncher) === true) { tasks.requestActivate(idx); return; }
        if (kids.length === 0) { tasks.requestNewInstance(idx); return; }
        if (kids.length > 1) { if (cfg.windowView) showAll(row, kids); else cycle(row, kids, 1); return; }
        const w = kidIndex(row, kids[0]);
        if (tasks.data(w, A.IsActive) === true && tasks.data(w, A.IsMinimized) !== true) return;
        tasks.requestActivate(w);
    }
    function cycle(row, kids, delta) {
        if (kids.length === 0) return;
        let current = -1;
        for (let i = 0; i < kids.length; i++)
            if (tasks.data(kidIndex(row, kids[i]), TaskManager.AbstractTasksModel.IsActive) === true) { current = i; break; }
        const next = current < 0 ? 0 : (current + delta + kids.length) % kids.length;
        tasks.requestActivate(kidIndex(row, kids[next]));
    }
    // Spreads out just these windows with KWin's Window View, over D-Bus, as
    // KDE's task manager does. If the effect is off (the call fails), the
    // click cycles instead.
    function showAll(row, kids) {
        const ids = [];
        for (const k of kids)
            for (const id of Array.from(tasks.data(kidIndex(row, k), TaskManager.AbstractTasksModel.WinIdList) || []))
                ids.push(String(id));
        const reply = DBus.SessionBus.asyncCall({
            service: "org.kde.KWin", path: "/org/kde/KWin/Effect/WindowView1",
            iface: "org.kde.KWin.Effect.WindowView1", member: "activate",
            arguments: [ids], signature: "(as)"
        });
        reply.finished.connect(() => { if (reply.isError) root.cycle(row, kids, 1); });
    }

    // Meta+1..9 open the matching dock entry, and a tenth action has no keys
    // until the user gives it some (Meta+0 is KWin's zoom reset). KDE's task
    // manager registers these as plasmashell's "activate task manager entry N"; that
    // code is compiled into its own plugin, so instead the dock marks the same
    // entries as live in kglobalaccel (keeping whatever keys they have) and
    // listens for their presses. With KDE's task manager on a panel too, both
    // would answer.
    readonly property int entryShortcuts: 10
    function claimEntryShortcuts() {
        for (let n = 1; n <= entryShortcuts; n++) {
            DBus.SessionBus.asyncCall({
                service: "org.kde.kglobalaccel", path: "/kglobalaccel", iface: "org.kde.KGlobalAccel",
                member: "setShortcut",
                // SetPresent (2) with autoloading: keeps the stored keys.
                arguments: [["plasmashell", "activate task manager entry " + n, "plasmashell", "Activate Task Manager Entry " + n],
                            [], new DBus.uint32(2)],
                signature: "(asaiu)"
            });
        }
    }
    // The keys each entry really has, for its tooltip: they can be changed or
    // cleared in System Settings, so they are asked for whenever one opens.
    property var entryKeys: ({})
    function readEntryKeys(n) {
        if (n < 1 || n > entryShortcuts) return;
        const reply = DBus.SessionBus.asyncCall({
            service: "org.kde.kglobalaccel", path: "/kglobalaccel", iface: "org.kde.KGlobalAccel",
            member: "shortcutKeys", arguments: [["plasmashell", "activate task manager entry " + n, "", ""]], signature: "(as)"
        });
        reply.finished.connect(() => {
            const text = reply.isError ? "" : keyText(reply.value);
            if ((entryKeys[n] || "") !== text) entryKeys = Object.assign({}, entryKeys, { [n]: text });
        });
    }
    // The first key of a shortcutKeys answer (lists of Qt key codes, however
    // deeply wrapped) as text, or "" for none or one with no plain name.
    function keyText(value) {
        let code = 0;
        const walk = (v, depth) => {
            if (code || depth > 5 || v === null || v === undefined) return;
            if (typeof v === "number") { code = v; return; }
            if (typeof v === "object") for (const k of Object.keys(v)) walk(v[k], depth + 1);
        };
        walk(value, 0);
        const key = code & 0x01ffffff;
        const name = key > 0x20 && key < 0x7f ? String.fromCharCode(key)
            : key >= 0x01000030 && key <= 0x01000052 ? "F" + (key - 0x0100002f) : "";
        if (!name) return "";
        return (code & 0x10000000 ? "Meta+" : "") + (code & 0x04000000 ? "Ctrl+" : "")
            + (code & 0x08000000 ? "Alt+" : "") + (code & 0x02000000 ? "Shift+" : "") + name;
    }
    DBus.SignalWatcher {
        busType: DBus.BusType.Session
        service: "org.kde.kglobalaccel"
        path: "/component/plasmashell"
        iface: "org.kde.kglobalaccel.Component"
        // SignalWatcher calls "dbus" + the signal's name.
        function dbusglobalShortcutPressed(component, action, timestamp) {
            const m = /^activate task manager entry (\d+)$/.exec(action);
            if (m) root.activateTaskAtIndex(parseInt(m[1]) - 1);
        }
    }
    function activateTaskAtIndex(n) {
        if (n < 0 || n >= order.count) return;
        // Through entryFor, as a click is: a pending rebuild could leave the
        // row pointing at another app.
        const e = entryFor(order.get(n).key);
        if (e) activate(e.row, e.kids);
    }

    // ---- sizes ------------------------------------------------------------------

    readonly property real thickness: Plasmoid.formFactor === PlasmaCore.Types.Planar
        ? Kirigami.Units.gridUnit * 2.2 : vertical ? width : height
    readonly property real slot: M3.slot(thickness)
    // Icon and cell at full size, from the settings.
    readonly property int baseIcon: Math.round(thickness * Math.max(40, Math.min(90, cfg.iconScale)) / 100)
    readonly property int baseCell: baseIcon + Math.round(slot * 0.36)
    readonly property int gap: cfg.separator ? Math.round(slot * Math.max(0, Math.min(300, cfg.separatorSize)) / 100) : 0
    // The gap shows when some apps are pinned and others follow them.
    readonly property bool gapShown: gap > 0 && pinnedCount > 0 && order.count > pinnedCount
    // Between the pill's ends and the icons.
    readonly property int pillPad: 4

    // The length limit: a share of the screen's width (its height on a
    // vertical panel), or 0 for none. Past it the icons shrink, down to half
    // size, so a crowded dock doesn't push the other panel widgets aside.
    // Below half size the dock grows again rather than get too small to use.
    readonly property real screenLength: vertical ? tasks.screenGeometry.height : tasks.screenGeometry.width
    readonly property real maxLength: cfg.limitLength && screenLength > 0
        ? screenLength * Math.max(10, Math.min(100, cfg.maxLength)) / 100 : 0
    readonly property int fitCell: {
        if (maxLength <= 0 || order.count === 0) return baseCell;
        const room = maxLength - pillPad * 2 - (gapShown ? gap : 0);
        return Math.max(Math.ceil(baseCell / 2), Math.min(baseCell, Math.floor(room / order.count)));
    }
    // Eases to its new size, so the icons don't jump as apps come and go;
    // `cell` itself stays a whole number of pixels, so icons stay sharp.
    property real easedCell: fitCell
    Behavior on easedCell { NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.effects } }
    readonly property int cell: Math.round(easedCell)
    readonly property int iconSize: Math.round(baseIcon * cell / baseCell)

    // ---- motion -----------------------------------------------------------------
    //
    // Pinned apps never move or flicker: their slot keeps its key whether it
    // shows the launcher or the windows, and their window dots grow in on
    // their own. Other apps pop in when
    // they open and shrink away when they close. On a desktop switch, apps
    // that are on both desktops stay put and the rest crossfade where they
    // stand (a slide looked like movement even when the slot stayed the same);
    // the bubble's width eases to its new size.
    property bool switching: false
    Timer { id: settle; interval: 450; onTriggered: root.switching = false }
    function beginSwitch() { switching = true; settle.restart(); }
    Connections {
        target: desktops
        function onCurrentDesktopChanged() { root.beginSwitch(); root.queueSync(); }
    }
    Connections {
        target: activityInfo
        function onCurrentActivityChanged() { root.beginSwitch(); }
    }
    Component.onCompleted: {
        claimEntryShortcuts();
        sync();
    }

    // ---- right-click menu ---------------------------------------------------------
    //
    // Laid out like KDE's task manager menu: Recent Places (folders the app
    // opened), Recent Files (files and pages), "Actions" (the app's own
    // desktop actions), then Open New Window, Move to Desktop, Pin, More
    // (the window actions), Configure, and Close. The app-specific entries
    // and the desktop list are rebuilt on every open.

    // The app's desktop actions come from Kicker (see AppActions.qml), its
    // media player from Plasma's player list (Players.qml), and its sound
    // from Plasma's audio module (Audio.qml). Each is a private module, kept
    // behind a Loader so a broken one only costs its own items.
    Loader { id: appActions; source: "AppActions.qml" }
    Loader { id: players; source: "Players.qml" }
    Loader { id: audio; source: "Audio.qml" }
    // The user's Places (Home, Downloads, drives), shown for file managers.
    Loader { id: userPlaces; source: "Places.qml" }

    // The sound streams of the app in this TasksModel row.
    function streamsFor(row) {
        if (!audio.item || row < 0 || row >= tasks.count) return [];
        void audio.item.revision;
        const A = TaskManager.AbstractTasksModel;
        const idx = tasks.makeModelIndex(row);
        return audio.item.streamsFor(String(tasks.data(idx, A.AppId) || ""), Number(tasks.data(idx, A.AppPid) || 0),
                                     String(tasks.data(idx, A.AppName) || ""));
    }
    function setMuted(key, muted) {
        const e = entryFor(key);
        if (e) for (const s of streamsFor(e.row)) s.setMuted(muted);
    }

    PlasmaExtras.Menu {
        id: menu
        property string key               // the entry's stable key; its row can shift while the menu is open
        property string url
        property string appUrl            // url, with a preferred:// pin resolved to the app's own entry
        property bool launcher: false
        property bool canNewInstance: false   // the app's windows can open another one
        property int windows: 0
        property bool desktopsChangeable: false
        readonly property bool pinned: root.isPinned(url)
        property var extras: []           // the app-specific items, removed before the next open

        PlasmaExtras.MenuItem {
            id: newItem
            // A pinned app that isn't open gets it too (KDE's menu leaves it
            // out there, as the click does the same): the entry then reads
            // as the way to start it. Otherwise the app has to allow it.
            visible: menu.launcher ? menu.url !== "" : menu.canNewInstance
            text: "Open New Window"
            icon: "window-new"
            onClicked: { const e = root.entryFor(menu.key); if (e) tasks.requestNewInstance(tasks.makeModelIndex(e.row)); }
        }
        PlasmaExtras.MenuItem {
            id: desktopItem
            visible: menu.windows > 0 && menu.desktopsChangeable && desktops.numberOfDesktops > 1
            text: "Move to Desktop"
            icon: "virtual-desktops"
        }
        PlasmaExtras.MenuItem {
            id: pinItem
            visible: menu.url !== ""
            text: menu.pinned ? "Unpin from Dock" : "Pin to Dock"
            icon: menu.pinned ? "window-unpin" : "window-pin"
            onClicked: menu.pinned ? tasks.requestRemoveLauncher(menu.url) : tasks.requestAddLauncher(menu.url)
        }
        PlasmaExtras.MenuItem {
            id: moreItem
            visible: menu.windows > 0
            text: "More"
            icon: "overflow-menu"
        }
        PlasmaExtras.MenuItem { separator: true }
        PlasmaExtras.MenuItem {
            id: configureItem
            text: "Configure " + (Plasmoid.title || "M3 Dock") + "…"
            icon: "configure"
            onClicked: { const a = Plasmoid.internalAction("configure"); if (a) a.trigger(); }
        }
        PlasmaExtras.MenuItem {
            id: panelItem
            visible: false                // set on open, when the panel has the action
            text: "Show Panel Configuration"
            icon: "document-edit"
            onClicked: { const a = root.panelConfigure(); if (a) a.trigger(); }
        }
        PlasmaExtras.MenuItem { separator: true; visible: menu.windows > 0 }
        PlasmaExtras.MenuItem {
            id: closeItem
            visible: menu.windows > 0
            text: menu.windows > 1 ? "Close All " + menu.windows + " Windows" : "Close"
            icon: "window-close"
            // Only the windows on this desktop, the ones the dots count.
            onClicked: { const e = root.entryFor(menu.key); if (e) for (const k of e.kids) tasks.requestClose(root.kidIndex(e.row, k)); }
        }
        PlasmaExtras.MenuItem {
            id: forceItem
            visible: false                // set on open, never for Plasma's own windows
            text: "Force Close"
            icon: "process-stop"
            onClicked: { const e = root.entryFor(menu.key); if (e) root.forceClose(e.row); }
        }
    }

    // "More": KDE's window actions. They act on all of the app's windows
    // shown here, never on ones the dock leaves out (on another desktop, say).
    // Moving and resizing follow the pointer, so those need a single window.
    PlasmaExtras.Menu {
        id: moreMenu
        visualParent: moreItem.action
        PlasmaExtras.MenuItem {
            id: moveItem
            text: "Move"; icon: "transform-move"
            onClicked: root.eachWindow(i => tasks.requestMove(i))
        }
        PlasmaExtras.MenuItem {
            id: resizeItem
            text: "Resize"; icon: "transform-scale"
            onClicked: root.eachWindow(i => tasks.requestResize(i))
        }
        PlasmaExtras.MenuItem {
            id: minItem
            checkable: true
            text: "Minimize"; icon: "window-minimize"
            onClicked: root.toggleWindows(TaskManager.AbstractTasksModel.IsMinimized, i => tasks.requestToggleMinimized(i))
        }
        PlasmaExtras.MenuItem {
            id: maxItem
            checkable: true
            text: "Maximize"; icon: "window-maximize"
            onClicked: root.toggleWindows(TaskManager.AbstractTasksModel.IsMaximized, i => tasks.requestToggleMaximized(i))
        }
        PlasmaExtras.MenuItem {
            id: fullItem
            checkable: true
            text: "Fullscreen"; icon: "view-fullscreen"
            onClicked: root.toggleWindows(TaskManager.AbstractTasksModel.IsFullScreen, i => tasks.requestToggleFullScreen(i))
        }
        PlasmaExtras.MenuItem { separator: true }
        PlasmaExtras.MenuItem {
            id: aboveItem
            checkable: true
            text: "Keep Above Others"; icon: "window-keep-above"
            onClicked: root.toggleWindows(TaskManager.AbstractTasksModel.IsKeepAbove, i => tasks.requestToggleKeepAbove(i))
        }
        PlasmaExtras.MenuItem {
            id: belowItem
            checkable: true
            text: "Keep Below Others"; icon: "window-keep-below"
            onClicked: root.toggleWindows(TaskManager.AbstractTasksModel.IsKeepBelow, i => tasks.requestToggleKeepBelow(i))
        }
        PlasmaExtras.MenuItem {
            id: hideItem
            visible: root.canHide
            checkable: true
            text: "Hide from Screen Sharing"; icon: "view-private"
            onClicked: root.toggleWindows(TaskManager.AbstractTasksModel.IsExcludedFromCapture, i => tasks.requestToggleExcludeFromCapture(i))
        }
    }

    // KWin can leave a window out of screenshots, recordings and shared
    // screens since Plasma 6.6, on Wayland only; the entry is left out elsewhere.
    readonly property bool canHide: Qt.platform.pluginName === "wayland"
        && typeof tasks.requestToggleExcludeFromCapture === "function"

    // "Move to Desktop": filled in on open, like KDE's.
    PlasmaExtras.Menu {
        id: desktopMenu
        visualParent: desktopItem.action
        property var extras: []
    }

    Component { id: menuItem; PlasmaExtras.MenuItem {} }

    // The model indexes of the windows the menu acts on: the ones shown here.
    // Not the app's group row, which passes an action on to every window,
    // those on other desktops too.
    function menuWindows() {
        const e = entryFor(menu.key);
        return e ? e.kids.map(k => kidIndex(e.row, k)) : [];
    }
    function eachWindow(f) { for (const i of menuWindows()) f(i); }
    // Switches a state on for all of them, or off when they all have it, as
    // KDE does for a group; flipping each would swap a mixed set around.
    function toggleWindows(role, f) {
        const list = menuWindows(), has = i => tasks.data(i, role) === true;
        const goal = !list.every(has);
        for (const i of list.filter(i => has(i) !== goal)) f(i);
    }

    // "New Desktop": the first window asks for the new desktop, and the rest
    // follow once it is there; asking for each window made a desktop for each.
    property var newDesktopFor: null    // { key, before } while waiting for it
    Timer { id: newDesktopTimer; interval: 2000; onTriggered: root.newDesktopFor = null }
    function moveToNewDesktop() {
        const list = menuWindows();
        if (list.length === 0) return;
        if (list.length > 1) {
            newDesktopFor = { key: menu.key, before: Array.from(desktops.desktopIds || []).map(String) };
            newDesktopTimer.restart();
        }
        tasks.requestNewVirtualDesktop(list[0]);
    }
    Connections {
        target: desktops
        function onDesktopIdsChanged() {
            const wait = root.newDesktopFor;
            if (!wait) return;
            const id = Array.from(desktops.desktopIds || []).find(d => wait.before.indexOf(String(d)) < 0);
            if (id === undefined) return;
            root.newDesktopFor = null;
            const e = root.entryFor(wait.key);
            if (e) for (const k of e.kids) tasks.requestVirtualDesktops(root.kidIndex(e.row, k), [id]);
        }
    }
    function panelConfigure() {
        return Plasmoid.containment ? Plasmoid.containment.internalAction("configure") : null;
    }

    // Adds one app-specific item, at the top of the main menu or, with
    // `into`, at the end of that submenu. `run` is called on click.
    function addExtra(props, run, into) {
        const target = into || menu;
        const item = menuItem.createObject(target, props);
        if (run) item.clicked.connect(run);
        if (into) target.addMenuItem(item); else target.addMenuItem(item, newItem);
        target.extras.push(item);
        return item;
    }
    // A submenu hung from a menu item made by addExtra, for the places in
    // groups after the first (drives, remote folders).
    Component { id: placesSub; PlasmaExtras.Menu { property var extras: [] } }
    property var placeMenus: []
    function clearExtras() {
        for (const m of placeMenus) {
            for (const item of m.extras) { m.removeMenuItem(item); item.destroy(); }
            m.destroy();
        }
        placeMenus = [];
        for (const m of [menu, desktopMenu]) {
            for (const item of m.extras) { m.removeMenuItem(item); item.destroy(); }
            m.extras = [];
        }
    }

    // The window state the submenus show: ticks for More, and the desktop
    // list with the window's desktops ticked.
    function fillWindowMenus() {
        const A = TaskManager.AbstractTasksModel;
        const list = menuWindows();
        const has = r => list.length > 0 && list.every(i => tasks.data(i, r) === true);
        moveItem.enabled = list.length === 1 && has(A.IsMovable);
        resizeItem.enabled = list.length === 1 && has(A.IsResizable);
        menu.desktopsChangeable = has(A.IsVirtualDesktopsChangeable);
        minItem.checked = has(A.IsMinimized);   minItem.enabled = has(A.IsMinimizable);
        maxItem.checked = has(A.IsMaximized);   maxItem.enabled = has(A.IsMaximizable);
        fullItem.checked = has(A.IsFullScreen); fullItem.enabled = has(A.IsFullScreenable);
        aboveItem.checked = has(A.IsKeepAbove);
        belowItem.checked = has(A.IsKeepBelow);
        if (canHide) hideItem.checked = has(A.IsExcludedFromCapture);
        panelItem.visible = panelConfigure() !== null;
        forceItem.visible = list.some(i => !ownWindow(i));
        if (list.length === 0 || !menu.desktopsChangeable) return;
        const onAll = has(A.IsOnAllVirtualDesktops);
        // The desktops all of these windows are on.
        const each = list.map(i => Array.from(tasks.data(i, A.VirtualDesktops) || []));
        const on = each[0].filter(d => each.every(l => l.indexOf(d) >= 0));
        const ids = Array.from(desktops.desktopIds || []), names = Array.from(desktops.desktopNames || []);
        const move = to => root.eachWindow(w => tasks.requestVirtualDesktops(w, to));
        if (!onAll && on.indexOf(desktops.currentDesktop) < 0)
            addExtra({ text: "Move to Current Desktop" }, () => move([desktops.currentDesktop]), desktopMenu);
        addExtra({ text: "All Desktops", checkable: true, checked: onAll },
                 () => move(onAll ? [desktops.currentDesktop] : []), desktopMenu);
        addExtra({ separator: true }, null, desktopMenu);
        for (let d = 0; d < ids.length; d++) {
            const id = ids[d];
            addExtra({ text: (d + 1) + " " + (names[d] || ""), checkable: true, checked: !onAll && on.indexOf(id) >= 0 },
                     () => move([id]), desktopMenu);
        }
        addExtra({ separator: true }, null, desktopMenu);
        addExtra({ text: "New Desktop", icon: "list-add" }, () => root.moveToNewDesktop(), desktopMenu);
    }

    // Fills in the app-specific part and opens the menu; called once the
    // recent places and files have been looked up (or the lookup gave up).
    // Measures menu labels in the menu's font, to cut long recent entries.
    TextMetrics { id: labelMetrics; font: Kirigami.Theme.defaultFont }

    property bool allPlaces: false     // show every place, not the first five
    function showMenu() {
        recentTimer.stop();
        recent.pending = "";              // a lookup still running is no longer wanted
        clearExtras();
        // First, as it decides which of the menu's own entries show.
        fillWindowMenus();
        const openUrl = target => {
            const e = root.entryFor(menu.key);
            if (e) tasks.requestOpenUrls(tasks.makeModelIndex(e.row), [target]);
        };
        const kinds = [["Recent Places", recent.places], ["Recent Files", recent.files]];
        // A menu is as wide as its widest entry, so a long web address or
        // file name stretched it far past the rest. Recent entries are cut to
        // the width of the menu's own entries instead (the configure one is
        // always there, so the width never collapses). Addresses lose their
        // end, file names their middle so the extension still shows.
        let width = 0;
        const own = [newItem, desktopItem, pinItem, moreItem, configureItem, panelItem, closeItem, forceItem];
        for (const t of own.filter(item => item.visible).map(item => item.text).concat(kinds.map(k => "Forget " + k[0]))) {
            labelMetrics.text = t;
            width = Math.max(width, labelMetrics.advanceWidth);
        }
        const fit = (label, web) => {
            labelMetrics.elide = web ? Text.ElideRight : Text.ElideMiddle;
            labelMetrics.elideWidth = width;
            // The scheme takes up room and is the same on every address.
            labelMetrics.text = web ? label.replace(/^https?:\/\/(www\.)?/, "") : label;
            return labelMetrics.elidedText;
        };
        // A file manager lists the user's Places, as in KDE's menu, instead of
        // what it opened recently. Past seven entries it shows five and a
        // "more" entry that opens the menu again with all of them.
        const placeList = recent.fileManager && userPlaces.item ? userPlaces.item.list() : [];
        if (placeList.length > 0) {
            const first = placeList[0].group;
            const groups = [];
            for (const p of placeList) if (p.group !== first && groups.indexOf(p.group) < 0) groups.push(p.group);
            let entries = placeList.filter(p => p.group === first).map(p => ({ place: p }))
                .concat(groups.map(g => ({ group: g, items: placeList.filter(p => p.group === g) })));
            let more = 0;
            if (!allPlaces && entries.length > 7) { more = entries.length - 5; entries = entries.slice(0, 5); }
            addExtra({ section: true, text: "Places" });
            for (const e of entries) {
                if (e.place) {
                    const target = e.place.url;
                    addExtra({ text: fit(e.place.text, false), icon: e.place.icon }, () => openUrl(target));
                    continue;
                }
                const head = addExtra({ text: e.group });
                const sub = placesSub.createObject(menu, { visualParent: head.action });
                placeMenus.push(sub);
                for (const p of e.items) {
                    const target = p.url;
                    addExtra({ text: fit(p.text, false), icon: p.icon }, () => openUrl(target), sub);
                }
            }
            if (more > 0)
                addExtra({ text: more + (more === 1 ? " more Place…" : " more Places…"), icon: "view-more-symbolic" },
                         () => { allPlaces = true; Qt.callLater(root.showMenu); });
            addExtra({ separator: true });
        }
        for (const [title, list] of kinds) {
            if (placeList.length > 0 || list.shown.length === 0) continue;
            addExtra({ section: true, text: title });
            for (const p of list.shown) {
                const target = p.url;
                addExtra({ text: fit(p.label, p.icon === "text-html"), icon: p.icon }, () => openUrl(target));
            }
            const all = list.all;
            addExtra({ text: "Forget " + title, icon: "edit-clear-history" }, () => recent.forget(all));
            addExtra({ separator: true });
        }
        // The app's own actions, under "Actions" as in KDE's menu.
        const url = menu.appUrl;
        const jumps = appActions.item ? appActions.item.list(url) : [];
        if (jumps.length > 0) {
            addExtra({ section: true, text: "Actions" });
            for (const a of jumps) {
                const id = a.actionId, arg = a.actionArgument;
                addExtra({ text: a.text, icon: a.icon }, () => appActions.item.trigger(url, id, arg));
            }
        }
        // Media controls for a player, under its track's title, and Mute for
        // an app with sound, as in KDE's menu. The player can quit while the
        // menu is open, so each click looks it up again.
        const e = root.entryFor(menu.key);
        const pid = e ? Number(tasks.data(tasks.makeModelIndex(e.row), TaskManager.AbstractTasksModel.AppPid) || 0) : 0;
        const player = e && players.item ? players.item.playerFor(menu.appUrl, pid) : null;
        const streams = e && e.kids.length > 0 ? root.streamsFor(e.row) : [];
        if (player || streams.length > 0) {
            const title = player ? String(player.track || player.identity || "") : "";
            addExtra({ section: true, text: title ? fit(title, true) : player ? "Media" : "Sound" });
        }
        if (player) {
            const appUrl = menu.appUrl;
            const live = f => () => { const p = players.item ? players.item.playerFor(appUrl, pid) : null; if (p) f(p); };
            const playing = players.item.isPlaying(player);
            addExtra({ text: playing ? "Pause" : "Play", icon: playing ? "media-playback-pause" : "media-playback-start",
                       enabled: playing ? player.canPause : player.canPlay },
                     live(p => { if (playing) p.Pause(); else p.Play(); }));
            addExtra({ text: "Previous Track", icon: "media-skip-backward", enabled: player.canGoPrevious },
                     live(p => p.Previous()));
            addExtra({ text: "Next Track", icon: "media-skip-forward", enabled: player.canGoNext },
                     live(p => p.Next()));
            if (player.canStop)
                addExtra({ text: "Stop", icon: "media-playback-stop", enabled: !players.item.isStopped(player) },
                         live(p => p.Stop()));
        }
        if (streams.length > 0) {
            const muted = streams.every(s => s.muted);
            const key = menu.key;
            addExtra({ text: "Mute", icon: "audio-volume-muted", checkable: true, checked: muted },
                     () => root.setMuted(key, !muted));
        }
        if (player || streams.length > 0) addExtra({ separator: true });
        menu.openRelative();
    }

    // ---- recent places and files ----------------------------------------------------
    //
    // Plasma's task manager lists what an app opened recently from KDE's
    // activity statistics: folders as Recent Places, files and web pages as
    // Recent Files. Their only reader is a C++ library, so this reads the same
    // database directly, read only, with sqlite3 (no sqlite3, no recent
    // entries). Forgetting goes through the activity manager's D-Bus call, as
    // Plasma's own "Forget" does, for every entry of that kind, not only the
    // five shown.
    QtObject {
        id: recent
        property var places: ({ shown: [], all: [] })
        property var files: ({ shown: [], all: [] })
        property string agent
        property int runs: 0
        property string pending           // the lookup the open menu is waiting for
        property bool fileManager: false  // the app's desktop file lists the FileManager category

        function clear() { places = { shown: [], all: [] }; files = { shown: [], all: [] }; fileManager = false; }
        function lookup(agentName) {
            clear();
            agent = agentName;
            // Both are spliced into SQL, so anything unexpected means no lookup.
            const act = String(activityInfo.currentActivity || "");
            if (!/^[A-Za-z0-9._-]+$/.test(agent) || !/^[A-Za-z0-9-]*$/.test(act)) return false;
            const sql = "select c.usedActivity, coalesce(i.mimetype, ''), c.targettedResource from ResourceScoreCache c "
                + "left join ResourceInfo i on i.targettedResource = c.targettedResource "
                + "where c.initiatingAgent = '" + agent + "' and c.usedActivity in ('" + act + "', ':global') "
                + "order by c.lastUpdate desc";
            // The first line says whether it is a file manager (its desktop file's
            // categories); the rest is the database's answer, if there is a sqlite3.
            const cats = "for d in \"${XDG_DATA_HOME:-$HOME/.local/share}\" $(echo \"${XDG_DATA_DIRS:-/usr/local/share:/usr/share}\" | tr : ' '); do "
                + "f=\"$d/applications/" + agent + ".desktop\"; [ -f \"$f\" ] && { grep -m1 '^Categories=' \"$f\" | sed 's/^/#cats:/'; break; }; done; ";
            pending = cats + "command -v sqlite3 >/dev/null && sqlite3 -init /dev/null -batch -readonly -list -noheader -separator '\t' "
                + "\"$HOME/.local/share/kactivitymanagerd/resources/database\" \"" + sql + "\" #" + (++runs);
            recentExec.connectSource(pending);
            return true;
        }
        function parse(out) {
            const home = String(StandardPaths.writableLocation(StandardPaths.HomeLocation)).replace(/^file:\/\//, "");
            const xdg = { Desktop: "user-desktop", Documents: "folder-documents", Downloads: "folder-download",
                          Music: "folder-music", Pictures: "folder-pictures", Videos: "folder-videos" };
            const seen = {};
            const p = { shown: [], all: [] }, f = { shown: [], all: [] };
            for (const line of String(out).split("\n")) {
                if (line.startsWith("#cats:")) { fileManager = /(^|[=;])FileManager(;|$)/.test(line); continue; }
                const parts = line.split("\t");
                if (parts.length < 3) continue;
                const activity = parts[0], mime = parts[1], resource = parts.slice(2).join("\t");
                if (!resource || seen[resource]) continue;
                seen[resource] = true;
                const entry = { activity, resource };
                // Saved searches (filenamesearch:?search=…) are neither.
                if (/^[a-z]+search:/.test(resource)) continue;
                const local = resource.startsWith("/");
                const web = /^https?:/.test(resource);
                const dir = mime === "inode/directory";
                const name = resource === "/" ? "/" : local ? resource.replace(/\/+$/, "").split("/").pop() : resource;
                const list = dir ? p : f;
                list.all.push(entry);
                if (list.shown.length >= 5) continue;
                const parent = resource.slice(0, resource.lastIndexOf("/"));
                const icon = dir ? (resource === home ? "user-home"
                                    : resource.startsWith("trash:") ? "user-trash"
                                    : !local ? "folder-network"
                                    : parent === home && xdg[name] ? xdg[name] : "folder")
                           : web ? "text-html"
                           : mime && mime !== "application/octet-stream" ? mime.replace("/", "-")
                           : "text-x-generic";
                list.shown.push({ url: local ? "file://" + resource.split("/").map(encodeURIComponent).join("/") : resource, label: name, icon });
            }
            places = p;
            files = f;
        }
        function forget(items) {
            for (const e of items) {
                DBus.SessionBus.asyncCall({
                    service: "org.kde.ActivityManager", path: "/ActivityManager/Resources/Scoring",
                    iface: "org.kde.ActivityManager.ResourcesScoring", member: "DeleteStatsForResource",
                    arguments: [e.activity, recent.agent, e.resource], signature: "(sss)"
                });
            }
        }
    }
    P5Support.DataSource {
        id: recentExec
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            // Too late (the menu opened without them), or an older lookup.
            if (source !== recent.pending) return;
            recent.parse(data["stdout"] || "");
            root.showMenu();
        }
    }
    // Waits a moment for the lookup before opening the menu without it, so a
    // missing or slow sqlite3 can't hold the menu back.
    Timer { id: recentTimer; interval: 400; onTriggered: { recent.clear(); root.showMenu(); } }

    function openMenu(task) {
        menu.key = task.key;
        menu.url = task.url;
        const appId = String(task.get(TaskManager.AbstractTasksModel.AppId) || "");
        menu.appUrl = task.url.startsWith("preferred:") && appId ? "applications:" + appId + ".desktop" : task.url;
        menu.launcher = task.launcher;
        allPlaces = false;
        menu.canNewInstance = task.get(TaskManager.AbstractTasksModel.CanLaunchNewInstance) === true;
        menu.windows = task.windows;
        menu.visualParent = task;
        // KActivities names an app by its desktop file, without ".desktop".
        const m = /^applications:(.+)\.desktop$/.exec(menu.appUrl);
        const agent = m ? m[1] : appId;
        if (agent && recent.lookup(agent)) recentTimer.start();
        else { recent.clear(); showMenu(); }
    }

    // The current row and windows of the dock entry with this key, after any
    // pending rebuild, or null once it has gone. The menu acts through this,
    // so a window opening or closing while it is open can't make it act on
    // another app.
    function entryFor(key) {
        if (syncTimer.running) { syncTimer.stop(); sync(); }
        const e = peek(key);
        return e ? { row: e.row, kids: kidList(e.kids) } : null;
    }

    // Kills the app's processes outright (SIGKILL), for when it no longer
    // answers a normal close. It goes by the PIDs of the app's own windows
    // rather than by name, so other programs that share the name are safe.
    // Plasma's own windows (a widget's settings, say) are left out, as their
    // process is the whole desktop: by app id here, and in the command by the
    // process that runs it, which is the shell this dock lives in.
    function ownWindow(idx) {
        return /^(org\.kde\.)?plasmashell(\.desktop)?$/.test(String(tasks.data(idx, TaskManager.AbstractTasksModel.AppId) || ""));
    }
    function forceClose(row) {
        const pids = [];
        const add = idx => {
            if (ownWindow(idx)) return;
            const pid = Number(tasks.data(idx, TaskManager.AbstractTasksModel.AppPid));
            if (pid > 1 && pids.indexOf(pid) < 0) pids.push(pid);
        };
        const n = tasks.rowCount(tasks.makeModelIndex(row));
        if (n > 0) for (let i = 0; i < n; i++) add(tasks.makeModelIndex(row, i));
        else add(tasks.makeModelIndex(row));
        if (pids.length) killer.connectSource("for p in " + pids.join(" ") + "; do [ \"$p\" = \"$PPID\" ] || kill -9 \"$p\"; done #" + Date.now());
    }
    P5Support.DataSource {
        id: killer
        engine: "executable"
        onNewData: source => disconnectSource(source)
    }

    // The dock entry with this key as it stands, with its place on the dock,
    // or null. Unlike entryFor it never forces a rebuild, so bindings can use it.
    function peek(key) {
        if (!key) return null;
        for (let i = 0; i < order.count; i++) {
            const e = order.get(i);
            if (e.key === key) return e.row >= 0 && e.row < tasks.count ? { row: e.row, kids: e.kids, index: i } : null;
        }
        return null;
    }

    // ---- window previews ------------------------------------------------------------
    //
    // Hovering an app with windows shows a live picture of each, as KDE's task
    // manager does: click one to go to it, and middle-click it or use its
    // close button to close it. Every tile's tooltip shares this one item,
    // which the tooltip window takes in when it opens; until then it sits in a
    // hidden holder, so it never draws on the panel. The pictures stream only
    // while the tooltip is open.
    Item {
        visible: false
        Item {
            id: previews
            property string key
            property var area: null         // the tooltip showing it, closed after a click
            readonly property bool open: area !== null
            function showFor(k, a) { key = k; area = a; }
            function close() { area = null; }

            // Nothing while closed, so the cards aren't kept up to date unseen.
            readonly property var entry: { void root.rev; return open ? root.peek(key) : null; }
            readonly property int row: entry ? entry.row : -1
            // A string, so the cards (and their streams) are only rebuilt when
            // windows come or go, not on every title change.
            readonly property string kidsText: entry ? entry.kids : ""
            readonly property var kids: root.kidList(kidsText)

            readonly property real space: Kirigami.Units.smallSpacing
            readonly property real thumbW: Kirigami.Units.gridUnit * 12
            readonly property real thumbH: Math.round(thumbW * 0.6)
            readonly property real titleH: Math.round(Kirigami.Units.gridUnit * 1.4)
            readonly property real cardW: thumbW + space * 2
            readonly property real cardH: titleH + thumbH + space * 3
            // A long row of windows scrolls rather than leave the screen.
            readonly property real longest: (root.screenLength > 0 ? root.screenLength : 1600) * 0.8
            readonly property real rowLength: kids.length * (root.vertical ? cardH : cardW) + Math.max(0, kids.length - 1) * space

            width: implicitWidth
            height: implicitHeight
            implicitWidth: Math.max(cards.width, Math.min(header.implicitWidth, cardW * 1.5))
            implicitHeight: header.height + space + cards.height
            Layout.minimumWidth: implicitWidth
            Layout.maximumWidth: implicitWidth
            Layout.minimumHeight: implicitHeight
            Layout.maximumHeight: implicitHeight

            RowLayout {
                id: header
                width: parent.width
                height: Math.round(Kirigami.Units.gridUnit * 1.3)
                spacing: Kirigami.Units.largeSpacing
                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: previews.space
                    // The tile's own tooltip text, so the two always agree.
                    text: previews.area ? previews.area.mainText : ""
                    textFormat: Text.PlainText
                    color: M3.textOnSurface
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }
                Text {
                    Layout.rightMargin: previews.space
                    visible: text !== ""
                    text: previews.area ? previews.area.keys : ""
                    color: M3.textOnSurfaceVariant
                }
            }

            ListView {
                id: cards
                y: header.height + previews.space
                width: root.vertical ? previews.cardW : Math.min(previews.rowLength, previews.longest)
                height: root.vertical ? Math.min(previews.rowLength, previews.longest) : previews.cardH
                orientation: root.vertical ? ListView.Vertical : ListView.Horizontal
                spacing: previews.space
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: previews.rowLength > previews.longest
                model: previews.kids

                delegate: Item {
                    id: card
                    required property var modelData
                    readonly property int kid: modelData
                    function get(role) { void root.rev; return previews.row >= 0 ? tasks.data(root.kidIndex(previews.row, kid), role) : undefined; }
                    readonly property var roles: TaskManager.AbstractTasksModel
                    readonly property string title: String(get(Qt.DisplayRole) || "")
                    readonly property var icon: get(Qt.DecorationRole) || ""
                    readonly property string uuid: { const l = get(roles.WinIdList); return l && l.length > 0 ? String(l[0]) : ""; }
                    readonly property bool minimized: get(roles.IsMinimized) === true
                    readonly property bool focused: get(roles.IsActive) === true
                    readonly property rect geometry: get(roles.Geometry) || Qt.rect(0, 0, 16, 10)
                    readonly property real aspect: geometry.width > 0 && geometry.height > 0 ? geometry.width / geometry.height : 1.6
                    width: previews.cardW
                    height: previews.cardH

                    Rectangle {
                        anchors.fill: parent
                        radius: 16
                        color: card.focused ? Qt.alpha(M3.primary, 0.16) : cardMouse.containsMouse ? M3.hover : "transparent"
                        Behavior on color { ColorAnimation { duration: M3.durFast } }
                    }
                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: m => {
                            if (previews.row < 0) return;
                            const i = root.kidIndex(previews.row, card.kid);
                            if (m.button === Qt.MiddleButton) { tasks.requestClose(i); return; }
                            tasks.requestActivate(i);
                            if (previews.area) previews.area.hideImmediately();
                        }
                    }

                    // The window's icon, title and close button.
                    Item {
                        x: previews.space
                        y: previews.space
                        width: parent.width - previews.space * 2
                        height: previews.titleH
                        Kirigami.Icon {
                            id: smallIcon
                            anchors.verticalCenter: parent.verticalCenter
                            width: Kirigami.Units.iconSizes.small
                            height: width
                            source: card.icon
                        }
                        Text {
                            anchors.left: smallIcon.right
                            anchors.leftMargin: previews.space
                            anchors.right: closeButton.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: card.title
                            textFormat: Text.PlainText
                            color: card.focused ? M3.textOnSurface : M3.textOnSurfaceVariant
                            elide: Text.ElideRight
                        }
                        IconButton {
                            id: closeButton
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            size: previews.titleH
                            icon: "close"
                            // No tooltip: it would replace this one.
                            onClicked: if (previews.row >= 0) tasks.requestClose(root.kidIndex(previews.row, card.kid))
                        }
                    }

                    // The picture, fitted to the window's shape with rounded
                    // corners. A minimised window, or one whose stream hasn't
                    // started, shows the app's icon instead. The icon sits
                    // outside the masked layer, so it shows even where shader
                    // effects don't (Qt's software renderer).
                    Item {
                        id: frame
                        x: previews.space
                        y: previews.space * 2 + previews.titleH
                        width: previews.thumbW
                        height: previews.thumbH
                        readonly property bool live: !card.minimized && !!thumb.item && thumb.item.ready
                        Rectangle {
                            anchors.fill: parent
                            // Kept until the picture has faded fully in.
                            visible: shot.opacity < 1
                            radius: shotMask.radius
                            color: M3.container
                            Kirigami.Icon {
                                anchors.centerIn: parent
                                width: Math.round(frame.height * 0.4)
                                height: width
                                source: card.icon
                            }
                        }
                        Item {
                            id: shot
                            anchors.centerIn: parent
                            width: Math.min(frame.width, frame.height * card.aspect)
                            height: Math.min(frame.height, frame.width / card.aspect)
                            // Transparent, not hidden, until the first frame:
                            // the stream only runs while its item is visible,
                            // so hiding it would stop it ever getting one.
                            opacity: frame.live ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.effects } }
                            layer.enabled: frame.live
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: shotMask
                                // As in M3 Media: a smooth mask edge keeps the corners round.
                                maskThresholdMin: 0.5
                                maskSpreadAtMin: 1.0
                            }
                            Loader {
                                id: thumb
                                anchors.fill: parent
                                active: previews.open && !card.minimized && card.uuid !== ""
                                source: "Thumbnail.qml"
                                onLoaded: item.uuid = Qt.binding(() => card.uuid)
                            }
                        }
                        Rectangle {
                            id: shotMask
                            width: shot.width
                            height: shot.height
                            radius: 12
                            visible: false
                            layer.enabled: true
                        }
                    }
                }
            }
        }
    }

    // ---- panel ------------------------------------------------------------------

    fullRepresentation: Item {
        id: full
        implicitWidth: pill.implicitWidth
        implicitHeight: pill.implicitHeight
        Layout.preferredWidth: root.vertical ? -1 : pill.implicitWidth
        Layout.preferredHeight: root.vertical ? pill.implicitHeight : -1
        Layout.minimumWidth: root.vertical ? -1 : Layout.preferredWidth
        Layout.minimumHeight: root.vertical ? Layout.preferredHeight : -1

        // Tells KWin where each window's icon is, so that a window minimises
        // into it and comes back out of it; KWin plays no animation for a
        // window it has no icon for. Sent again once things have settled after
        // the icons, or anything they sit in on the panel, have moved.
        function publishIcons() {
            for (let i = 0; i < order.count; i++) {
                const t = list.itemAtIndex(i);
                if (!t || t.row < 0 || t.windows === 0) continue;
                const at = t.tileItem.mapToGlobal(0, 0);
                const rect = Qt.rect(at.x, at.y, t.tileItem.width, t.tileItem.height);
                for (const k of t.kidList) tasks.requestPublishDelegateGeometry(root.kidIndex(t.row, k), rect, t.tileItem);
            }
        }
        Timer { id: publishTimer; interval: 250; onTriggered: full.publishIcons() }
        Connections { target: root; function onSynced() { publishTimer.restart(); } }
        // Everything the dock sits in, up to the panel's window: another
        // widget growing moves one of these, not the icons themselves.
        property var holders: []
        function findHolders() {
            const found = [];
            for (let i = full; i; i = i.parent) found.push(i);
            holders = found;
            publishTimer.restart();
        }
        Component.onCompleted: findHolders()
        onParentChanged: findHolders()
        Window.onWindowChanged: findHolders()
        Instantiator {
            model: full.holders
            Connections {
                required property var modelData
                target: modelData
                function onXChanged() { publishTimer.restart(); }
                function onYChanged() { publishTimer.restart(); }
            }
        }

        Rectangle {
            id: pill
            anchors.centerIn: parent
            readonly property real pad: root.pillPad
            implicitWidth: root.vertical ? root.slot + pad * 2 : Math.max(root.slot + pad * 2, list.contentWidth + pad * 2)
            implicitHeight: root.vertical ? Math.max(root.slot + pad * 2, list.contentHeight + pad * 2) : root.slot + pad * 2
            radius: Math.min(width, height) / 2
            color: M3.container
            visible: order.count > 0

            // Hover is worked out from where the pointer is over the dock, not
            // each tile's own hover state: tiles slide when the dock changes
            // (a desktop switch, say), and one that slid out from under a still
            // pointer kept its hover circle.
            HoverHandler { id: dockHover }
            Behavior on implicitWidth { enabled: !root.vertical && root.dragRow < 0; NumberAnimation { duration: 380; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatial } }
            Behavior on implicitHeight { enabled: root.vertical && root.dragRow < 0; NumberAnimation { duration: 380; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatial } }

            ListView {
                id: list
                // Pinned to the pill's start edge, not centred: the pill's
                // width eases while the row's changes at once, so a centred
                // row slid the pinned apps whenever another app came or went.
                x: root.vertical ? (parent.width - width) / 2 : pill.pad
                y: root.vertical ? pill.pad : (parent.height - height) / 2
                width: root.vertical ? root.cell : contentWidth
                height: root.vertical ? contentHeight : root.cell
                orientation: root.vertical ? ListView.Vertical : ListView.Horizontal
                interactive: false
                model: order
                // Delegates move instead of being rebuilt, so a drag survives
                // the reorder it causes.
                move: Transition { NumberAnimation { properties: "x,y"; duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatial } }
                displaced: Transition { NumberAnimation { properties: "x,y"; duration: 350; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatial } }
                add: Transition {
                    id: addT
                    // Pinned slots and the first fill never animate.
                    readonly property bool still: !root.ready || (ViewTransition.item ? ViewTransition.item.pinned : false)
                    readonly property bool fade: root.switching && !still
                    ParallelAnimation {
                        NumberAnimation { property: "opacity"; from: addT.still ? 1 : 0; to: 1; duration: addT.still ? 0 : 220; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.effects }
                        NumberAnimation { property: "scale"; from: addT.still || addT.fade ? 1 : 0.4; to: 1; duration: addT.still || addT.fade ? 0 : 420; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatial }
                    }
                }
                remove: Transition {
                    id: removeT
                    // Pinned slots and the first fill never animate.
                    readonly property bool still: !root.ready || (ViewTransition.item ? ViewTransition.item.pinned : false)
                    readonly property bool fade: root.switching && !still
                    ParallelAnimation {
                        NumberAnimation { property: "opacity"; to: 0; duration: removeT.still ? 0 : 180; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.effects }
                        NumberAnimation { property: "scale"; to: removeT.still || removeT.fade ? 1 : 0.4; duration: removeT.still || removeT.fade ? 0 : 200; easing.type: Easing.InCubic }
                    }
                }

                delegate: Item {
                    id: task
                    required property int index
                    required property string key
                    required property int row
                    required property bool pinned
                    required property string kids
                    readonly property var kidList: root.kidList(kids)
                    readonly property alias tileItem: tile
                    onXChanged: publishTimer.restart()
                    onYChanged: publishTimer.restart()
                    onWidthChanged: publishTimer.restart()
                    onHeightChanged: publishTimer.restart()
                    // Reads the TasksModel row this entry shows. Every read goes
                    // through root.rev: a model index for the same row compares
                    // equal, so a binding on the index alone missed data changes (a
                    // pinned app kept its window dot after the window left the desktop).
                    function get(role) { void root.rev; return tasks.data(tasks.makeModelIndex(row), role); }
                    readonly property var roles: TaskManager.AbstractTasksModel
                    readonly property bool starting: get(roles.IsStartup) === true
                    // Windows on this desktop; with none the slot looks like a launcher.
                    readonly property int windows: starting ? 0 : kidList.length
                    readonly property bool launcher: get(roles.IsLauncher) === true || (!starting && windows === 0)
                    // Focused only through a window shown here: the app's row stays
                    // active while its focused window is on another desktop (KWin
                    // can keep it focused over an empty desktop), which tinted a
                    // slot that shows no window.
                    readonly property bool active: windows > 0
                        && kidList.some(k => (void root.rev, tasks.data(root.kidIndex(row, k), roles.IsActive)) === true)
                    // Re-read on every pointer move and whenever the tile moves (the
                    // list itself never scrolls).
                    readonly property bool hovered: dockHover.hovered
                        && (x, y, tile.contains(tile.mapFromItem(pill, dockHover.point.position)))
                    readonly property bool urgent: get(roles.IsDemandingAttention) === true
                    readonly property string url: String(get(roles.LauncherUrlWithoutIcon) || "")
                    readonly property string display: String(get(Qt.DisplayRole) || "")
                    readonly property string appName: String(get(roles.AppName) || "") || display
                    // Gap after the last pinned app, when other apps follow.
                    readonly property bool lastPinned: root.gapShown && index === root.pinnedCount - 1
                    // A pinned app being dragged off the dock, to unpin it.
                    readonly property bool leaving: root.dragOff && root.dragRow === index
                    // Sound from this app's windows: playing, or all of it muted.
                    // The streams are matched by the app's id, process and name,
                    // so they are looked up again only when those or the sound
                    // change, not on every title or focus change.
                    readonly property string soundOf: windows > 0
                        ? [get(roles.AppId), get(roles.AppPid), get(roles.AppName)].join("\n") : ""
                    readonly property var streams: { void soundOf; return soundOf ? root.streamsFor(row) : []; }
                    readonly property bool sounding: streams.some(s => !s.corked && !s.muted)
                    readonly property bool silenced: streams.length > 0 && streams.every(s => s.muted)

                    width: root.vertical ? root.cell : root.cell + (lastPinned ? root.gap : 0)
                    height: root.vertical ? root.cell + (lastPinned ? root.gap : 0) : root.cell
                    z: root.dragRow === index ? 2 : 1

                    Item {
                        id: tile
                        width: root.cell
                        height: root.cell

                        // Hover, press and focus layer behind the icon. While
                        // pressed, the circle squashes into a rounded square and
                        // springs back on release: M3 Expressive's shape morph.
                        Rectangle {
                            id: layer
                            anchors.fill: parent
                            anchors.margins: 1
                            readonly property bool pressed: mouse.pressed && root.dragRow < 0
                            radius: pressed ? height * 0.3 : height / 2
                            Behavior on radius { NumberAnimation { duration: 350; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatialFast } }
                            color: task.active ? Qt.alpha(M3.primary, 0.22)
                                 : pressed ? Qt.alpha(M3.textOnSurface, 0.14)
                                 : task.hovered ? M3.hover : "transparent"
                            Behavior on color { ColorAnimation { duration: M3.durFast } }
                        }
                        // An app asking for attention pulses red a few times,
                        // then stays lit until it has it. A pulse that never
                        // stopped redrew the panel every frame for as long as a
                        // chat app went unread.
                        Rectangle {
                            anchors.fill: layer
                            radius: layer.radius
                            color: M3.error
                            property real glow: 0.3
                            opacity: task.urgent ? glow : 0
                            // Fades out when the app has been seen to; the pulse
                            // itself drives the opacity frame by frame.
                            Behavior on opacity { enabled: !task.urgent; NumberAnimation { duration: M3.durFast } }
                            SequentialAnimation on glow {
                                running: task.urgent
                                SequentialAnimation {
                                    loops: 4
                                    NumberAnimation { from: 0.12; to: 0.45; duration: 650; easing.type: Easing.InOutSine }
                                    NumberAnimation { from: 0.45; to: 0.12; duration: 650; easing.type: Easing.InOutSine }
                                }
                                NumberAnimation { to: 0.3; duration: 650; easing.type: Easing.InOutSine }
                            }
                        }

                        Kirigami.Icon {
                            id: icon
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: root.vertical ? 0 : -1
                            anchors.horizontalCenterOffset: root.vertical ? -1 : 0
                            width: root.iconSize
                            height: width
                            source: task.get(Qt.DecorationRole) || ""
                            active: task.hovered
                            opacity: task.starting ? 0.5 : 1
                            SequentialAnimation on opacity {
                                running: task.starting
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.35; duration: 500 }
                                NumberAnimation { to: 0.9; duration: 500 }
                            }
                        }

                        // Window count: one dot per window (up to three); the
                        // focused app's dots join into a bar.
                        Row {
                            visible: !root.vertical && task.windows > 0
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 1
                            spacing: 2
                            Repeater {
                                model: task.active ? 1 : Math.min(3, task.windows)
                                Rectangle {
                                    width: task.active ? root.cell * 0.4 : 4
                                    height: 3
                                    radius: 1.5
                                    color: task.urgent ? M3.error : task.active ? M3.primary : M3.textOnSurfaceVariant
                                    Behavior on width { enabled: !root.switching; NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatial } }
                                    // Grows in when it appears (a window opened, or focus moved here).
                                    // No grow-in on a desktop switch: the dots just change with the desktop.
                                    scale: root.switching ? 1 : 0
                                    Component.onCompleted: scale = 1
                                    Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatialFast } }
                                }
                            }
                        }
                        Column {
                            visible: root.vertical && task.windows > 0
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: parent.right
                            anchors.rightMargin: 1
                            spacing: 2
                            Repeater {
                                model: task.active ? 1 : Math.min(3, task.windows)
                                Rectangle {
                                    width: 3
                                    height: task.active ? root.cell * 0.4 : 4
                                    radius: 1.5
                                    color: task.urgent ? M3.error : task.active ? M3.primary : M3.textOnSurfaceVariant
                                    Behavior on height { enabled: !root.switching; NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatial } }
                                    // No grow-in on a desktop switch: the dots just change with the desktop.
                                    scale: root.switching ? 1 : 0
                                    Component.onCompleted: scale = 1
                                    Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatialFast } }
                                }
                            }
                        }

                        // Dragged off the dock, a pinned app fades and shrinks
                        // to show it comes off on release.
                        opacity: task.leaving ? 0.35 : 1
                        Behavior on opacity { NumberAnimation { duration: M3.durFast } }
                        scale: task.leaving ? 0.75 : layer.pressed ? M3.pressScale : 1
                        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatialFast } }
                    }

                    MouseArea {
                        id: mouse
                        anchors.fill: tile
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        cursorShape: root.dragRow === task.index ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                        preventStealing: true
                        property point pressAt
                        property bool dragging: false

                        onPressed: m => { pressAt = Qt.point(m.x, m.y); dragging = false; }
                        // See "dragging" near the top: pinned apps reorder or come
                        // off the dock, others reorder or join the pinned ones.
                        // The pointer stays with this area while held, even off
                        // the panel.
                        onPositionChanged: m => {
                            if (!pressed || !(m.buttons & Qt.LeftButton)) return;
                            if (!dragging && Math.hypot(m.x - pressAt.x, m.y - pressAt.y) < 8) return;
                            if (!dragging) { dragging = true; root.startDrag(task.key); }
                            const p = mapToItem(list.contentItem, m.x, m.y);
                            root.dragMove(root.vertical ? p.y : p.x, root.vertical ? p.x : p.y);
                        }
                        onReleased: { if (dragging) root.endDrag(true); }
                        onCanceled: { if (dragging) root.endDrag(false); dragging = false; }
                        onClicked: m => {
                            if (dragging) { dragging = false; return; }
                            if (m.button === Qt.RightButton) { root.openMenu(task); return; }
                            // Look the entry up now: a click just before may have
                            // started a window and left this delegate's row stale.
                            const e = root.entryFor(task.key);
                            if (!e) return;
                            if (m.button === Qt.MiddleButton) tasks.requestNewInstance(tasks.makeModelIndex(e.row));
                            else root.activate(e.row, e.kids);
                        }
                        // Without this, a double-click's second press also counts as
                        // a click: it found the window the first one had just raised
                        // and minimised it, or launched the app a second time.
                        onDoubleClicked: m => {}
                        // One window per notch; a touchpad has to travel a
                        // notch's worth, so it can't flick through them all.
                        WheelSteps { id: wheelSteps }
                        onWheel: w => {
                            const n = wheelSteps.add(w);
                            if (n === 0) return;
                            const e = root.entryFor(task.key);
                            if (e && e.kids.length > 0) root.cycle(e.row, e.kids, n < 0 ? 1 : -1);
                        }
                    }

                    // A speaker on an app that is playing sound, crossed out when
                    // it is muted. Clicking it mutes or unmutes the app.
                    Rectangle {
                        id: badge
                        readonly property bool shown: task.sounding || task.silenced
                        x: tile.width - width
                        width: Math.round(root.cell * 0.42)
                        height: width
                        radius: width / 2
                        color: M3.primaryContainer
                        scale: shown ? 1 : 0
                        visible: scale > 0
                        Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: badge.shown ? M3.spatialFast : M3.effects } }
                        MIcon {
                            anchors.centerIn: parent
                            name: task.silenced ? "volume_off" : "volume_up"
                            size: parent.width * 0.72
                            color: M3.textOnPrimaryContainer
                        }
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -2
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setMuted(task.key, !task.silenced)
                        }
                    }

                    PlasmaCore.ToolTipArea {
                        id: toolTip
                        anchors.fill: tile
                        active: root.dragRow < 0
                        location: Plasmoid.location
                        // An app with windows shows their previews instead of
                        // text (see "window previews" below).
                        readonly property bool rich: root.cfg.previews && task.windows > 0
                        mainItem: rich ? previews : null
                        interactive: rich
                        mainText: task.appName
                        readonly property string state: task.launcher ? (task.pinned ? "Pinned" : "")
                               : task.windows > 1 ? task.windows + " windows"
                               : (task.display !== mainText ? task.display : "")
                        readonly property string keys: root.entryKeys[task.index + 1] || ""
                        subText: [state, keys].filter(s => s).join(" · ")
                        textFormat: Text.PlainText    // a window's title can be a web page's
                        onAboutToShow: {
                            root.readEntryKeys(task.index + 1);
                            if (rich) previews.showFor(task.key, toolTip);
                        }
                        onToolTipVisibleChanged: shown => { if (!shown && previews.area === toolTip) previews.close(); }
                    }
                }
            }
        }

        // Drags from elsewhere (see "dropping" near the top). Held over an app,
        // a drag brings its window forward after a moment, so it can go on
        // into it.
        DropArea {
            id: drops
            anchors.fill: parent
            // The entry held over, by key: the dock can shift under a held drag.
            property string over
            // The gap after the pinned apps belongs to the last one's delegate,
            // but it is no app: -1 there, so a dropped app is pinned after them.
            function at(d) {
                const p = mapToItem(list.contentItem, d.x, d.y);
                const i = list.indexAt(p.x, p.y);
                const past = (root.vertical ? p.y : p.x) >= root.pinnedCount * root.cell;
                return i === root.pinnedCount - 1 && root.gapShown && past ? -1 : i;
            }
            function keyAt(d) { const i = at(d); return i >= 0 && i < order.count ? order.get(i).key : ""; }
            onEntered: d => {
                // A widget dragged from "Add Widgets" is the panel's to take,
                // as KDE's task manager leaves it.
                if (d.formats.indexOf("text/x-plasmoidservicename") >= 0) { d.accepted = false; return; }
                over = keyAt(d);
                raiseTimer.restart();
            }
            onPositionChanged: d => { const k = keyAt(d); if (k !== over) { over = k; raiseTimer.restart(); } }
            onExited: { over = ""; raiseTimer.stop(); }
            onDropped: d => {
                raiseTimer.stop();
                if (d.hasUrls && root.dropUrls(d.urls, at(d))) d.accept(Qt.CopyAction);
                over = "";
            }
            Timer { id: raiseTimer; interval: 500; onTriggered: root.raiseEntry(drops.over) }
        }

        // Shown on an empty dock so it stays findable on the panel.
        MIcon {
            anchors.centerIn: parent
            visible: order.count === 0
            name: "apps"
            size: root.slot * 0.6
            color: M3.textOnSurfaceVariant
        }
    }
}
