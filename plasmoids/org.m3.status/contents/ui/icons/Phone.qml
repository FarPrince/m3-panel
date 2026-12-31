// Phones (and tablets) connected through KDE Connect, with the battery level
// KDE Connect reports. Clicking opens the phone's popup (PhonePanel.qml, the
// status widget's own popup).
import QtQuick
import org.kde.kdeconnect as KDEConnect
import "../common"

Grid {
    id: phones
    property var host
    property real size: 28
    readonly property bool shown: devices.count > 0
    rows: host && host.vertical ? -1 : 1
    columns: host && host.vertical ? 1 : -1
    spacing: 0
    // Lets the Bluetooth icon skip the same phone. Tablets are left out, as
    // Bluetooth has no icon of its own for them.
    function shareNames() {
        if (!host) return;
        const names = [];
        for (let i = 0; i < repeater.count; i++) {
            const d = repeater.itemAt(i);
            if (d && !d.tablet) names.push(String(d.model.name || ""));
        }
        host.kdeConnectPhones = names;
    }
    onHostChanged: shareNames()
    Component.onDestruction: if (host) host.kdeConnectPhones = []

    function openFor(id, name) { host.togglePhone(id, name); }

    KDEConnect.DevicesModel {
        id: devices
        displayFilter: KDEConnect.DevicesModel.Paired | KDEConnect.DevicesModel.Reachable
    }

    Repeater {
        id: repeater
        model: devices
        onItemAdded: Qt.callLater(phones.shareNames)
        onItemRemoved: Qt.callLater(phones.shareNames)
        Row {
            id: device
            required property var model
            readonly property string name: String(model.name || "")
            onNameChanged: Qt.callLater(phones.shareNames)
            onTabletChanged: Qt.callLater(phones.shareNames)
            readonly property var battery: KDEConnect.DeviceBatteryDbusInterfaceFactory.create(model.deviceId)
            readonly property bool hasBattery: !!battery && battery.hasBattery
            readonly property int percent: hasBattery ? battery.charge : -1
            readonly property bool charging: hasBattery && battery.isCharging
            readonly property bool tablet: String(model.iconName || "").indexOf("tablet") >= 0

            IconButton {
                inkFit: true
                size: phones.size
                icon: device.tablet ? "tablet_android" : "phone_android"
                tooltip: device.model.name || "Phone"
                subText: device.percent < 0 ? "Connected through KDE Connect"
                    : "Battery " + device.percent + "%" + (device.charging ? ", charging" : "")
                label: phones.host && phones.host.cfg.bluetoothBattery && device.percent >= 0 ? device.percent + "%" : ""
                labelIcon: device.charging ? "bolt" : ""
                labelColor: device.percent <= 15 && !device.charging ? M3.error : M3.textOnSurfaceVariant
                onClicked: phones.openFor(device.model.deviceId, device.model.name || "Phone")
            }
        }
    }
}
