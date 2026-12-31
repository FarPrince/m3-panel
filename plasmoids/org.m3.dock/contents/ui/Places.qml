// The user's Places (Home, Documents, drives and so on), the list KDE's own
// task manager shows for a file manager. It is the model of Plasma's desktop
// folder view, a private module, so it is kept in this file behind a Loader:
// if it breaks, the dock only loses these entries.
import QtQuick
import org.kde.private.desktopcontainment.folder as Folder

Item {
    id: places

    // Everything the places panel shows, as KDE's menu lists it.
    Folder.PlacesModel { id: placesModel }
    Repeater {
        id: rows
        model: placesModel
        delegate: Item {
            required property var model
            readonly property var info: ({
                text: String(model.display || ""),
                icon: String(model.iconName || ""),
                url: String(model.url || ""),
                group: String(model.group || "")
            })
        }
    }

    // {text, icon, url, group} for each visible place, in the places panel's order.
    function list() {
        const out = [];
        for (let i = 0; i < rows.count; i++) {
            const item = rows.itemAt(i);
            if (item && item.info.url) out.push(item.info);
        }
        return out;
    }
}
