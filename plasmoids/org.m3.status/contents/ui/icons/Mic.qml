// Microphone: shown while the default input is muted (so it isn't forgotten)
// and while an app is recording, which its tooltip names. Middle-click toggles
// mute.
import QtQuick
import org.kde.plasma.private.volume as PlasmaPA
import "../common"

IconButton {
    id: mic
    inkFit: true
    slotIcon: "mic_off"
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
    // The recording apps' names. Apps built on Chromium (Discord, say)
    // often call their stream "WEBRTC VoiceEngine", so those go by the
    // program's file name.
    Instantiator {
        id: streams
        model: recorders
        delegate: QtObject {
            required property var model
            readonly property var props: model.Client ? model.Client.properties : ({})
            readonly property string appName: String(props["application.name"] || "")
            readonly property string program: String(props["application.process.binary"] || "")
            readonly property string name: /^webrtc/i.test(appName) && program ? program : appName || program
            onNameChanged: Qt.callLater(mic.readNames)
        }
        onObjectAdded: Qt.callLater(mic.readNames)
        onObjectRemoved: Qt.callLater(mic.readNames)
    }
    property var apps: []
    function readNames() {
        const list = [];
        for (let i = 0; i < streams.count; i++) {
            const s = streams.objectAt(i);
            if (s && s.name && list.indexOf(s.name) < 0) list.push(s.name);
        }
        apps = list;
    }
    readonly property bool shown: !!source && (muted || recording)

    icon: muted ? "mic_off" : "mic"
    checked: recording && !muted
    iconColor: checked ? M3.textOnPrimary : muted ? M3.error : M3.textOnSurface
    tooltip: muted ? "Microphone muted" : "Microphone in use"
    subText: (recording && apps.length > 0 ? "Used by " + apps.join(", ") + "\n" : "") + (source ? source.description || "" : "")
    onClicked: m => {
        if (m.button === Qt.MiddleButton) { if (source) source.muted = !source.muted; }
        else host.openPopup("volume", "kcm_pulseaudio");
    }
}
