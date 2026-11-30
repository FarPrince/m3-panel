// M3 Expressive notifications bell for a Plasma panel, after caelestia's bar
// notifications indicator. Plasma keeps showing the popups; this reads its
// history (the plasmoid runs inside plasmashell, which owns the notification
// server) and switches Do Not Disturb, the same setting Plasma's own
// Notifications applet changes.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQml.Models
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.notificationmanager as NotificationManager
import org.kde.kirigami as Kirigami
import "common"

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property var cfg: Plasmoid.configuration

    readonly property real thickness: Plasmoid.formFactor === PlasmaCore.Types.Planar
        ? Kirigami.Units.gridUnit * 2.2 : vertical ? width : height
    readonly property real slot: M3.slot(thickness)

    // ---- data -------------------------------------------------------------------

    NotificationManager.Notifications {
        id: history
        showExpired: true
        showDismissed: true
        showJobs: false
        showNotifications: true
        sortMode: NotificationManager.Notifications.SortByDate
        sortOrder: Qt.DescendingOrder
        groupMode: NotificationManager.Notifications.GroupApplicationsFlat
        groupLimit: 2
        limit: Math.max(5, root.cfg.limit)
        // Anything newer than the last time the list was opened is unread.
        lastRead: root.cfg.lastRead ? new Date(root.cfg.lastRead) : new Date(0)
        urgencies: NotificationManager.Notifications.LowUrgency | NotificationManager.Notifications.NormalUrgency
                 | NotificationManager.Notifications.CriticalUrgency
    }
    readonly property int unread: history.unreadNotificationsCount
    // File transfers and other progress (Dolphin's copies, downloads) come
    // in as jobs. They get a model of their own, ungrouped, as Plasma's own
    // popups have it, so a transfer in progress sits at the top of the list
    // rather than inside an app's group.
    NotificationManager.Notifications {
        id: jobs
        showJobs: true
        showNotifications: false
        showExpired: true
        showDismissed: true
        sortMode: NotificationManager.Notifications.SortByDate
        sortOrder: Qt.DescendingOrder
        groupMode: NotificationManager.Notifications.GroupDisabled
    }

    // The list shows a copy of the history, refreshed from the event loop a
    // moment after it changes, never the history itself (see CLAUDE.md).
    // `rows` holds a key, a kind and a `rev` per row; the rest is in `info`
    // (a ListModel can't hold lists or images). `info` changes in place, so
    // only rows whose `rev` is bumped re-read it.
    ListModel { id: rows }
    property var info: ({})
    property int rev: 0
    property bool clearable: false
    Timer { id: syncLater; interval: 30; onTriggered: root.sync() }
    Instantiator {
        model: [jobs, history]
        delegate: Connections {
            required property var modelData
            target: modelData
            function onRowsInserted() { syncLater.restart(); }
            function onRowsRemoved() { syncLater.restart(); }
            function onRowsMoved() { syncLater.restart(); }
            function onDataChanged() { syncLater.restart(); }
            function onModelReset() { syncLater.restart(); }
            function onLayoutChanged() { syncLater.restart(); }
        }
    }
    Component.onCompleted: sync()

    // Every live row of both models, jobs first: its model, its index there,
    // its kind and its key. A heading is keyed by app name, origin and
    // desktop entry (see CLAUDE.md). Keys are what Plasma groups by and
    // notification ids, so they shouldn't repeat; a row whose key does is
    // left out rather than renamed, so a key always means the same row.
    // Given `want`, it stops at that key's row and returns just that one.
    property var warned: ({})
    function liveRows(want) {
        const N = NotificationManager.Notifications;
        const out = [];
        const seen = new Set();
        for (const m of [jobs, history]) {
            for (let i = 0, n = m.count; i < n; ++i) {
                const index = m.index(i, 0);
                const kind = m.data(index, N.IsGroupRole) === true ? "group" : m === jobs ? "job" : "note";
                const key = kind === "group"
                    ? "g:" + (m.data(index, N.ApplicationNameRole) || "") + "|" + (m.data(index, N.OriginNameRole) || "")
                      + "|" + (m.data(index, N.DesktopEntryRole) || "")
                    : kind[0] + ":" + m.data(index, N.IdRole);
                if (seen.has(key)) {
                    // Once per key: this runs on every refresh.
                    if (!warned[key]) { warned[key] = true; console.warn("m3 notifications: repeated key " + key); }
                    continue;
                }
                seen.add(key);
                const e = { model: m, index: index, kind: kind, key: key };
                if (want !== undefined) { if (key === want) return [e]; continue; }
                out.push(e);
            }
        }
        return out;
    }
    // The live row a key is on now, or null if it has gone.
    function liveRow(key) { return liveRows(key)[0] || null; }

    // Whether two copied values are the same. Lists come from the model as
    // sequences, not arrays, and dates may be invalid (NaN).
    function same(a, b) {
        if (a instanceof Date || b instanceof Date)
            return a instanceof Date && b instanceof Date && String(a.getTime()) === String(b.getTime());
        if (a && b && typeof a === "object" && a.length !== undefined) {
            if (a.length !== b.length) return false;
            for (let i = 0; i < a.length; ++i) if (String(a[i]) !== String(b[i])) return false;
            return true;
        }
        return String(a) === String(b);
    }
    // The image is left out: each read hands back a new copy, and an
    // updated notification changes `updated` anyway.
    function sameEntry(a, b) {
        for (const f in b) if (f !== "image" && !same(a[f], b[f])) return false;
        return true;
    }

    function sync() {
        const N = NotificationManager.Notifications;
        const live = liveRows();
        const fresh = {};
        for (const e of live) {
            const d = role => e.model.data(e.index, role);
            // Plain values only, never JobDetailsRole (see CLAUDE.md). The
            // job roles are empty on a notification's row.
            fresh[e.key] = {
                kind: e.kind,
                jobState: d(N.JobStateRole) || 0,
                percentage: d(N.PercentageRole) || 0,
                jobError: d(N.JobErrorRole) || 0,
                suspendable: d(N.SuspendableRole) === true,
                killable: d(N.KillableRole) === true,
                isInGroup: d(N.IsInGroupRole) === true,
                expanded: d(N.IsGroupExpandedRole) === true,
                childCount: d(N.GroupChildrenCountRole) || 0,
                shownCount: d(N.ExpandedGroupChildrenCountRole) || 0,
                applicationName: d(N.ApplicationNameRole) || "",
                applicationIconName: d(N.ApplicationIconNameRole) || "",
                summary: d(N.SummaryRole) || "",
                body: d(N.BodyRole) || "",
                image: e.kind === "note" ? d(N.ImageRole) : undefined,
                iconName: d(N.IconNameRole) || "",
                created: d(N.CreatedRole),
                updated: d(N.UpdatedRole),
                read: d(N.ReadRole) === true,
                urls: d(N.UrlsRole) || [],
                hasDefaultAction: d(N.HasDefaultActionRole) === true,
                actionNames: d(N.ActionNamesRole) || [],
                actionLabels: d(N.ActionLabelsRole) || [],
                resident: d(N.ResidentRole) === true,
            };
        }
        // The history's row limit counts headings too, so the cut can leave a
        // heading with nothing under it; such a heading never makes the copy.
        const all = live.map(e => e.key);
        const keys = all.filter((k, i) => fresh[k].kind !== "group" || (i + 1 < all.length && fresh[all[i + 1]].isInGroup));

        // Bring `info` up to date in place, noting which rows changed.
        const changed = new Set();
        const wanted = new Set(keys);
        for (const k in info) if (!wanted.has(k)) delete info[k];
        for (const k of keys) {
            const prev = info[k];
            if (prev && sameEntry(prev, fresh[k])) continue;
            // Keep the previous lists when they haven't changed: a new list
            // makes the card's Repeater rebuild every button.
            if (prev) for (const f of ["urls", "actionNames", "actionLabels"])
                if (same(prev[f], fresh[k][f])) fresh[k][f] = prev[f];
            info[k] = fresh[k];
            changed.add(k);
        }
        rev++;
        // Clearing leaves running transfers, so with nothing else there is
        // nothing for the clear button to do.
        clearable = keys.some(k => info[k].kind !== "job"
                                   || info[k].jobState === NotificationManager.Notifications.JobStateStopped);
        // Bring `rows` in line key by key, so only rows that really come or
        // go animate, and the scroll position stays put.
        for (let i = rows.count - 1; i >= 0; --i) if (!wanted.has(rows.get(i).key)) rows.remove(i);
        for (let i = 0; i < keys.length; ++i) {
            const k = keys[i];
            if (!(i < rows.count && rows.get(i).key === k)) {
                let j = -1;
                for (let m = i + 1; m < rows.count; ++m) if (rows.get(m).key === k) { j = m; break; }
                if (j < 0) { rows.insert(i, { key: k, kind: info[k].kind, rev: rev }); continue; }
                rows.move(j, i, 1);
            }
            if (changed.has(k)) rows.setProperty(i, "rev", rev);
        }
    }
    // Text sizes follow the desktop's font setting (13 px at the default).
    readonly property real pt: Kirigami.Theme.defaultFont.pointSize
    // Loaded on first use, so a missing kcmutils only costs the settings button.
    Lazy { id: settingsOpener; source: Qt.resolvedUrl("common/OpenSettings.qml") }

    NotificationManager.Settings { id: settings; live: true }
    // A tick keeps a timed Do Not Disturb honest when its end passes.
    property date now: new Date()
    Timer { interval: 30000; running: true; repeat: true; onTriggered: root.now = new Date() }
    readonly property bool dnd: {
        const until = settings.notificationsInhibitedUntil;
        return (!!until && !isNaN(until.getTime()) && until > now) || settings.notificationsInhibitedByApplication;
    }
    function setDnd(on) {
        if (on) {
            const until = new Date();
            until.setFullYear(until.getFullYear() + 1);
            settings.notificationsInhibitedUntil = until;
        } else {
            settings.notificationsInhibitedUntil = undefined;
            settings.revokeApplicationInhibitions();
        }
        settings.save();
        now = new Date();
    }

    // Opening the list marks everything read (the badge clears), but the
    // dots in the list compare against the time it was last opened before
    // this, so what arrived since still shows as new while it's open.
    property date seenBefore: history.lastRead
    onExpandedChanged: () => {
        if (!root.expanded) return;
        seenBefore = history.lastRead;
        root.cfg.lastRead = new Date().toISOString();
    }

    // Markup to plain text. Tags first and &amp; last, so "&amp;lt;" stays the
    // literal text "&lt;" instead of being decoded twice.
    function plain(s) {
        return String(s || "")
            .replace(/<br\s*\/?>/gi, "\n")
            .replace(/<[^>]*>/g, "")
            .replace(/&nbsp;/g, " ").replace(/&quot;/g, "\"").replace(/&#0*39;|&apos;/g, "'")
            .replace(/&lt;/g, "<").replace(/&gt;/g, ">")
            .replace(/&#(\d+);/g, (m, n) => Number(n) <= 0x10FFFF ? String.fromCodePoint(Number(n)) : m)
            .replace(/&amp;/g, "&")
            // Trailing line breaks would draw as an empty line under the text.
            .trim();
    }

    function ago(date) {
        // Some apps' notifications carry no time.
        if (!(date instanceof Date) || isNaN(date.getTime())) return "";
        const s = Math.max(0, (now - date) / 1000);
        if (s < 60) return "now";
        if (s < 3600) return Math.floor(s / 60) + " min";
        if (s < 86400) return Math.floor(s / 3600) + " h";
        return Qt.formatDate(date, "d MMM");
    }

    toolTipMainText: dnd ? "Do Not Disturb" : "Notifications"
    toolTipSubText: unread > 0 ? unread + " unread" : "No unread notifications"

    // ---- panel ------------------------------------------------------------------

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
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: m => m.button === Qt.MiddleButton ? root.setDnd(!root.dnd) : (root.expanded = !root.expanded)

        Pill {
            id: pill
            anchors.centerIn: parent
            vertical: root.vertical
            thickness: root.slot + 8
            padding: 4
            color: compact.containsMouse || root.expanded ? M3.containerHigh : M3.container
            Behavior on color { ColorAnimation { duration: M3.durFast } }

            Item {
                width: root.slot
                height: root.slot
                MIcon {
                    anchors.centerIn: parent
                    name: root.dnd ? "notifications_off" : root.unread > 0 ? "notifications_active" : "notifications_none"
                    size: root.slot * 0.64
                    color: root.dnd ? M3.textOnSurfaceVariant : M3.textOnSurface
                }
                // Unread badge, M3's small (dot) or large (count) form.
                Rectangle {
                    visible: root.unread > 0 && !root.dnd
                    readonly property bool asDot: !root.cfg.showCount
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.rightMargin: asDot ? 3 : -2
                    anchors.topMargin: asDot ? 3 : -1
                    height: asDot ? 7 : Math.round(root.slot * 0.5)
                    width: asDot ? 7 : Math.max(height, count.implicitWidth + 6)
                    radius: height / 2
                    color: M3.error
                    Text {
                        id: count
                        visible: !parent.asDot
                        anchors.centerIn: parent
                        text: root.unread > 99 ? "99+" : root.unread
                        color: M3.errorContainer
                        font.pixelSize: Math.round(root.slot * 0.34)
                        font.weight: Font.Bold
                    }
                }
            }
        }
    }

    // ---- popup: history and Do Not Disturb ------------------------------------------

    fullRepresentation: Item {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 22
        Layout.preferredHeight: Kirigami.Units.gridUnit * 26
        Layout.minimumWidth: Kirigami.Units.gridUnit * 16
        Layout.minimumHeight: Kirigami.Units.gridUnit * 12

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: "Notifications"
                    color: M3.textOnSurface
                    font.pointSize: root.pt * 1.7
                    font.weight: Font.DemiBold
                }
                IconButton {
                    size: 32
                    icon: "settings"
                    tooltip: "Notification settings"
                    onClicked: { const o = settingsOpener.get(); if (o) o.open("kcm_notifications"); }
                }
                IconButton {
                    size: 32
                    icon: "clear_all"
                    tooltip: "Clear history"
                    enabled: root.clearable
                    opacity: enabled ? 1 : 0.4
                    onClicked: { for (const m of [jobs, history]) m.clear(NotificationManager.Notifications.ClearExpired); }
                }
            }

            // Do Not Disturb, as an M3 list item with a switch.
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: dndRow.implicitHeight + 16
                radius: height / 2
                color: root.dnd ? M3.primaryContainer : M3.container
                Behavior on color { ColorAnimation { duration: M3.durFast } }
                RowLayout {
                    id: dndRow
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 8
                    spacing: 10
                    MIcon {
                        name: root.dnd ? "do_not_disturb_on" : "notifications_none"
                        size: 20
                        color: root.dnd ? M3.textOnPrimaryContainer : M3.textOnSurface
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            text: "Do Not Disturb"
                            color: root.dnd ? M3.textOnPrimaryContainer : M3.textOnSurface
                            font.pointSize: root.pt * 1.08
                            font.weight: Font.Medium
                        }
                        Text {
                            visible: root.dnd
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: settings.notificationsInhibitedByApplication
                                ? "Asked for by " + (settings.notificationInhibitionApplications || []).join(", ")
                                : "Popups are hidden until you turn it off"
                            color: root.dnd ? M3.textOnPrimaryContainer : M3.textOnSurfaceVariant
                            opacity: 0.8
                            font.pointSize: root.pt * 0.92
                        }
                    }
                    M3Switch {
                        checked: root.dnd
                        onToggled: on => root.setDnd(on)
                    }
                }
            }

            ListView {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.topMargin: Kirigami.Units.smallSpacing
                clip: true
                spacing: 4
                model: rows
                // A slim thumb with no track (the style's track drew a line down
                // the popup's edge) and the desktop's wheel and touchpad feel.
                QQC2.ScrollBar.vertical: ScrollThumb {}
                WheelScroll { view: list }
                add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: M3.durFast } }
                remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: M3.durFast } }
                displaced: Transition { NumberAnimation { properties: "y"; duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatial } }

                // Grouped by app, as Plasma's own list is: each app with more than
                // one notification gets a heading row (the model's group row),
                // and only its newest two show until the heading is expanded.
                // Transfers have a card of their own above the history.
                delegate: DelegateChooser {
                    role: "kind"
                    DelegateChoice {
                        roleValue: "group"
                        delegate: Item {
                            id: group
                            required property string key
                            required property int rev
                            // Read through `rev`, which a refresh bumps when this row changes.
                            readonly property var model: { rev; return root.info[key] || {}; }
                            readonly property bool expanded: model.expanded === true
                            readonly property int hiddenCount: (model.childCount || 0) - (model.shownCount || 0)
                            width: ListView.view.width - 8
                            // A little air above the heading, the same for every heading:
                            // a row's size must never follow its index (see CLAUDE.md).
                            implicitHeight: 34
                            HoverHandler { id: groupHover }
                            RowLayout {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 28
                                anchors.leftMargin: 10
                                spacing: 8
                                Kirigami.Icon {
                                    Layout.preferredWidth: 16
                                    Layout.preferredHeight: 16
                                    source: group.model.applicationIconName || "preferences-desktop-notification-bell"
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: (group.model.applicationName || "") + "  ·  " + (group.model.childCount || 0)
                                    color: M3.textOnSurfaceVariant
                                    font.pointSize: root.pt * 0.85
                                    font.weight: Font.DemiBold
                                }
                                PopupButton {
                                    visible: group.expanded || group.hiddenCount > 0
                                    size: 24
                                    text: group.expanded ? "Show fewer" : group.hiddenCount + " more"
                                    onClicked: {
                                        const e = root.liveRow(group.key);
                                        if (e) e.model.setData(e.index, !group.expanded, NotificationManager.Notifications.IsGroupExpandedRole);
                                    }
                                }
                                IconButton {
                                    size: 22
                                    icon: "clear_all"
                                    tooltip: "Clear all from " + (group.model.applicationName || "this app")
                                    opacity: groupHover.hovered ? 1 : 0
                                    enabled: groupHover.hovered
                                    Behavior on opacity { NumberAnimation { duration: M3.durFast } }
                                    // Closing the group row closes every notification in it.
                                    onClicked: { const e = root.liveRow(group.key); if (e) e.model.close(e.index); }
                                }
                            }
                        }
                    }
                    // A transfer (Dolphin's copies, downloads): a bar and how far
                    // it has got while it runs, then how it ended.
                    DelegateChoice {
                        roleValue: "job"
                        delegate: Rectangle {
                            id: job
                            required property string key
                            required property int rev
                            readonly property var model: { rev; return root.info[key] || {}; }
                            readonly property bool running: model.jobState !== NotificationManager.Notifications.JobStateStopped
                            readonly property bool paused: model.jobState === NotificationManager.Notifications.JobStateSuspended
                            // A transfer that names what it made opens it, as in Plasma's list.
                            readonly property var urls: model.urls || []
                            width: ListView.view.width - 8
                            implicitHeight: jobBody.height + 16
                            radius: 12
                            // Only once it has finished: mid-copy the file is half written.
                            readonly property bool opens: !running && urls.length > 0
                            color: jobHover.hovered && opens ? M3.containerHigh : M3.container
                            Behavior on color { ColorAnimation { duration: M3.durFast } }

                            HoverHandler { id: jobHover; cursorShape: job.opens ? Qt.PointingHandCursor : Qt.ArrowCursor }
                            TapHandler {
                                enabled: job.opens
                                onTapped: { Qt.openUrlExternally(job.urls[0]); root.expanded = false; }
                            }
                            Kirigami.Icon {
                                id: jobIcon
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.leftMargin: 10
                                anchors.topMargin: 10
                                width: 24
                                height: 24
                                source: job.model.iconName || job.model.applicationIconName || "preferences-desktop-notification-bell"
                            }
                            // Positioners, not Layouts, down the card (see CLAUDE.md).
                            Column {
                                id: jobBody
                                anchors.left: jobIcon.right
                                anchors.leftMargin: 8
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.top: parent.top
                                anchors.topMargin: 8
                                CardHeader {
                                    width: parent.width
                                    title: job.model.applicationName || ""
                                    unread: (job.model.updated || job.model.created) > root.seenBefore && job.model.read !== true
                                    when: root.ago(job.model.updated || job.model.created)
                                    hovered: jobHover.hovered
                                    // A running transfer is cancelled, not just hidden.
                                    readonly property bool cancels: job.running && job.model.killable === true
                                    closeTip: cancels ? "Cancel" : "Remove"
                                    onClose: {
                                        const e = root.liveRow(job.key);
                                        if (!e) return;
                                        if (cancels) e.model.killJob(e.index); else e.model.close(e.index);
                                    }
                                }
                                Text {
                                    visible: text !== ""
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: job.model.summary || ""
                                    color: M3.textOnSurface
                                    font.pointSize: root.pt
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    width: parent.width
                                    visible: text !== ""
                                    // Says how it ended when the app gave no text. Error 1
                                    // is KJob's "killed", which is what Cancel does.
                                    text: root.plain(job.model.body)
                                          || (job.running ? "" : job.model.jobError === 1 ? "Cancelled"
                                              : job.model.jobError ? "Failed" : "Finished")
                                    color: M3.textOnSurfaceVariant
                                    font.pointSize: root.pt * 0.92
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                                Item {
                                    visible: job.running
                                    width: parent.width
                                    height: 14
                                    LinearProgress {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        value: (job.model.percentage || 0) / 100
                                    }
                                }
                                RowLayout {
                                    visible: job.running
                                    width: parent.width
                                    spacing: 6
                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: (job.paused ? "Paused · " : "") + (job.model.percentage || 0) + " %"
                                        color: M3.textOnSurfaceVariant
                                        font.pointSize: root.pt * 0.85
                                    }
                                    PopupButton {
                                        visible: job.model.suspendable === true
                                        size: 24
                                        tone: "tonal"
                                        text: job.paused ? "Resume" : "Pause"
                                        onClicked: {
                                            const e = root.liveRow(job.key);
                                            if (!e) return;
                                            if (job.paused) e.model.resumeJob(e.index); else e.model.suspendJob(e.index);
                                        }
                                    }
                                }
                            }
                        }
                    }
                    DelegateChoice {
                        roleValue: "note"
                        delegate: Rectangle {
                            id: note
                            required property string key
                            required property int rev
                            readonly property var model: { rev; return root.info[key] || {}; }
                            width: ListView.view.width - 8
                            implicitHeight: Math.max(body.height + 16, noteIcon.visible ? 44 : 0)
                            radius: 12
                            // A card only answers a click when the app gave it something to
                            // do (Spectacle's "copied to clipboard" gives nothing), or it
                            // carries a file, which opens as in Plasma's own list.
                            readonly property var urls: model.urls || []
                            // Under a heading the title moves up to the app name's line.
                            readonly property bool titleUp: model.isInGroup === true && !!model.summary
                            readonly property bool clickable: model.hasDefaultAction === true || urls.length > 0
                            color: hover.hovered && clickable ? M3.containerHigh : M3.container
                            Behavior on color { ColorAnimation { duration: M3.durFast } }

                            HoverHandler { id: hover; cursorShape: note.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor }
                            TapHandler {
                                enabled: note.clickable
                                onTapped: {
                                    if (note.model.hasDefaultAction === true) note.invoke("");
                                    else { Qt.openUrlExternally(note.urls[0]); root.expanded = false; }
                                }
                            }
                            // Run the default action ("") or a named one. As in Plasma's own
                            // list, a notification that has been acted on goes (unless the
                            // app keeps it resident) and the popup closes, since the app
                            // usually comes forward. The live row is looked up again each
                            // time, as the copy can be a moment behind it.
                            function invoke(name) {
                                const k = key;
                                const keep = model.resident === true;
                                let e = root.liveRow(k);
                                if (!e) return;
                                if (name === "") e.model.invokeDefaultAction(e.index);
                                else e.model.invokeAction(e.index, name);
                                root.expanded = false;
                                if (keep) return;
                                e = root.liveRow(k);
                                if (e) e.model.close(e.index);
                            }

                            Kirigami.Icon {
                                id: noteIcon
                                // Under a heading the app's icon is already there;
                                // keep only a notification's own picture or icon.
                                visible: !note.model.isInGroup || !!note.model.image
                                         || (!!note.model.iconName && note.model.iconName !== note.model.applicationIconName)
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.leftMargin: 10
                                anchors.topMargin: 10
                                width: 24
                                height: 24
                                source: note.model.image || note.model.iconName || note.model.applicationIconName || "preferences-desktop-notification-bell"
                            }
                            // Positioners, not Layouts, down the card: the buttons wrap
                            // as it narrows (see CLAUDE.md).
                            Column {
                                id: body
                                anchors.left: noteIcon.visible ? noteIcon.right : parent.left
                                anchors.leftMargin: noteIcon.visible ? 8 : 10
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.top: parent.top
                                anchors.topMargin: 8
                                spacing: 0
                                // Under a heading the app's name is already there, so the
                                // title takes its line; without a title the name stays.
                                CardHeader {
                                    width: parent.width
                                    title: note.titleUp ? note.model.summary : note.model.applicationName || ""
                                    strong: note.titleUp
                                    unread: (note.model.updated || note.model.created) > root.seenBefore && note.model.read !== true
                                    when: root.ago(note.model.updated || note.model.created)
                                    hovered: hover.hovered
                                    onClose: { const e = root.liveRow(note.key); if (e) e.model.close(e.index); }
                                }
                                Text {
                                    visible: !note.titleUp && text !== ""
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: note.model.summary || ""
                                    color: M3.textOnSurface
                                    font.pointSize: root.pt
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    width: parent.width
                                    visible: text !== ""
                                    // Bodies may carry markup; show them as plain text.
                                    text: root.plain(note.model.body)
                                    color: M3.textOnSurfaceVariant
                                    font.pointSize: root.pt * 0.92
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                                // The app's own buttons ("Reply", "Mark as read"…), as
                                // Plasma's notifications show them.
                                Flow {
                                    width: parent.width
                                    topPadding: 6
                                    visible: actions.count > 0
                                    spacing: 6
                                    Repeater {
                                        id: actions
                                        model: note.model.actionNames || []
                                        // A MouseArea button: it takes the click for itself,
                                        // where a TapHandler here also fired the card's own.
                                        PopupButton {
                                            required property string modelData
                                            required property int index
                                            size: 28
                                            tone: "tonal"
                                            text: (note.model.actionLabels || [])[index] || modelData
                                            onClicked: note.invoke(modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Empty state.
                ColumnLayout {
                    anchors.centerIn: parent
                    visible: list.count === 0
                    spacing: 6
                    MIcon {
                        Layout.alignment: Qt.AlignHCenter
                        name: "notifications_none"
                        size: 48
                        color: M3.textOnSurfaceVariant
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "No notifications"
                        color: M3.textOnSurfaceVariant
                        font.pointSize: root.pt * 1.08
                    }
                }
            }
        }
    }
}
