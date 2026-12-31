// The screen's brightness, for scrolling on the battery icon. The same control
// as KDE's own brightness widget, which picks the screens and keeps them from
// going fully dark. KDE's on-screen display shows the new level.
import QtQuick
import org.kde.plasma.private.brightnesscontrolplugin

QtObject {
    id: brightness
    // The control calls itself available with no screen it can dim, too.
    readonly property bool available: control.isBrightnessAvailable && screens.count > 0
    // 5 % a step, as KDE's widget does.
    function adjust(steps) { control.adjustBrightnessRatio(steps * 0.05); }

    property ScreenBrightnessControl control: ScreenBrightnessControl { isSilent: false }
    property Instantiator screens: Instantiator { model: brightness.control.displays; delegate: QtObject {} }
}
