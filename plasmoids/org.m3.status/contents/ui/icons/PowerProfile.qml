// Power profile: shown only in Power Save or Performance, so a profile that was
// switched for one task isn't forgotten. The state comes from PowerDevil, as in
// KDE's battery applet; without a power profile service it stays hidden.
import QtQuick
import org.kde.plasma.private.batterymonitor as BatteryMonitor
import "../common"

IconButton {
    id: profile
    inkFit: true
    slotIcon: "speed"
    property var host
    BatteryMonitor.PowerProfilesControl { id: control }

    readonly property bool saving: control.activeProfile === "power-saver"
    readonly property bool performance: control.activeProfile === "performance"
    readonly property bool shown: saving || performance

    icon: saving ? "energy_savings_leaf" : "speed"
    tooltip: saving ? "Power Save" : "Performance"
    // Apps can ask for a profile while they run; name them, as the profile then
    // isn't one the user chose.
    readonly property var askers: Array.from(control.profileHolds || [])
        .filter(h => h.Profile === control.activeProfile).map(h => String(h.Name || "")).filter(n => n)
    subText: askers.length > 0 ? "Asked for by " + askers.join(", ") : "Power profile"
    onClicked: host.openPopup("battery", "kcm_powerdevilprofilesconfig")
}
