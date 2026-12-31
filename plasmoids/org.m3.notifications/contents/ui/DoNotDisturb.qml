// Whether Do Not Disturb is on, and its switch. Both go through KDE's own
// Notifications widget: the state is the notification server's "Inhibited"
// property on D-Bus (it announces changes), and the switch is that widget's
// "toggle do not disturb" global action, what a middle-click on its own bell
// does. No notification list is involved. Behind a Loader, so a missing module
// only costs this.
import QtQuick
import org.kde.plasma.workspace.dbus as DBus

QtObject {
    id: dnd
    readonly property bool on: server.properties.Inhibited === true

    property DBus.Properties server: DBus.Properties {
        busType: DBus.BusType.Session
        service: "org.freedesktop.Notifications"
        path: "/org/freedesktop/Notifications"
        iface: "org.freedesktop.Notifications"
    }
    // Registered by KDE's widget even with no keys set for it, unlike the
    // shortcut that opens a widget.
    function toggle() {
        DBus.SessionBus.asyncCall({
            service: "org.kde.kglobalaccel", path: "/component/plasmashell", iface: "org.kde.kglobalaccel.Component",
            member: "invokeShortcut", arguments: ["toggle do not disturb"], signature: "(s)"
        });
    }
}
