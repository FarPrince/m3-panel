// Bluetooth: hidden without an adapter, crossed out when off, and one icon
// per connected device (headphones, mouse...) when the setting is on.
import QtQuick
import org.kde.bluezqt as BluezQt
import "../common"

Grid {
    id: bt
    property var host
    property real size: 28
    readonly property var adapter: BluezQt.Manager.usableAdapter
    // A phone that KDE Connect already shows is left out here. The two go by
    // name; with just one phone on each side they are taken as the same phone
    // even so, as its KDE Connect name can be changed.
    readonly property var connected: {
        const all = Array.from(BluezQt.Manager.connectedDevices || []);
        const names = (host ? host.kdeConnectPhones : []).map(n => n.trim().toLowerCase());
        if (names.length === 0) return all;
        const phones = all.filter(d => glyphFor(d.icon) === "phone_android");
        if (names.length === 1 && phones.length === 1) return all.filter(d => d !== phones[0]);
        return all.filter(d => !(phones.indexOf(d) >= 0 && names.indexOf(String(d.name || "").trim().toLowerCase()) >= 0));
    }
    readonly property bool shown: BluezQt.Manager.adapters.length > 0
    rows: host && host.vertical ? -1 : 1
    columns: host && host.vertical ? 1 : -1
    spacing: 0

    function glyphFor(icon) {
        const n = String(icon || "");
        if (n.indexOf("headphone") >= 0 || n.indexOf("headset") >= 0) return "headphones";
        if (n.indexOf("mouse") >= 0) return "mouse";
        if (n.indexOf("keyboard") >= 0) return "keyboard";
        if (n.indexOf("gaming") >= 0 || n.indexOf("joystick") >= 0) return "gamepad";
        if (n.indexOf("phone") >= 0) return "phone_android";
        if (n.indexOf("watch") >= 0) return "watch";
        if (n.indexOf("audio") >= 0 || n.indexOf("speaker") >= 0) return "speaker";
        return "bluetooth_connected";
    }

    IconButton {
        inkFit: true
        slotIcon: "bluetooth_connected"
        size: bt.size
        visible: !bt.host.cfg.bluetoothDevices || bt.connected.length === 0
        icon: !bt.adapter || !bt.adapter.powered ? "bluetooth_disabled"
            : bt.connected.length > 0 ? "bluetooth_connected" : "bluetooth"
        iconColor: bt.adapter && bt.adapter.powered ? M3.textOnSurface : M3.textOnSurfaceVariant
        tooltip: "Bluetooth"
        subText: !bt.adapter || !bt.adapter.powered ? "Off"
            : bt.connected.length === 0 ? "No devices connected"
            : bt.connected.map(d => d.name).join(", ")
        onClicked: bt.host.openPopup("bluetooth", "kcm_bluetooth")
    }
    Repeater {
        model: bt.host.cfg.bluetoothDevices ? bt.connected : []
        Row {
            id: device
            required property var modelData
            readonly property int percent: modelData.battery ? modelData.battery.percentage : -1
            IconButton {
                inkFit: true
                size: bt.size
                icon: bt.glyphFor(device.modelData.icon)
                tooltip: device.modelData.name
                subText: device.percent >= 0 ? "Battery " + device.percent + "%" : "Connected"
                label: bt.host && bt.host.cfg.bluetoothBattery && device.percent >= 0 ? device.percent + "%" : ""
                labelColor: device.percent <= 15 ? M3.error : M3.textOnSurfaceVariant
                onClicked: bt.host.openPopup("bluetooth", "kcm_bluetooth")
            }
        }
    }
}
