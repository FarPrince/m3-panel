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

    // The list shows a copy of the history, not the history itself. Plasma's
    // model is a chain of proxies, and a list view watching it directly
    // renumbered its rows in the middle of that chain announcing a new
    // notification; that is where plasmashell kept crashing (inside Qt's
    // delegate model, whatever the rows' own code did). The copy is refreshed
    // a moment after the history changes, from the event loop, so the view
    // only ever sees changes this widget makes itself.
    //
    // `rows` holds just a key per row (plus `rev`, which tells delegates to
    // re-read); everything else is in `info`, keyed the same, because a
    // ListModel turns arrays into nested models and can't hold images.
    ListModel { id: rows }
    property var info: ({})
    property int rev: 0
    Timer { id: syncLater; interval: 30; onTriggered: root.sync() }
    Connections {
        target: history
        function onRowsInserted() { syncLater.restart(); }
        function onRowsRemoved() { syncLater.restart(); }
        function onRowsMoved() { syncLater.restart(); }
        function onDataChanged() { syncLater.restart(); }
        function onModelReset() { syncLater.restart(); }
        function onLayoutChanged() { syncLater.restart(); }
    }
    Component.onCompleted: sync()

    function roleOf(r, role) { return history.data(history.index(r, 0), role); }
    function keyOf(r) {
        const N = NotificationManager.Notifications;
        if (roleOf(r, N.IsGroupRole) === true)
            return "g:" + (roleOf(r, N.DesktopEntryRole) || roleOf(r, N.ApplicationNameRole) || "");
        return "n:" + roleOf(r, N.IdRole);
    }
    // The history row a key is on now, or -1 if it has gone.
    function rowOf(key) {
        for (let r = 0; r < history.count; ++r) if (keyOf(r) === key) return r;
        return -1;
    }
    function liveIndex(key) {
        const r = rowOf(key);
        return r < 0 ? null : history.index(r, 0);
    }

    function sync() {
        const N = NotificationManager.Notifications;
        const fresh = [];
        const map = {};
        for (let r = 0; r < history.count; ++r) {
            const g = roleOf(r, N.IsGroupRole) === true;
            const key = keyOf(r);
            if (map[key]) continue; // never show a key twice
            map[key] = {
                isGroup: g,
                isInGroup: roleOf(r, N.IsInGroupRole) === true,
                expanded: roleOf(r, N.IsGroupExpandedRole) === true,
                childCount: roleOf(r, N.GroupChildrenCountRole) || 0,
                shownCount: roleOf(r, N.ExpandedGroupChildrenCountRole) || 0,
                applicationName: roleOf(r, N.ApplicationNameRole) || "",
                applicationIconName: roleOf(r, N.ApplicationIconNameRole) || "",
                summary: roleOf(r, N.SummaryRole) || "",
                body: roleOf(r, N.BodyRole) || "",
                image: g ? undefined : roleOf(r, N.ImageRole),
                iconName: roleOf(r, N.IconNameRole) || "",
                created: roleOf(r, N.CreatedRole),
                updated: roleOf(r, N.UpdatedRole),
                read: roleOf(r, N.ReadRole) === true,
                urls: roleOf(r, N.UrlsRole) || [],
                hasDefaultAction: roleOf(r, N.HasDefaultActionRole) === true,
                actionNames: roleOf(r, N.ActionNamesRole) || [],
                actionLabels: roleOf(r, N.ActionLabelsRole) || [],
                resident: roleOf(r, N.ResidentRole) === true,
            };
            fresh.push(key);
        }
        // The history's row limit counts headings too, so the cut can leave a
        // heading with nothing under it; such a heading never makes the copy.
        const keys = fresh.filter((k, i) => !map[k].isGroup || (i + 1 < fresh.length && map[fresh[i + 1]].isInGroup));

        info = map;
        rev++;
        // Bring `rows` in line key by key, so only rows that really come or
        // go animate, and the scroll position stays put.
        const wanted = new Set(keys);
        for (let i = rows.count - 1; i >= 0; --i) if (!wanted.has(rows.get(i).key)) rows.remove(i);
        for (let i = 0; i < keys.length; ++i) {
            const k = keys[i];
            if (i < rows.count && rows.get(i).key === k) { rows.setProperty(i, "rev", rev); continue; }
            let j = -1;
            for (let m = i + 1; m < rows.count; ++m) if (rows.get(m).key === k) { j = m; break; }
            if (j >= 0) { rows.move(j, i, 1); rows.setProperty(i, "rev", rev); }
            else rows.insert(i, { key: k, isGroup: map[k].isGroup, rev: rev });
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
                    enabled: history.count > 0
                    opacity: enabled ? 1 : 0.4
                    onClicked: history.clear(NotificationManager.Notifications.ClearExpired)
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
                delegate: DelegateChooser {
                    role: "isGroup"
                    DelegateChoice {
                        roleValue: true
                        delegate: Item {
                            id: group
                            required property string key
                            required property int rev
                            required property int index
                            // Read through `rev`, which changes on every refresh.
                            readonly property var model: { rev; return root.info[key] || {}; }
                            readonly property bool expanded: model.expanded === true
                            readonly property int hiddenCount: (model.childCount || 0) - (model.shownCount || 0)
                            width: ListView.view.width - 8
                            // A little air above every heading but the first.
                            implicitHeight: 28 + (index > 0 ? 6 : 0)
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
                                        const idx = root.liveIndex(group.key);
                                        if (idx) history.setData(idx, !group.expanded, NotificationManager.Notifications.IsGroupExpandedRole);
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
                                    onClicked: { const idx = root.liveIndex(group.key); if (idx) history.close(idx); }
                                }
                            }
                        }
                    }
                    DelegateChoice {
                        delegate: Rectangle {
                            id: note
                            required property string key
                            required property int rev
                            readonly property var model: { rev; return root.info[key] || {}; }
                            readonly property bool unreadItem: (model.updated || model.created) > root.seenBefore && model.read !== true
                            width: ListView.view.width - 8
                            implicitHeight: body.implicitHeight + 16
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
                            // usually comes forward.
                            // The history row is looked up again each time, as the copy
                            // can be a moment behind it.
                            function invoke(name) {
                                const k = key;
                                const keep = model.resident === true;
                                let idx = root.liveIndex(k);
                                if (!idx) return;
                                if (name === "") history.invokeDefaultAction(idx);
                                else history.invokeAction(idx, name);
                                root.expanded = false;
                                if (keep) return;
                                idx = root.liveIndex(k);
                                if (idx) history.close(idx);
                            }

                            RowLayout {
                                id: body
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 8
                                anchors.leftMargin: 10
                                spacing: 8

                                Kirigami.Icon {
                                    // Under a heading the app's icon is already there;
                                    // keep only a notification's own picture or icon.
                                    visible: !note.model.isInGroup || !!note.model.image
                                             || (!!note.model.iconName && note.model.iconName !== note.model.applicationIconName)
                                    Layout.alignment: Qt.AlignTop
                                    Layout.topMargin: 2
                                    Layout.preferredWidth: 24
                                    Layout.preferredHeight: 24
                                    source: note.model.image || note.model.iconName || note.model.applicationIconName || "preferences-desktop-notification-bell"
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        // Under a heading the app's name is already there, so
                                        // the title takes its line instead of leaving it blank.
                                        // Without a title the name stays, so the line is never empty.
                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: note.titleUp ? note.model.summary : note.model.applicationName || ""
                                            color: note.titleUp ? M3.textOnSurface : M3.textOnSurfaceVariant
                                            font.pointSize: note.titleUp ? root.pt : root.pt * 0.85
                                            font.weight: note.titleUp ? Font.DemiBold : Font.Medium
                                        }
                                        Rectangle {
                                            visible: note.unreadItem
                                            width: 6; height: 6; radius: 3
                                            color: M3.primary
                                        }
                                        // The close button takes the time's place on hover, so
                                        // the card keeps no empty column for it.
                                        Item {
                                            implicitWidth: Math.max(time.implicitWidth, closeBtn.width)
                                            implicitHeight: time.implicitHeight
                                            Text {
                                                id: time
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: root.ago(note.model.updated || note.model.created)
                                                color: M3.textOnSurfaceVariant
                                                font.pointSize: root.pt * 0.85
                                                opacity: hover.hovered ? 0 : 1
                                                Behavior on opacity { NumberAnimation { duration: M3.durFast } }
                                            }
                                            IconButton {
                                                id: closeBtn
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                size: 22
                                                icon: "close"
                                                opacity: hover.hovered ? 1 : 0
                                                enabled: hover.hovered
                                                Behavior on opacity { NumberAnimation { duration: M3.durFast } }
                                                tooltip: "Remove"
                                                onClicked: { const idx = root.liveIndex(note.key); if (idx) history.close(idx); }
                                            }
                                        }
                                    }
                                    Text {
                                        visible: !note.titleUp && text !== ""
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: note.model.summary || ""
                                        color: M3.textOnSurface
                                        font.pointSize: root.pt
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        Layout.fillWidth: true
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
                                        Layout.fillWidth: true
                                        Layout.topMargin: 6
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
