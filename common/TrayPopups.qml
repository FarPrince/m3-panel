// Opens the popup of one of KDE's own System Tray widgets (volume, network,
// battery, Bluetooth, media player), even when it is hidden in the tray.
//
// Plasma has no API for one widget to open another's popup. What it does have
// is each widget's global shortcut: plasmashell registers "activate widget <id>"
// in kglobalaccel for widgets that have one, and invoking that action opens the
// widget (a hidden tray widget opens in the tray's popup). So this finds the
// tray widget's id in Plasma's layout file (read only), checks the action has
// keys, and invokes it. Without a shortcut it runs the fallback instead.
import QtQuick
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.workspace.dbus as DBus
import org.kde.kcmutils as KCMUtils

QtObject {
    id: tray

    readonly property var plugins: ({
        network: "org.kde.plasma.networkmanagement",
        volume: "org.kde.plasma.volume",
        battery: "org.kde.plasma.battery",
        bluetooth: "org.kde.plasma.bluetooth",
        media: "org.kde.plasma.mediacontroller",
        kdeconnect: "org.kde.kdeconnect",
        notifications: "org.kde.plasma.notifications"
    })

    // Prints "<plugin> <id>" for every widget inside a System Tray. Plain POSIX
    // awk: Debian and Ubuntu ship mawk, which has no three-argument match().
    readonly property string listCommand: "awk '/^\\[Containments\\]\\[[0-9]+\\]\\[Applets\\]\\[[0-9]+\\]\\[Applets\\]\\[[0-9]+\\]$/ { n = split($0, part, \"[\"); id = part[n] + 0; next } "
        + "/^\\[/ { id = \"\" } id != \"\" && /^plugin=/ { print substr($0, 8), id }' "
        + "\"${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc\""

    property var pending: null
    property int runs: 0

    property P5Support.DataSource exec: P5Support.DataSource {
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            const req = tray.pending;
            tray.pending = null;
            if (!req) return;
            const ids = {};
            for (const line of String(data.stdout || "").split("\n")) {
                const parts = line.trim().split(" ");
                if (parts.length === 2) ids[parts[0]] = parts[1];
            }
            const id = ids[tray.plugins[req.key]];
            if (id) tray.invoke("activate widget " + id, req.fallback);
            else tray.fallback(req.fallback);
        }
    }

    function open(key, fallbackKcm) {
        pending = { key: key, fallback: fallbackKcm };
        // The engine ignores a command it is already running, hence the suffix.
        exec.connectSource(listCommand + " #" + (++runs));
    }

    function invoke(action, fallbackKcm) {
        const keys = DBus.SessionBus.asyncCall({
            service: "org.kde.kglobalaccel", path: "/kglobalaccel", iface: "org.kde.KGlobalAccel",
            member: "shortcutKeys", arguments: [["plasmashell", action, "", ""]], signature: "(as)"
        });
        keys.finished.connect(() => {
            const list = keys.isError ? [] : keys.value || [];
            if (list.length === 0) { tray.fallback(fallbackKcm); return; }
            DBus.SessionBus.asyncCall({
                service: "org.kde.kglobalaccel", path: "/component/plasmashell", iface: "org.kde.kglobalaccel.Component",
                member: "invokeShortcut", arguments: [action], signature: "(s)"
            });
        });
    }

    // The fallback is a settings module name, or a function to call instead.
    function fallback(f) {
        if (typeof f === "function") f();
        else if (f) KCMUtils.KCMLauncher.openSystemSettings(f);
    }
}
