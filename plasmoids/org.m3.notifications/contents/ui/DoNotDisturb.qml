// Whether Do Not Disturb is on, its switch, and a way to turn it on until a
// set time. The first two go through KDE's own Notifications widget: the state
// is the notification server's "Inhibited" property on D-Bus (it announces
// changes), and the switch is that widget's "toggle do not disturb" global
// action, what a middle-click on its own bell does. The time is a QuietHold.
// No notification list is involved. Behind a Loader, so a missing module only
// costs this.
import QtQuick
import org.kde.plasma.workspace.dbus as DBus
import "common"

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

    // ---- until a set time ---------------------------------------------------------
    //
    // `until` is when it ends (ms since epoch), or 0 without a time. It isn't
    // saved: the hold behind it goes when Plasma restarts, and the bell comes
    // back switched off rather than quiet without anyone knowing.
    property real until: 0
    property QuietHold hold: QuietHold {
        reason: "Do Not Disturb for a while, from the M3 panel"
        active: dnd.until > 0
        onFailed: dnd.until = 0
    }
    // Already on without a time (or by an app's wish): that is switched off
    // first, or it would stay on after the time is up.
    property real next: 0
    property real askedAt: 0
    function quietUntil(time) {
        if (!on || until > 0) { until = time; return; }
        next = time;
        askedAt = Date.now();
        toggle();
    }
    // Switched off, here or in KDE's widget: the time goes with it.
    onOnChanged: {
        if (on) return;
        until = next > 0 && Date.now() - askedAt < 3000 ? next : 0;
        next = 0;
    }
    // Against the clock rather than one long timer, which would stop during a
    // suspend.
    property Timer watch: Timer {
        interval: 10000
        repeat: true
        running: dnd.until > 0
        onTriggered: if (Date.now() >= dnd.until) dnd.until = 0
    }
}
