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
        until = 0;
        if (on) inhibition.uninhibit();
        else inhibition.inhibit("Keep awake is on in the M3 panel");
    }

    // ---- for a set time -------------------------------------------------------
    //
    // `until` is when to allow sleep again (ms since epoch), or 0 for no limit.
    // It isn't saved: Plasma drops the block itself when it restarts, so the cup
    // comes back switched off, never on without anyone asking.
    property real until: 0
    property real clock: Date.now()
    readonly property int minutesLeft: on && until > 0 ? Math.max(1, Math.ceil((until - clock) / 60000)) : 0
    function keepFor(minutes) {
        clock = Date.now();
        until = clock + minutes * 60000;
        askedAt = clock;
        if (!on) inhibition.inhibit("Keep awake is on in the M3 panel");
    }
    // Switched off here or in KDE's battery applet: the time goes with it. So
    // does a time whose block never came (the request failed), or it would later
    // apply to a block switched on elsewhere without one.
    property real askedAt: 0
    onOnChanged: if (!on || Date.now() - askedAt > 10000) until = 0
    // Against the clock rather than one long timer, which would stop during a
    // suspend (closing the lid still sleeps).
    Timer {
        interval: Math.max(250, Math.min(20000, root.until - root.clock))
        repeat: true
        running: root.on && root.until > 0
        onTriggered: {
            root.clock = Date.now();
            if (root.clock < root.until) return;
            root.until = 0;
            inhibition.uninhibit();
        }
    }
    function duration(m) {
        const h = Math.floor(m / 60);
        return h === 0 ? m + " min" : h + " h" + (m % 60 ? " " + (m % 60) + " min" : "");
    }

    // On the widget's right-click menu.
    Plasmoid.contextualActions: [
        PlasmaCore.Action { text: "Keep awake for 30 minutes"; icon.name: "chronometer"; onTriggered: root.keepFor(30) },
        PlasmaCore.Action { text: "Keep awake for 1 hour"; icon.name: "chronometer"; onTriggered: root.keepFor(60) },
        PlasmaCore.Action { text: "Keep awake for 2 hours"; icon.name: "chronometer"; onTriggered: root.keepFor(120) },
        PlasmaCore.Action { text: "Keep awake for 4 hours"; icon.name: "chronometer"; onTriggered: root.keepFor(240) }
    ]

    // Plasma only draws a widget's own tooltip around its compact form, which
    // this widget doesn't use, so the button shows these itself.
    toolTipMainText: ""
    toolTipSubText: ""
    readonly property string tipTitle: on ? "Keeping awake" : "Keep awake"
    readonly property string tipText: minutesLeft > 0 ? "Sleep and screen locking are blocked until " + Qt.formatTime(new Date(until), Locale.ShortFormat) + ". Click to allow them now."
        : on ? "Sleep and screen locking are blocked. Click to allow them."
        : appsBlocking ? "Blocked by " + apps.join(", ")
        : inhibition.isManuallyInhibitedError ? "Couldn't block sleep" : "Click to block sleep and screen locking, right-click to set a time"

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
                // The time left, where a horizontal panel has room for it.
                label: root.minutesLeft > 0 && !root.vertical ? root.duration(root.minutesLeft) : ""
                onClicked: root.toggle()
            }
        }
    }
}
