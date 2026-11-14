// Battery: only on machines with an internal battery. Red when low and
// unplugged.
import QtQuick
import org.kde.plasma.private.battery as Battery
import "../common"

Row {
    id: bat
    property var host
    property real size: 28
    readonly property bool shown: model.hasInternalBatteries
    spacing: 0

    Battery.BatteryControlModel { id: model }
    readonly property int percent: model.percent
    readonly property bool charging: model.state === Battery.BatteryControlModel.Charging
    readonly property bool full: model.state === Battery.BatteryControlModel.FullyCharged
    readonly property bool low: !model.pluggedIn && percent <= 15

    IconButton {
        size: bat.size
        icon: bat.charging ? "battery_charging_full"
            : bat.full || bat.percent >= 95 ? "battery_full"
            : bat.low ? "battery_alert"
            : "battery_" + Math.max(0, Math.min(6, Math.round(bat.percent / 100 * 6))) + "_bar"
        iconColor: bat.low ? M3.error : M3.textOnSurface
        tooltip: "Battery " + bat.percent + "%"
        subText: bat.charging ? "Charging" : bat.full ? "Fully charged" : model.pluggedIn ? "Plugged in, not charging" : "On battery"
        label: bat.host && bat.host.cfg.batteryPercent ? bat.percent + "%" : ""
        labelColor: bat.low ? M3.error : M3.textOnSurfaceVariant
        onClicked: bat.host.openPopup("battery", "kcm_powerdevilprofilesconfig")
    }
}
