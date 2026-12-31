// Keeps Do Not Disturb on while `active`, by asking the notification server
// for it as an app may (a presentation does the same). KDE's widget lists it
// under Plasma, and switching Do Not Disturb off there ends it. Nothing is
// written to KDE's settings, and it goes when Plasma does, so a crash can
// never leave notifications silenced.
//
// Holds are counted by the server: with the clock's and the bell's both on,
// it stays quiet until the last one ends.
import QtQuick
import org.kde.plasma.workspace.dbus as DBus

QtObject {
    id: hold
    property string reason: "Do Not Disturb"
    property bool active: false
    signal failed()

    // The server's receipt for the request, handed back as it came: it is a
    // D-Bus uint32, which an `int` property would lose.
    property var cookie: null
    property bool asking: false
    property int tries: 0

    function call(member, args, signature) {
        return DBus.SessionBus.asyncCall({
            service: "org.freedesktop.Notifications", path: "/org/freedesktop/Notifications",
            iface: "org.freedesktop.Notifications", member: member, arguments: args, signature: signature
        });
    }
    function sync() {
        if (asking) return;                  // looks again when the answer comes
        if (active && cookie === null) {
            asking = true;
            const reply = call("Inhibit", ["org.kde.plasmashell", reason, {}], "(ssa{sv})");
            reply.finished.connect(() => {
                asking = false;
                if (!reply.isError) { cookie = reply.value; tries = 0; sync(); }
                // At login the server may still be starting.
                else if (active && ++tries < 6) again.restart();
                else { tries = 0; failed(); }
            });
        } else if (!active && cookie !== null) {
            const c = cookie;
            cookie = null;
            call("UnInhibit", [c], "(u)");
        }
    }
    onActiveChanged: { tries = 0; sync(); }
    property Timer again: Timer { interval: 5000; onTriggered: hold.sync() }
    Component.onDestruction: if (cookie !== null) call("UnInhibit", [cookie], "(u)")
}
