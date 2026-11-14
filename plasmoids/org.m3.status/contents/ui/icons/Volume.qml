// Output volume from Plasma's audio backend. Scroll changes it, middle-click
// mutes, click opens the audio settings.
import QtQuick
import org.kde.plasma.private.volume as PlasmaPA
import "../common"

IconButton {
    id: vol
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
    onWheel: w => {
        if (!sink) return;
        const d = w.angleDelta.y || -w.angleDelta.x;
        if (!d) return;
        const step = Math.max(1, host.cfg.volumeStep) * (d > 0 ? 1 : -1);
        const next = Math.max(0, Math.min(100, Math.round((percent + step) / Math.abs(step)) * Math.abs(step)));
        sink.volume = Math.round(next / 100 * normal);
        if (next > 0 && sink.muted) sink.muted = false;
    }
}
