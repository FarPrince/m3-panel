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
                model: history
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
                            required property var model
                            required property int index
                            readonly property bool expanded: model.isGroupExpanded === true
                            readonly property int hiddenCount: (model.groupChildrenCount || 0) - (model.expandedGroupChildrenCount || 0)
                            width: ListView.view.width - 8
                            // The history's row limit counts headings too, so the cut
                            // can leave a heading last with nothing under it; hide it.
                            // Checked after the model has settled, never as a binding:
                            // index and count change while the list is renumbering its
                            // rows for a new notification, and resizing a row then made
                            // the list lay out mid-update and crashed plasmashell. A new
                            // heading is often made inside that update too, so even its
                            // first check waits. The timer belongs to the row, so a row
                            // that goes before it fires never runs it. A row on its way
                            // out has index -1, which isn't the last row.
                            property bool orphan: false
                            Timer {
                                id: orphanCheck
                                interval: 0
                                onTriggered: group.orphan = group.index >= 0 && group.index === list.count - 1
                            }
                            onIndexChanged: orphanCheck.restart()
                            Connections {
                                target: list
                                function onCountChanged() { orphanCheck.restart(); }
                            }
                            Component.onCompleted: orphanCheck.restart()
                            visible: !orphan
                            // A little air above every heading but the first.
                            implicitHeight: orphan ? 0 : 28 + (index > 0 ? 6 : 0)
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
                                    text: (group.model.applicationName || "") + "  ·  " + (group.model.groupChildrenCount || 0)
                                    color: M3.textOnSurfaceVariant
                                    font.pointSize: root.pt * 0.85
                                    font.weight: Font.DemiBold
                                }
                                PopupButton {
                                    visible: group.expanded || group.hiddenCount > 0
                                    size: 24
                                    text: group.expanded ? "Show fewer" : group.hiddenCount + " more"
                                    onClicked: history.setData(history.index(group.index, 0), !group.expanded,
                                                               NotificationManager.Notifications.IsGroupExpandedRole)
                                }
                                IconButton {
                                    size: 22
                                    icon: "clear_all"
                                    tooltip: "Clear all from " + (group.model.applicationName || "this app")
                                    opacity: groupHover.hovered ? 1 : 0
                                    enabled: groupHover.hovered
                                    Behavior on opacity { NumberAnimation { duration: M3.durFast } }
                                    // Closing the group row closes every notification in it.
                                    onClicked: history.close(history.index(group.index, 0))
                                }
                            }
                        }
                    }
                    DelegateChoice {
                        delegate: Rectangle {
                            id: note
                            required property var model
                            required property int index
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
                            function invoke(name) {
                                const idx = history.index(index, 0);
                                if (name === "") history.invokeDefaultAction(idx);
                                else history.invokeAction(idx, name);
                                const keep = model.resident === true;
                                root.expanded = false;
                                // Last: closing removes this card, and this function with it.
                                if (!keep) history.close(idx);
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
                                                onClicked: history.close(history.index(note.index, 0))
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
