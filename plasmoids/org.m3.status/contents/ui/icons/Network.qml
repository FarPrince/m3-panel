// Network: Wi-Fi strength, ethernet or mobile data, from Plasma's own network
// applet backend. Breeze icon names are mapped to Material glyphs.
import QtQuick
import org.kde.plasma.networkmanagement as PlasmaNM
import "../common"

IconButton {
    id: net
    property var host
    readonly property bool shown: glyph !== ""

    PlasmaNM.NetworkStatus { id: status }
    PlasmaNM.ConnectionIcon { id: connection }

    readonly property string breeze: connection.connectionIcon || ""
    // Plasma adds "-locked" to the icon's name while a VPN (WireGuard
    // included) that NetworkManager runs is up.
    readonly property bool vpn: /-locked$/.test(breeze)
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
    tooltip: vpn ? "Network, VPN on" : "Network"
    subText: String(status.activeConnections || "").replace(/<[^>]*>/g, "")
    // The VPN's lock, in the corner of the icon.
    MIcon {
        visible: net.vpn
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
    onClicked: host.openPopup("network", "kcm_networkmanagement")
}
