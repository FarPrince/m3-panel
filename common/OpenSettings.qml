// Opens a System Settings page. Kept in its own file so the widgets that use
// it can create it on first click: a missing or broken kcmutils module then
// only costs that button, not the whole widget.
import QtQuick
import org.kde.kcmutils as KCMUtils

QtObject {
    function open(module) { KCMUtils.KCMLauncher.openSystemSettings(module); }
}
