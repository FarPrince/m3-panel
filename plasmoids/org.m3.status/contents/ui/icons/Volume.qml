// Output volume from Plasma's audio backend. Scroll changes it, middle-click
// mutes, click opens the audio settings.
import QtQuick
import org.kde.plasma.private.volume as PlasmaPA
import "../common"

IconButton {
    id: vol
    inkFit: true
    slotIcon: "volume_up"
    property var host
    readonly property var sink: PlasmaPA.PreferredDevice.sink
    readonly property bool shown: !!sink
    // PulseAudio's 100 %.
    readonly property real normal: 65536
    readonly property int percent: sink ? Math.round(sink.volume / normal * 100) : 0
    readonly property bool muted: !sink || sink.muted || percent === 0

    icon: muted ? "volume_off" : percent < 34 ? "volume_mute" : percent < 67 ? "volume_down" : "volume_up"
    iconColor: muted ? M3.textOnSurfaceVariant : M3.textOnSurface
    tooltip: "Volume " + percent + "%" + (sink && sink.muted ? " (muted)" : "")
    subText: sink ? sink.description || "" : ""
    label: host && host.cfg.volumePercent && sink ? percent + "%" : ""
    labelColor: M3.textOnSurfaceVariant

    onClicked: m => {
        if (m.button === Qt.MiddleButton) { if (sink) sink.muted = !sink.muted; }
        else host.openPopup("volume", "kcm_pulseaudio");
    }
    // A step per notch; a touchpad has to travel a notch's worth first, so
    // a swipe doesn't jump the volume to either end.
    WheelSteps { id: wheelSteps; rightIsUp: true }
    onWheel: w => {
        if (!sink) return;
        const n = wheelSteps.add(w);
        if (!n) return;
        const size = Math.max(1, host.cfg.volumeStep), step = size * n;
        // Up to 100 %, or to where it already is when Plasma's raised maximum
        // has taken it further: scrolling up must never turn it down.
        const next = Math.max(0, Math.min(Math.max(100, percent), Math.round((percent + step) / size) * size));
        sink.volume = Math.round(next / 100 * normal);
        if (next > 0 && sink.muted) sink.muted = false;
    }
}
