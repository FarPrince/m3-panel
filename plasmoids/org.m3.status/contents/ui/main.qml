// M3 Expressive status icons for a Plasma panel, after caelestia's bar
// status pill: each icon shows only when it has something to say. Every icon
// is its own file behind a Loader, so a Plasma update that breaks one private
// module hides that icon instead of the whole widget.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import "common"

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property var cfg: Plasmoid.configuration
    preferredRepresentation: compactRepresentation
    // No tooltip for the widget as a whole: Plasma's default (the widget's
    // name and description) covered each icon's own tooltip.
    toolTipMainText: ""
    toolTipSubText: ""

    readonly property real thickness: Plasmoid.formFactor === PlasmaCore.Types.Planar
        ? Kirigami.Units.gridUnit * 2.2 : vertical ? width : height
    readonly property real slot: M3.slot(thickness)

    // Ids from the settings -> icon files.
    readonly property var files: ({ lock: "Lock", mic: "Mic", volume: "Volume", phone: "Phone", bluetooth: "Bluetooth", network: "Network", profile: "PowerProfile", battery: "Battery" })
    // Set by the KDE Connect icon while it shows a phone; Bluetooth then skips phones.
    property bool phoneViaKdeConnect: false
    readonly property var order: {
        const list = (cfg.icons || []).filter(id => files[id] !== undefined);
        if (list.indexOf("phone") < 0 && !cfg.phoneAsked) {
            const at = list.indexOf("bluetooth");
            list.splice(at < 0 ? list.length : at, 0, "phone");
        }
        return list;
    }

    // Both helpers load on first use, so a missing kcmutils or workspace D-Bus
    // module only costs the click, never the icons on the panel.
    Lazy { id: settingsOpener; source: Qt.resolvedUrl("common/OpenSettings.qml") }
    function openSettings(module) { const o = settingsOpener.get(); if (o) o.open(module); }
    // Opens KDE's own tray widget for this icon, or the settings page without one.
    Lazy { id: trayPopups; source: Qt.resolvedUrl("common/TrayPopups.qml") }
    function openPopup(key, fallbackKcm) {
        const t = trayPopups.get();
        if (t) t.open(key, fallbackKcm);
        else if (typeof fallbackKcm === "string") openSettings(fallbackKcm);
    }

    // The phone that the popup shows, set when its icon is clicked.
    property string phoneId
    property string phoneName
    function togglePhone(id, name) {
        if (expanded && phoneId === id) { expanded = false; return; }
        phoneId = id; phoneName = name;
        expanded = true;
    }

    // The popup: the phone panel, loaded on first open, so a KDE Connect
    // update that breaks it never costs the icons on the panel.
    fullRepresentation: Item {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 24
        Layout.preferredHeight: Kirigami.Units.gridUnit * 30
        Layout.minimumWidth: Kirigami.Units.gridUnit * 18
        Layout.minimumHeight: Kirigami.Units.gridUnit * 14
        Loader {
            id: phonePanel
            anchors.fill: parent
            active: root.phoneId !== ""
            source: "icons/PhonePanel.qml"
            onLoaded: item.host = root
        }
        Text {
            anchors.centerIn: parent
            visible: phonePanel.status === Loader.Error
            text: "The phone panel couldn't load"
            color: M3.textOnSurfaceVariant
        }
    }

    compactRepresentation: Item {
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
            spacing: 0

            Repeater {
                id: icons
                model: root.order
                Loader {
                    required property string modelData
                    source: "icons/" + root.files[modelData] + ".qml"
                    visible: status === Loader.Ready && item.shown
                    onLoaded: {
                        item.host = root;
                        item.size = Qt.binding(() => root.slot);
                    }
                }
            }

            // Keeps the widget findable on the panel when nothing has anything to say.
            Rectangle {
                id: dot
                // The Repeater itself counts as a visible child of the row,
                // so ask it for its icons instead.
                visible: {
                    for (let i = 0; i < icons.count; i++) {
                        const icon = icons.itemAt(i);
                        if (icon && icon.visible) return false;
                    }
                    return true;
                }
                width: root.slot * 0.3; height: width; radius: width / 2
                color: M3.textOnSurfaceVariant
            }
        }
    }
}
