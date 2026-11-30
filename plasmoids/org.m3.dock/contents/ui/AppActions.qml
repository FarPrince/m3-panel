// An app's own menu entries, as KDE's menus list them: the actions in its
// desktop file ("KRunner Settings", "New Private Window"). Kicker's model
// builds them from the launcher URL and runs them, so they behave exactly as
// in Plasma's own launchers. (Its recent files are left out: it lists local
// files only, where KDE's task manager also lists web pages, so the dock
// reads those itself.) Kicker is a private module, so it is kept in this
// file, behind a Loader: if it breaks, the dock only loses these entries.
import QtQuick
import org.kde.plasma.private.kicker as Kicker

Item {
    id: actions

    // One in-memory "favourite" per lookup; nothing is saved anywhere.
    Kicker.SimpleFavoritesModel { id: favs }
    Repeater {
        id: rows
        model: favs
        delegate: Item {
            required property var model
            readonly property var list: model.actionList || []
        }
    }

    // Kicker takes a storage id, "applications:" URL or desktop-file path;
    // a file URL is turned into its path.
    function idFor(url) {
        return url.startsWith("file://") ? decodeURIComponent(url.slice(7)) : url;
    }

    // The app's desktop actions as {text, icon, actionId, actionArgument}.
    function list(url) {
        if (!url) return [];
        favs.favorites = [idFor(url)];
        const item = rows.itemAt(0);
        if (!item) return [];
        return Array.from(item.list).filter(a => a.actionId === "_kicker_jumpListAction")
            .map(a => ({ text: a.text || "", icon: a.icon || "", actionId: a.actionId, actionArgument: a.actionArgument }));
    }

    function trigger(url, actionId, argument) {
        favs.favorites = [idFor(url)];
        if (favs.count > 0) favs.trigger(0, actionId, argument);
    }
}
