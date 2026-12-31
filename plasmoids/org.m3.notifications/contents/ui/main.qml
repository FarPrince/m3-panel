// M3 Expressive notifications button for a Plasma panel: a bell in the same
// pill as the other widgets that opens KDE's own Notifications widget, with its
// history, jobs and Do Not Disturb. This widget keeps no list of its own; the
// bell only shows how many notifications are unread.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import "common"

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    preferredRepresentation: fullRepresentation
    // Plasma only draws a widget's own tooltip around its compact form, which
    // this widget doesn't use, so the button shows its own.
    toolTipMainText: ""
    toolTipSubText: ""

    // Do Not Disturb: the bell is crossed out while it's on, and a middle-click
    // switches it.
    Loader { id: dnd; source: "DoNotDisturb.qml" }
    readonly property bool quiet: dnd.item !== null && dnd.item.on
    // When it ends, as text, or "" with no time set.
    readonly property string quietUntil: {
        if (!quiet || dnd.item.until <= 0) return "";
        const end = new Date(dnd.item.until);
        return M3.timeText(end) + (end.getDate() !== new Date().getDate() ? " tomorrow" : "");
    }
    // The same evening and morning hours as KDE's own menu.
    readonly property int eveningHour: 20
    readonly property int morningHour: 6
    function at(day, hour) {
        const d = new Date();
        return new Date(d.getFullYear(), d.getMonth(), d.getDate() + day, hour).getTime();
    }
    // On the widget's right-click menu. "Until this evening" goes once the
    // evening is here, so the hour is read as the menu opens.
    property int hour: new Date().getHours()
    Connections { target: Plasmoid; function onContextualActionsAboutToShow() { root.hour = new Date().getHours(); } }
    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: "Do Not Disturb for 1 hour"; icon.name: "notifications-disabled"
            visible: dnd.item !== null
            onTriggered: dnd.item.quietUntil(Date.now() + 3600000)
        },
        PlasmaCore.Action {
            text: "Do Not Disturb until this evening"; icon.name: "notifications-disabled"
            visible: dnd.item !== null && root.hour < root.eveningHour
            onTriggered: dnd.item.quietUntil(root.at(0, root.eveningHour))
        },
        PlasmaCore.Action {
            text: "Do Not Disturb until tomorrow"; icon.name: "notifications-disabled"
            visible: dnd.item !== null
            onTriggered: dnd.item.quietUntil(root.at(1, root.morningHour))
        },
        PlasmaCore.Action {
            text: "Turn off Do Not Disturb"; icon.name: "notifications"
            visible: root.quiet
            onTriggered: dnd.item.toggle()
        }
    ]

    // A count only, never a list: see UnreadCount.qml. A bad module costs the
    // number, not the bell.
    Loader {
        id: counter
        active: Plasmoid.configuration.showUnread
        source: Qt.resolvedUrl("UnreadCount.qml")
    }
    readonly property int unread: counter.item ? counter.item.count : 0

    // KDE's widget can only be opened from here through its keyboard shortcut,
    // which Plasma only registers once it has keys. Without one the tooltip
    // says how to set it, for a few seconds after the click.
    property bool hint: false
    Timer { id: hintTimer; interval: 8000; onTriggered: root.hint = false }

    readonly property real thickness: Plasmoid.formFactor === PlasmaCore.Types.Planar
        ? Kirigami.Units.gridUnit * 2.2 : vertical ? width : height
    readonly property real slot: M3.slot(thickness)

    // KDE's widget lives in the System Tray, usually hidden. TrayPopups opens
    // it through its global shortcut (see common/TrayPopups.qml) and, when it
    // has none, opens System Settings' Notifications page instead. It loads on
    // first click, so a missing KDE module only costs the click.
    Lazy { id: trayPopups; source: Qt.resolvedUrl("common/TrayPopups.qml") }
    function openNotifications() {
        const t = trayPopups.get();
        if (t) t.open("notifications", () => {
            root.hint = true;
            hintTimer.restart();
            t.fallback("kcm_notifications");
        });
    }

    fullRepresentation: Item {
        implicitWidth: pill.implicitWidth
        implicitHeight: pill.implicitHeight
        Layout.preferredWidth: root.vertical ? -1 : pill.implicitWidth
        Layout.preferredHeight: root.vertical ? pill.implicitHeight : -1
        Layout.minimumWidth: root.vertical ? -1 : Layout.preferredWidth
        Layout.minimumHeight: root.vertical ? Layout.preferredHeight : -1

        Pill {
            id: pill
            anchors.centerIn: parent
            vertical: root.vertical
            thickness: root.slot + 8
            padding: 4
            IconButton {
                size: root.slot
                icon: root.quiet ? "notifications_off" : "notifications"
                iconColor: checked ? M3.textOnPrimary : root.quiet ? M3.textOnSurfaceVariant : M3.textOnSurface
                checked: root.unread > 0
                label: root.unread > 0 ? String(root.unread) : ""
                tooltip: root.quiet ? "Do Not Disturb is on" + (root.quietUntil ? " until " + root.quietUntil : "") : "Notifications"
                subText: root.hint ? "Set a shortcut for KDE's widget: right-click it in the System Tray, Configure, Keyboard Shortcuts"
                    : (root.unread > 0 ? root.unread + (root.unread === 1 ? " unread notification" : " unread notifications") : "Open the notification history")
                    + (dnd.item ? "\nMiddle-click to turn Do Not Disturb " + (root.quiet ? "off" : "on, right-click to set a time") : "")
                onClicked: m => {
                    if (m.button !== Qt.MiddleButton) root.openNotifications();
                    else if (dnd.item) dnd.item.toggle();
                }
            }
        }
    }
}
