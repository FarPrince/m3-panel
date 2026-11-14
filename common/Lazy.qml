// Creates an object from a QML file the first time it's asked for, so a
// helper that needs an optional KDE module is only loaded when used. If the
// file can't load, it warns once and gives null, and the caller carries on.
import QtQuick

QtObject {
    id: lazy
    required property url source
    property var object: null
    property bool failed: false

    function get() {
        if (object || failed) return object;
        const c = Qt.createComponent(source);
        if (c.status === Component.Ready) object = c.createObject(lazy);
        if (!object) { failed = true; console.warn("m3-panel: couldn't load", source, c.errorString()); }
        return object;
    }
}
