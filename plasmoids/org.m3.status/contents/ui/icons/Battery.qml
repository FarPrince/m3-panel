// Battery: only on machines with an internal battery. Red when low and
// unplugged. Scroll changes the screen's brightness.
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
    // PowerDevil's estimate: time to empty on battery, time to full while
    // charging. The smoothed one, as KDE's battery applet shows, so it doesn't
    // jump with every load spike; 0 while it has no estimate yet.
    readonly property real remaining: model.smoothedRemainingMsec
    function duration(ms) {
        const m = Math.round(ms / 60000), h = Math.floor(m / 60);
        return h > 0 ? h + " h " + (m % 60) + " min" : m + " min";
    }
    readonly property string estimate: remaining <= 0 || full ? ""
        : charging ? duration(remaining) + " until full"
        : !model.pluggedIn ? duration(remaining) + " remaining" : ""

    // The screen's brightness comes from another private module, so it has a
    // file of its own: without it, or on a screen that can't be dimmed,
    // scrolling does nothing.
    Loader { id: screen; visible: false; source: "Brightness.qml" }
    readonly property bool dims: screen.item !== null && screen.item.available
    WheelSteps { id: wheelSteps; rightIsUp: true }

    IconButton {
        inkFit: true
        size: bat.size
        icon: bat.charging ? "battery_charging_full"
            : bat.full || bat.percent >= 95 ? "battery_full"
            : bat.low ? "battery_alert"
            : "battery_" + Math.max(0, Math.min(6, Math.round(bat.percent / 100 * 6))) + "_bar"
        iconColor: bat.low ? M3.error : M3.textOnSurface
        tooltip: "Battery " + bat.percent + "%"
        subText: (bat.charging ? "Charging" : bat.full ? "Fully charged" : model.pluggedIn ? "Plugged in, not charging" : "On battery")
            + (bat.estimate ? "\n" + bat.estimate : "")
            + (bat.dims ? "\nScroll to change the screen brightness" : "")
        label: bat.host && bat.host.cfg.batteryPercent ? bat.percent + "%" : ""
        labelColor: bat.low ? M3.error : M3.textOnSurfaceVariant
        onClicked: bat.host.openPopup("battery", "kcm_powerdevilprofilesconfig")
        onWheel: w => { const n = wheelSteps.add(w); if (n && bat.dims) screen.item.adjust(n); }
    }
}
