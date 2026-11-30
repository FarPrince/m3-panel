// A live picture of one window, which KWin streams over PipeWire, as in
// KDE's task manager. PipeWire comes from a module of its own, so this file
// sits behind a Loader: without the module, a preview keeps the app's icon.
// The stream needs the Wayland compositor and screencast rights, so it never
// shows in tools/check.sh, which renders offscreen.
import QtQuick
import org.kde.pipewire as PipeWire
import org.kde.taskmanager as TaskManager

PipeWire.PipeWireSourceItem {
    id: thumb
    property string uuid            // the window's id, from WinIdList
    nodeId: request.nodeId
    // Never bind `visible` to `ready`: the item only runs its stream while it
    // is visible, so a hidden one never gets the frame that would make it
    // ready. The dock hides it with opacity until then instead.

    TaskManager.ScreencastingRequest {
        id: request
        uuid: thumb.uuid
    }
}
