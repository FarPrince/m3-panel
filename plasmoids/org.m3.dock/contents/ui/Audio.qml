// Which apps are playing sound, from Plasma's audio module, matched to apps
// the way KDE's task manager does it: by Flatpak app id, then by process, then
// by the process's parent (browsers play from a helper process), then by
// name. It also mutes them. The module is private, so this file sits behind a
// Loader: if it breaks, the dock only loses the sound badge and Mute.
import QtQuick
import org.kde.plasma.private.volume as PA
import org.kde.plasma.plasma5support as P5Support

Item {
    id: audio

    // Bumped whenever a stream comes, goes, starts, stops or is muted, so the
    // dock's bindings read the streams again.
    property int revision: 0
    // Each stream's parent process, looked up once per stream.
    property var parents: ({})
    // App names that matched a stream by process at least once. Those never
    // fall back to matching by name: with two copies of an app open, one
    // playing, the name alone would mark both.
    property var pidNames: ({})
    property int runs: 0

    Instantiator {
        id: streams
        model: PA.PulseObjectFilterModel {
            filters: [{ role: "VirtualStream", value: false }]
            sourceModel: PA.SinkInputModel {}
        }
        delegate: QtObject {
            required property var model
            readonly property var props: model.Client ? model.Client.properties : ({})
            readonly property int pid: Number(props["application.process.id"] || 0)
            readonly property string appName: String(props["application.name"] || "")
            readonly property string portalAppId: String(props["pipewire.access.portal.app_id"] || "")
            readonly property bool muted: model.Muted === true
            // Open but silent (a paused player keeps its stream).
            readonly property bool corked: model.Corked === true
            onMutedChanged: audio.revision++
            onCorkedChanged: audio.revision++
            onPidChanged: Qt.callLater(audio.lookupParents)
            function setMuted(m) { model.Muted = m; }
        }
        onObjectAdded: { audio.revision++; Qt.callLater(audio.lookupParents); }
        onObjectRemoved: audio.revision++
    }

    function all() {
        const list = [];
        for (let i = 0; i < streams.count; i++) {
            const s = streams.objectAt(i);
            if (s) list.push(s);
        }
        return list;
    }

    // The streams of the app with this id, process and name.
    function streamsFor(appId, pid, appName) {
        const list = all();
        let found = appId ? list.filter(s => s.portalAppId === appId) : [];
        if (found.length === 0 && pid > 1) {
            found = list.filter(s => s.pid === pid);
            if (found.length === 0) found = list.filter(s => parents[s.pid] === pid);
            if (found.length > 0 && appName) pidNames[appName] = true;
        }
        if (found.length === 0 && appName && !pidNames[appName]) {
            const name = appName.toLowerCase();
            found = list.filter(s => s.appName.toLowerCase() === name);
        }
        return found;
    }

    // Parent processes come from ps, for every stream not looked up yet.
    function lookupParents() {
        const pids = all().map(s => s.pid).filter(p => p > 1 && parents[p] === undefined);
        // Marked as asked, so a process that has already gone isn't asked again.
        for (const p of pids) parents[p] = 0;
        if (pids.length > 0) exec.connectSource("ps -o pid=,ppid= -p " + pids.join(",") + " #" + (++runs));
    }
    P5Support.DataSource {
        id: exec
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            for (const line of String(data["stdout"] || "").split("\n")) {
                const m = /^\s*(\d+)\s+(\d+)/.exec(line);
                if (m) audio.parents[Number(m[1])] = Number(m[2]);
            }
            audio.revision++;
        }
    }
}
