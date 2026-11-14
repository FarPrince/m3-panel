// Brings the player's window forward. MPRIS Raise often does nothing on
// Wayland (the player gets no activation token, so KWin ignores it), so this
// first looks for the player's window in Plasma's task list, by process id
// and then by desktop file name, and activates it the way the task manager
// does. Raise is the fallback. Loaded when the popup first opens.
import QtQuick
import org.kde.taskmanager as TaskManager

Item {
    // Bumps whenever the window list changes, so a binding that calls
    // canRaise() can read it and be worked out again.
    property int revision: 0
    Connections {
        target: tasks
        function onRowsInserted() { revision++; }
        function onRowsRemoved() { revision++; }
        function onModelReset() { revision++; }
    }
    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterByVirtualDesktop: false
        filterByScreen: false
        filterByActivity: false
    }

    function find(player) {
        const A = TaskManager.AbstractTasksModel;
        const pids = [player.instancePid, player.kdePid].filter(p => p > 0);
        const entry = String(player.desktopEntry || "").toLowerCase();
        let byName = null;
        for (let i = 0; i < tasks.count; i++) {
            const idx = tasks.index(i, 0);
            if (tasks.data(idx, A.IsWindow) !== true) continue;
            if (pids.indexOf(Number(tasks.data(idx, A.AppPid))) >= 0) return idx;
            const id = String(tasks.data(idx, A.AppId) || "").toLowerCase().replace(/\.desktop$/, "");
            if (!byName && entry && (id === entry || id.endsWith("." + entry) || entry.endsWith("." + id))) byName = idx;
        }
        return byName;
    }

    function canRaise(player) { return !!player && (player.canRaise || find(player) !== null); }

    function raise(player) {
        const idx = find(player);
        if (idx !== null) tasks.requestActivate(idx);
        else if (player.canRaise) player.Raise();
    }
}
