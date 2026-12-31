// Network: Wi-Fi strength, ethernet or mobile data, from Plasma's own network
// applet backend. Breeze icon names are mapped to Material glyphs.
import QtQuick
import org.kde.plasma.networkmanagement as PlasmaNM
import "../common"

IconButton {
    id: net
    inkFit: true
    slotIcon: "signal_wifi_4_bar"
    property var host
    readonly property bool shown: glyph !== ""

    PlasmaNM.NetworkStatus { id: status }
    PlasmaNM.ConnectionIcon { id: connection }

    readonly property string breeze: connection.connectionIcon || ""
    // Plasma adds "-locked" to the icon's name while a VPN (WireGuard
    // included) that NetworkManager runs is up.
    readonly property bool vpn: /-locked$/.test(breeze)
    // What NetworkManager's connectivity check found: 2 is a login page (a
    // hotel's Wi-Fi, say), 3 a network that leads nowhere. Read here, not from
    // the icon's name, where a VPN's "-locked" takes the place of "-limited".
    // Without the check (some distributions leave it out) it is never either.
    readonly property int connectivity: status.connectivity
    readonly property bool signIn: connectivity === 2
    readonly property bool offline: signIn || connectivity === 3
    readonly property string loginPage: /^https?:\/\//.test(String(status.networkCheckUrl || "")) ? String(status.networkCheckUrl) : ""
    readonly property string glyph: {
        const n = breeze;
        if (!n) return "";
        if (n.indexOf("airplane") >= 0 || n.indexOf("flightmode") >= 0) return "airplanemode_active";
        if (n.indexOf("wired") >= 0) return n.indexOf("disconnected") >= 0 || n.indexOf("offline") >= 0 ? "public_off" : "lan";
        if (n.indexOf("mobile") >= 0 || n.indexOf("modem") >= 0) return "signal_cellular_alt";
        if (n.indexOf("wireless") >= 0) {
            if (n.indexOf("disconnected") >= 0 || n.indexOf("off") >= 0) return "wifi_off";
            const words = { none: 0, weak: 1, ok: 2, good: 3, excellent: 4 };
            let bars = -1;
            for (const w in words) if (n.indexOf(w) >= 0) bars = words[w];
            const pct = /-(\d+)/.exec(n);
            if (bars < 0 && pct) bars = Math.round(parseInt(pct[1]) / 25);
            return ["signal_wifi_0_bar", "network_wifi_1_bar", "network_wifi_2_bar", "network_wifi_3_bar", "signal_wifi_4_bar"][Math.max(0, Math.min(4, bars < 0 ? 4 : bars))];
        }
        if (n.indexOf("limited") >= 0) return "wifi_find";
        // "network-unavailable": NetworkManager is off, or no device is usable.
        if (n.indexOf("disconnected") >= 0 || n.indexOf("offline") >= 0 || n.indexOf("unavailable") >= 0) return "public_off";
        return "lan";
    }

    icon: glyph
    tooltip: (signIn ? "Network, sign-in needed" : offline ? "Network, no internet" : "Network") + (vpn ? ", VPN on" : "")
    subText: String(status.activeConnections || "").replace(/<[^>]*>/g, "")
        + (signIn && loginPage ? "\nClick to open the network's sign-in page, middle-click for networks" : "")
    // In the corner of the icon: a warning when there is no internet, or else
    // the VPN's lock.
    MIcon {
        visible: net.offline
        x: Math.round(net.size * 0.6)
        y: Math.round(net.size * 0.54)
        name: "error"
        size: net.size * 0.4
        color: M3.error
    }
    MIcon {
        visible: net.vpn && !net.offline
        x: Math.round(net.size * 0.62)
        y: Math.round(net.size * 0.56)
        name: "lock"
        size: net.size * 0.36
        color: M3.primary
    }
    opacity: connection.connecting ? 0.55 : 1
    SequentialAnimation on opacity {
        running: connection.connecting
        loops: Animation.Infinite
        NumberAnimation { to: 0.4; duration: 600 }
        NumberAnimation { to: 1; duration: 600 }
    }
    // Any plain web page leads to the sign-in page; this is the one
    // NetworkManager itself checks with, as KDE's own notification opens.
    onClicked: m => {
        if (signIn && loginPage && m.button !== Qt.MiddleButton) Qt.openUrlExternally(loginPage);
        else host.openPopup("network", "kcm_networkmanagement");
    }
}
