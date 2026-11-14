// Microphone: shown while the default input is muted (so it isn't forgotten)
// and while an app is recording. Middle-click toggles mute.
import QtQuick
import org.kde.plasma.private.volume as PlasmaPA
import "../common"

IconButton {
    id: mic
    property var host
    readonly property var source: PlasmaPA.PreferredDevice.source
    readonly property bool muted: !!source && source.muted
    // Recording apps, without Plasma's own level meters (virtual streams).
    PlasmaPA.PulseObjectFilterModel {
        id: recorders
        filters: [{ role: "VirtualStream", value: false }]
        sourceModel: PlasmaPA.SourceOutputModel {}
    }
    readonly property bool recording: recorders.count > 0
    readonly property bool shown: !!source && (muted || recording)

    icon: muted ? "mic_off" : "mic"
    checked: recording && !muted
    iconColor: checked ? M3.textOnPrimary : muted ? M3.error : M3.textOnSurface
    tooltip: muted ? "Microphone muted" : "Microphone in use"
    subText: source ? source.description || "" : ""
    onClicked: m => {
        if (m.button === Qt.MiddleButton) { if (source) source.muted = !source.muted; }
        else host.openPopup("volume", "kcm_pulseaudio");
    }
}
