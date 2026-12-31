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

    // Kicker takes a storage id or a desktop-file path. An "applications:" URL
    // is turned into its storage id and a file URL into its path: Plasma 6.7's
    // model reads the "applications:" form as a plain file, so it only offered
    // "Properties" and the app's own actions never showed. (Plasma 6.8's reads
    // it as an app; the storage id works in both.)
    function idFor(url) {
        if (url.startsWith("applications:")) return url.slice(13);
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
