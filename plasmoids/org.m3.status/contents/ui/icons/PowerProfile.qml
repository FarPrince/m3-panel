// Power profile: shown only in Power Save or Performance, so a profile that was
// switched for one task isn't forgotten. The state comes from PowerDevil, as in
// KDE's battery applet; without a power profile service it stays hidden.
import QtQuick
import org.kde.plasma.private.batterymonitor as BatteryMonitor
import "../common"

IconButton {
    id: profile
    property var host
    BatteryMonitor.PowerProfilesControl { id: control }

    readonly property bool saving: control.activeProfile === "power-saver"
    readonly property bool performance: control.activeProfile === "performance"
    readonly property bool shown: saving || performance

    icon: saving ? "energy_savings_leaf" : "speed"
    tooltip: saving ? "Power Save" : "Performance"
    // A profile an app asked for ends with it; one the user picked stays.
    subText: control.degradationReason !== "" && performance ? "Running below full speed for now"
        : control.activeProfile !== control.configuredProfile && control.configuredProfile !== "" ? "Asked for by an app or the battery level"
        : "Power profile"
    onClicked: host.openPopup("battery", "kcm_powerdevilprofilesconfig")
}
