// Caps Lock, shown only while it is on.
import QtQuick
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator
import "../common"

IconButton {
    id: lock
    inkFit: true
    property var host
    KeyboardIndicator.KeyState { id: caps; key: Qt.Key_CapsLock }
    readonly property bool shown: caps.locked
    icon: "keyboard_capslock"
    checked: true
    tooltip: "Caps Lock is on"
    onClicked: caps.lock(false)
}
