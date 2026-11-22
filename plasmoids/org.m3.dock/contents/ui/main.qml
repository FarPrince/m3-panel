// M3 Expressive dock for a Plasma panel, after caelestia's bar dock: pinned
// apps first, then other running apps, in one rounded container. Dots under an
// icon count its windows; the focused app's dot stretches into a bar.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.plasma.workspace.dbus as DBus
import org.kde.plasma.plasma5support as P5Support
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
        launcherList: root.cfg.launchers
        // Pinning from the menu or reordering changes the list here; keep the
        // saved copy in step (and don't write back an unchanged list).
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
        // Hold the order still while a pinned app is being dragged.
        if (dragRow >= 0) { rev++; return; }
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
        let n = 0;
        while (n < order.count && order.get(n).pinned) n++;
        pinnedCount = n;
        rev++;
        if (!ready) Qt.callLater(() => root.ready = true);
    }

    // Drag reorder: writes the pinned part of the dock order back as the
    // launcher list (keys hold the exact launcher entries).
    function savePinnedOrder() {
        const list = [];
        for (let i = 0; i < pinnedCount; i++) list.push(order.get(i).key.slice(4));
        for (const url of tasks.launcherList) if (list.indexOf(url) < 0) list.push(url);
        root.cfg.launchers = list;
    }

    // Click: start a launcher or bring a window forward (unminimising it).
    // Clicking the app that already has focus does nothing; middle-click
    // opens a new window. An app with several windows here cycles
    // through them. A pinned app whose windows are all on other desktops
    // starts a new one here, as its launcher would.
    function activate(row, kids) {
        const A = TaskManager.AbstractTasksModel;
        const idx = tasks.makeModelIndex(row);
        if (tasks.data(idx, A.IsStartup) === true) return;
        if (tasks.data(idx, A.IsLauncher) === true) { tasks.requestActivate(idx); return; }
        if (kids.length === 0) { tasks.requestNewInstance(idx); return; }
        if (kids.length > 1) { cycle(row, kids, 1); return; }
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

    // Meta+1..9 and Meta+0 open the matching dock entry. KDE's task manager
    // registers these as plasmashell's "activate task manager entry N"; that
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
        const e = order.get(n);
        if (e.row < 0 || e.row >= tasks.count) return;
        activate(e.row, kidList(e.kids));
    }

    // ---- sizes ------------------------------------------------------------------

    readonly property real thickness: Plasmoid.formFactor === PlasmaCore.Types.Planar
        ? Kirigami.Units.gridUnit * 2.2 : vertical ? width : height
    readonly property real slot: M3.slot(thickness)
    readonly property int iconSize: Math.round(thickness * Math.max(40, Math.min(90, cfg.iconScale)) / 100)
    readonly property int cell: iconSize + Math.round(slot * 0.36)
    readonly property int gap: cfg.separator ? Math.round(slot * Math.max(0, Math.min(300, cfg.separatorSize)) / 100) : 0

    // Row being dragged to a new place, or -1.
    property int dragRow: -1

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

    PlasmaExtras.Menu {
        id: menu
        property string key               // the entry's stable key; its row can shift while the menu is open
        property string url
        property string appName
        property bool launcher: false
        property int windows: 0
        readonly property bool pinned: root.isPinned(url)

        PlasmaExtras.MenuItem {
            text: menu.launcher ? "Open " + menu.appName : "New window"
            icon: "list-add"
            onClicked: { const e = root.entryFor(menu.key); if (e) tasks.requestNewInstance(tasks.makeModelIndex(e.row)); }
        }
        PlasmaExtras.MenuItem {
            visible: menu.url !== ""
            text: menu.pinned ? "Unpin" : "Pin to dock"
            icon: menu.pinned ? "window-unpin" : "window-pin"
            onClicked: menu.pinned ? tasks.requestRemoveLauncher(menu.url) : tasks.requestAddLauncher(menu.url)
        }
        PlasmaExtras.MenuItem { separator: true; visible: menu.windows > 0 }
        PlasmaExtras.MenuItem {
            visible: menu.windows > 0
            text: menu.windows > 1 ? "Close all " + menu.windows + " windows" : "Close window"
            icon: "window-close"
            // Only the windows on this desktop, the ones the dots count.
            onClicked: { const e = root.entryFor(menu.key); if (e) for (const k of e.kids) tasks.requestClose(root.kidIndex(e.row, k)); }
        }
        PlasmaExtras.MenuItem {
            visible: menu.windows > 0
            text: "Force close"
            icon: "process-stop"
            onClicked: { const e = root.entryFor(menu.key); if (e) root.forceClose(e.row); }
        }
    }

    // The current row and windows of the dock entry with this key, after any
    // pending rebuild, or null once it has gone. The menu acts through this,
    // so a window opening or closing while it is open can't make it act on
    // another app.
    function entryFor(key) {
        if (syncTimer.running) { syncTimer.stop(); sync(); }
        for (let i = 0; i < order.count; i++) {
            const e = order.get(i);
            if (e.key === key) return e.row >= 0 && e.row < tasks.count ? { row: e.row, kids: kidList(e.kids) } : null;
        }
        return null;
    }

    // Kills the app's processes outright (SIGKILL), for when it no longer
    // answers a normal close. It goes by the PIDs of the app's own windows
    // rather than by name, so other programs that share the name are safe.
    function forceClose(row) {
        const pids = [];
        const add = idx => {
            const pid = Number(tasks.data(idx, TaskManager.AbstractTasksModel.AppPid));
            if (pid > 1 && pids.indexOf(pid) < 0) pids.push(pid);
        };
        const n = tasks.rowCount(tasks.makeModelIndex(row));
        if (n > 0) for (let i = 0; i < n; i++) add(tasks.makeModelIndex(row, i));
        else add(tasks.makeModelIndex(row));
        if (pids.length) killer.connectSource("kill -9 " + pids.join(" ") + " #" + Date.now());
    }
    P5Support.DataSource {
        id: killer
        engine: "executable"
        onNewData: source => disconnectSource(source)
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

        Rectangle {
            id: pill
            anchors.centerIn: parent
            readonly property real pad: 4
            implicitWidth: root.vertical ? root.slot + 8 : Math.max(root.slot + 8, list.contentWidth + pad * 2)
            implicitHeight: root.vertical ? Math.max(root.slot + 8, list.contentHeight + pad * 2) : root.slot + 8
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
                    // The TasksModel row this entry shows. Every read goes through
                    // root.rev: a model index for the same row compares equal, so
                    // a binding on the index alone missed data changes (a pinned
                    // app kept its window dot after the window left the desktop).
                    readonly property var idx: (root.rev, tasks.makeModelIndex(row))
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
                    readonly property bool lastPinned: root.cfg.separator && pinned
                        && index === root.pinnedCount - 1 && order.count > root.pinnedCount

                    width: root.vertical ? root.cell : root.cell + (lastPinned ? root.gap : 0)
                    height: root.vertical ? root.cell + (lastPinned ? root.gap : 0) : root.cell
                    z: root.dragRow === index ? 2 : 1

                    Item {
                        id: tile
                        width: root.cell
                        height: root.cell

                        // Hover and focus layer behind the icon.
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 1
                            radius: height / 2
                            color: task.urgent ? Qt.alpha(M3.error, 0.35)
                                 : task.active ? Qt.alpha(M3.primary, 0.22)
                                 : task.hovered ? M3.hover : "transparent"
                            Behavior on color { ColorAnimation { duration: M3.durFast } }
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

                        scale: mouse.pressed && root.dragRow < 0 ? M3.pressScale : 1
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
                        // Dragging a pinned app moves it among the pinned ones.
                        onPositionChanged: m => {
                            if (!pressed || !task.pinned || !(m.buttons & Qt.LeftButton)) return;
                            if (!dragging && Math.hypot(m.x - pressAt.x, m.y - pressAt.y) < 8) return;
                            dragging = true;
                            root.dragRow = task.index;
                            const p = mapToItem(list.contentItem, m.x, m.y);
                            const over = list.indexAt(p.x, p.y);
                            if (over >= 0 && over < root.pinnedCount && over !== task.index) {
                                order.move(task.index, over, 1);
                                root.dragRow = over;
                            }
                        }
                        function endDrag() { root.savePinnedOrder(); root.dragRow = -1; root.queueSync(); }
                        onReleased: { if (dragging) endDrag(); }
                        onCanceled: { if (dragging) endDrag(); dragging = false; }
                        onClicked: m => {
                            if (dragging) { dragging = false; return; }
                            if (m.button === Qt.MiddleButton) {
                                tasks.requestNewInstance(task.idx);
                            } else if (m.button === Qt.RightButton) {
                                menu.key = task.key;
                                menu.url = task.url;
                                menu.appName = task.appName;
                                menu.launcher = task.launcher;
                                menu.windows = task.windows;
                                menu.visualParent = task;
                                menu.openRelative();
                            } else {
                                // Look the entry up now: a click just before may have
                                // started a window and left this delegate's row stale.
                                const e = root.entryFor(task.key);
                                if (e) root.activate(e.row, e.kids);
                            }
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
                            if (task.windows > 0 && n !== 0) root.cycle(task.row, task.kidList, n < 0 ? 1 : -1);
                        }
                    }

                    PlasmaCore.ToolTipArea {
                        anchors.fill: tile
                        active: root.dragRow < 0
                        mainText: task.appName
                        readonly property string state: task.launcher ? (task.pinned ? "Pinned" : "")
                               : task.windows > 1 ? task.windows + " windows"
                               : (task.display !== mainText ? task.display : "")
                        readonly property string keys: task.index < root.entryShortcuts ? "Meta+" + ((task.index + 1) % 10) : ""
                        subText: [state, keys].filter(s => s).join(" · ")
                    }
                }
            }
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
