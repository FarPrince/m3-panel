// Settings page of the M3 status icons.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page
    property var cfg_icons: []
    property bool cfg_phoneAsked: true
    property alias cfg_bluetoothDevices: bluetoothDevices.checked
    property alias cfg_batteryPercent: batteryPercent.checked
    property alias cfg_volumePercent: volumePercent.checked
    property alias cfg_bluetoothBattery: bluetoothBattery.checked
    property alias cfg_volumeStep: volumeStep.value

    readonly property var all: [
        { id: "lock", name: "Caps Lock", icon: "input-caps-on" },
        { id: "mic", name: "Microphone (muted or in use)", icon: "audio-input-microphone" },
        { id: "volume", name: "Volume", icon: "audio-volume-high" },
        { id: "phone", name: "Phone (KDE Connect)", icon: "kdeconnect" },
        { id: "bluetooth", name: "Bluetooth", icon: "preferences-system-bluetooth" },
        { id: "network", name: "Network", icon: "network-wireless" },
        { id: "profile", name: "Power profile (when it isn't Balanced)", icon: "speedometer" },
        { id: "battery", name: "Battery", icon: "battery-good" }
    ]
    // Shown icons in their order, then the hidden ones.
    readonly property var rows: {
        const on = page.cfg_icons.map(id => all.find(a => a.id === id)).filter(a => a);
        return on.concat(all.filter(a => page.cfg_icons.indexOf(a.id) < 0));
    }
    function toggle(id, on) {
        const list = page.cfg_icons.filter(x => x !== id);
        if (on) list.push(id);
        page.cfg_icons = list;
    }
    function shift(id, delta) {
        const list = page.cfg_icons.slice();
        const i = list.indexOf(id), j = i + delta;
        if (i < 0 || j < 0 || j >= list.length) return;
        list.splice(i, 1); list.splice(j, 0, id);
        page.cfg_icons = list;
    }

    Kirigami.FormLayout {
        ColumnLayout {
            Kirigami.FormData.label: "Icons, in order:"
            Repeater {
                model: page.rows
                RowLayout {
                    required property var modelData
                    readonly property bool on: page.cfg_icons.indexOf(modelData.id) >= 0
                    QQC2.CheckBox {
                        checked: parent.on
                        icon.name: parent.modelData.icon
                        text: parent.modelData.name
                        onToggled: page.toggle(parent.modelData.id, checked)
                        Layout.fillWidth: true
                    }
                    QQC2.ToolButton { icon.name: "go-up"; enabled: parent.on; onClicked: page.shift(parent.modelData.id, -1) }
                    QQC2.ToolButton { icon.name: "go-down"; enabled: parent.on; onClicked: page.shift(parent.modelData.id, 1) }
                }
            }
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.CheckBox { id: bluetoothDevices; Kirigami.FormData.label: "Bluetooth:"; text: "An icon for each connected device" }
        QQC2.CheckBox { id: bluetoothBattery; text: "With its battery level"; enabled: bluetoothDevices.checked }
        QQC2.CheckBox { id: batteryPercent; Kirigami.FormData.label: "Battery:"; text: "Show the percentage" }
        QQC2.CheckBox { id: volumePercent; Kirigami.FormData.label: "Volume:"; text: "Show the percentage" }
        QQC2.SpinBox {
            id: volumeStep
            Kirigami.FormData.label: "Volume step:"
            from: 1; to: 20
            textFromValue: v => v + "%"
            valueFromText: t => parseInt(t)
        }
    }
}
