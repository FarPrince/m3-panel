// A round icon button for the panel: hover layer, expressive press squeeze,
// an optional "on" state drawn as the accent pill, and a tooltip. With a
// `label` (a battery level, say) the button becomes a pill that holds the
// icon and the text, so the text is part of the hover and click area too.
import QtQuick
import org.kde.plasma.core as PlasmaCore

Item {
    id: button
    property string icon
    property real size: 28
    property bool checked: false
    property color iconColor: checked ? M3.textOnPrimary : M3.textOnSurface
    property string tooltip
    property string subText
    // Optional text after the icon, with an optional small glyph before it.
    property string label
    property string labelIcon
    property color labelColor: checked ? M3.textOnPrimary : M3.textOnSurfaceVariant
    property color labelIconColor: M3.primary
    readonly property alias hovered: hover.hovered
    signal clicked(var mouse)
    signal wheel(var event)

    readonly property bool hasLabel: label !== ""
    // With a label the icon and text sit as one group. The icon keeps the
    // margin it has in a plain button, so labelled and plain icons space out
    // the same; the text end gets a little more, as glyphs end with side room.
    readonly property real iconSize: size * 0.64
    readonly property real inset: Math.round((size - iconSize) / 2)
    readonly property real endInset: Math.round(size * 0.26)
    readonly property real gap: Math.round(size * 0.12)
    implicitWidth: hasLabel ? inset + iconSize + gap + labelRow.implicitWidth + endInset : size
    implicitHeight: size

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: button.checked ? M3.primary : hover.hovered ? M3.hover : "transparent"
        Behavior on color { ColorAnimation { duration: M3.durFast } }
    }
    MIcon {
        x: button.hasLabel ? button.inset : Math.round((button.size - width) / 2)
        anchors.verticalCenter: parent.verticalCenter
        name: button.icon
        size: button.iconSize
        color: button.iconColor
    }
    Row {
        id: labelRow
        visible: button.hasLabel
        x: button.inset + button.iconSize + button.gap
        spacing: Math.round(button.size * 0.04)
        anchors.verticalCenter: parent.verticalCenter
        MIcon {
            visible: button.labelIcon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: button.labelIcon
            size: button.size * 0.42
            color: button.labelIconColor
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: button.label
            textFormat: Text.PlainText
            color: button.labelColor
            font.pixelSize: Math.round(button.size * 0.4)
            font.weight: Font.Medium
        }
    }

    scale: mouse.pressed ? M3.pressScale : 1
    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatialFast } }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    MouseArea {
        id: mouse
        anchors.fill: parent
        // Not the right button: that press belongs to Plasma, which opens the
        // widget's menu with it.
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: m => button.clicked(m)
        onWheel: w => button.wheel(w)
    }
    PlasmaCore.ToolTipArea {
        anchors.fill: parent
        active: button.tooltip !== ""
        mainText: button.tooltip
        subText: button.subText
        // Device and network names come from outside, so never as markup.
        textFormat: Text.PlainText
    }
}
