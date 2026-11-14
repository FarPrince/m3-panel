// A slim M3 scroll thumb for a Flickable: a rounded pill with no track. It
// replaces the style's scroll bar, whose track drew a line down the popup's
// edge. While there's more to scroll it always shows, quietly, so the list
// reads as scrollable; it darkens while the view moves or the pointer is on
// it.
//
// QQC2's `active` only turns on for drags and flicks, not for WheelScroll's
// animated glide, so movement is read from `position` instead.
//
// Every side's padding and inset is set here, not just `padding`: styles
// such as Union bind their own left/right padding, which outranks `padding`
// and left the 6 px bar with a thumb 0 px wide.
import QtQuick
import QtQuick.Controls as QQC2

QQC2.ScrollBar {
    id: bar
    property bool moving: false
    readonly property bool lit: moving || active || hovered || pressed
    onPositionChanged: { moving = true; settle.restart(); }
    Timer { id: settle; interval: 800; onTriggered: bar.moving = false }

    width: hovered || pressed ? 8 : 6
    leftPadding: 1
    rightPadding: 1
    topPadding: 2
    bottomPadding: 2
    leftInset: 0
    rightInset: 0
    topInset: 0
    bottomInset: 0
    minimumSize: 0.1
    policy: size < 1 ? QQC2.ScrollBar.AlwaysOn : QQC2.ScrollBar.AlwaysOff
    background: null
    contentItem: Rectangle {
        implicitWidth: 4
        radius: width / 2
        color: Qt.alpha(M3.textOnSurface, bar.pressed ? 0.55 : bar.lit ? 0.45 : 0.25)
        Behavior on color { ColorAnimation { duration: bar.lit ? M3.durFast : M3.durMedium * 2 } }
    }
    Behavior on width { NumberAnimation { duration: M3.durFast } }
}
