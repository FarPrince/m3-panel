// A Material Icons Round glyph by ligature name ("wifi", "battery_5_bar").
import QtQuick

Text {
    property string name
    property real size: 18
    text: name
    font.family: M3.iconFont
    font.pixelSize: Math.round(size)
    color: M3.textOnSurface
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering
    Behavior on color { ColorAnimation { duration: M3.durFast } }
}
