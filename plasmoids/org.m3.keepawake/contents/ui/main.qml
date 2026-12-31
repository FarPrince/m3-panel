// M3 Expressive keep-awake toggle for a Plasma panel, after caelestia's bar
// keep-awake: a coffee cup that blocks sleep and screen locking while on. It
// uses the same switch as the "Manually block sleep" option in Plasma's
// battery applet, so the two always agree.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.private.batterymonitor as BatteryMonitor
import org.kde.kirigami as Kirigami
import "common"

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property var cfg: Plasmoid.configuration
    preferredRepresentation: fullRepresentation

    readonly property real thickness: Plasmoid.formFactor === PlasmaCore.Types.Planar
        ? Kirigami.Units.gridUnit * 2.2 : vertical ? width : height
    readonly property real slot: M3.slot(thickness)

    BatteryMonitor.InhibitionControl { id: inhibition }
    readonly property bool on: inhibition.isManuallyInhibited
    // Apps blocking sleep by themselves (other than through this toggle).
    // Entries look like {prettyName, appName, reason, active}; names may be paths.
    readonly property var apps: (inhibition.requestedInhibitions || []).filter(r => r.active !== false)
        .map(r => String(r.prettyName || r.appName || "").split("/").pop()).filter(n => n)
    readonly property bool appsBlocking: cfg.showAppInhibitions && !on && inhibition.hasInhibition && apps.length > 0

    function toggle() {
        if (on) inhibition.uninhibit();
        else inhibition.inhibit("Keep awake is on in the M3 panel");
    }

    // Plasma only draws a widget's own tooltip around its compact form, which
    // this widget doesn't use, so the button shows these itself.
    toolTipMainText: ""
    toolTipSubText: ""
    readonly property string tipTitle: on ? "Keeping awake" : "Keep awake"
    readonly property string tipText: on ? "Sleep and screen locking are blocked. Click to allow them."
        : appsBlocking ? "Blocked by " + apps.join(", ")
        : inhibition.isManuallyInhibitedError ? "Couldn't block sleep" : "Click to block sleep and screen locking"

    fullRepresentation: Item {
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
            IconButton {
                size: root.slot
                icon: "coffee"
                checked: root.on
                iconColor: root.on ? M3.textOnPrimary : root.appsBlocking ? M3.primary : M3.textOnSurface
                tooltip: root.tipTitle
                subText: root.tipText
                onClicked: root.toggle()
            }
        }
    }
}
