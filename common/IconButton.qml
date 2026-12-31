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
    // Status-pill mode: size the button by the glyph's ink, not its font box,
    // so the visible gap between neighbours is the same whatever the glyphs
    // (a battery is narrow, Wi-Fi wide). `slotIcon` names the widest glyph the
    // icon can show, so a change of glyph (Wi-Fi strength, volume level) never
    // moves its neighbours; the glyph is centred in that slot.
    property bool inkFit: false
    property string slotIcon: icon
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
    // Ink mode: half the visible gap between items, the gap from icon to
    // text, and the gap from a small glyph (the charging bolt) to the text.
    readonly property real margin: Math.round(size * 0.25)
    readonly property real textGap: Math.round(size * 0.22)
    readonly property real boltGap: Math.round(size * 0.14)
    readonly property bool hasLabelIcon: labelIcon !== ""
    readonly property real labelStart: margin + slotMetrics.tightBoundingRect.width + textGap
    readonly property real inkWidth: !hasLabel ? margin * 2 + slotMetrics.tightBoundingRect.width
        : labelStart + (hasLabelIcon ? boltMetrics.tightBoundingRect.width + boltGap : 0)
            + textMetrics.tightBoundingRect.width + margin
    implicitWidth: inkFit ? Math.round(inkWidth)
        : hasLabel ? inset + iconSize + gap + labelRow.implicitWidth + endInset : size
    implicitHeight: size

    TextMetrics { id: slotMetrics; font.family: M3.iconFont; font.pixelSize: Math.round(button.iconSize); text: button.slotIcon }
    TextMetrics { id: iconMetrics; font.family: M3.iconFont; font.pixelSize: Math.round(button.iconSize); text: button.icon }
    TextMetrics { id: boltMetrics; font.family: M3.iconFont; font.pixelSize: Math.round(button.size * 0.42); text: button.labelIcon }
    TextMetrics { id: textMetrics; font.pixelSize: Math.round(button.size * 0.4); font.weight: Font.Medium; text: button.label }

    // What the hover layer, clicks and tooltip cover: the whole button, or in
    // ink mode a circle-sized plate centred on it (a narrow icon keeps a
    // round hover and may overlap its neighbours' plates slightly).
    Item {
        id: plate
        width: button.inkFit ? Math.max(button.width, button.size) : button.width
        height: button.height
        x: (button.width - width) / 2
    }

    Rectangle {
        anchors.fill: plate
        radius: height / 2
        color: button.checked ? M3.primary : hover.hovered ? M3.hover : "transparent"
        Behavior on color { ColorAnimation { duration: M3.durFast } }
    }
    MIcon {
        x: button.inkFit
            ? Math.round(button.margin + (slotMetrics.tightBoundingRect.width - iconMetrics.tightBoundingRect.width) / 2 - iconMetrics.tightBoundingRect.x)
            : button.hasLabel ? button.inset : Math.round((button.size - width) / 2)
        anchors.verticalCenter: parent.verticalCenter
        name: button.icon
        size: button.iconSize
        color: button.iconColor
    }
    Row {
        id: labelRow
        visible: button.hasLabel
        // Ink mode puts the first ink (bolt or text) at labelStart and the
        // text boltGap after the bolt's ink, whatever the glyphs' bearings.
        x: button.inkFit ? Math.round(button.labelStart - (button.hasLabelIcon ? boltMetrics.tightBoundingRect.x : textMetrics.tightBoundingRect.x))
            : button.inset + button.iconSize + button.gap
        spacing: button.inkFit
            ? Math.round(button.boltGap - (boltMetrics.advanceWidth - boltMetrics.tightBoundingRect.x - boltMetrics.tightBoundingRect.width) - textMetrics.tightBoundingRect.x)
            : Math.round(button.size * 0.04)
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

    HoverHandler { id: hover; parent: plate; cursorShape: Qt.PointingHandCursor }
    MouseArea {
        id: mouse
        anchors.fill: plate
        // Not the right button: that press belongs to Plasma, which opens the
        // widget's menu with it.
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: m => button.clicked(m)
        onWheel: w => button.wheel(w)
    }
    PlasmaCore.ToolTipArea {
        anchors.fill: plate
        active: button.tooltip !== ""
        mainText: button.tooltip
        subText: button.subText
        // Device and network names come from outside, so never as markup.
        textFormat: Text.PlainText
    }
}
