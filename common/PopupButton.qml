// A Material 3 Expressive button for popups (bigger than the panel's
// IconButton): plain, tonal (secondary container), filled (primary) or scrim
// (dark wash, for use over pictures). `wide` turns the circle into a rounded
// rectangle, as M3's play button does while playing; pressing squares the
// corners a little, the expressive "shape morph".
import QtQuick
import org.kde.plasma.core as PlasmaCore

Item {
    id: button
    property string icon
    property string text
    property real size: 40
    property real wide: text !== "" ? content.implicitWidth + size * 0.9 : size
    property string tone: "plain"
    property string tooltip
    signal clicked()

    implicitWidth: wide
    implicitHeight: size
    width: implicitWidth
    height: implicitHeight
    opacity: enabled ? 1 : 0.38
    Behavior on implicitWidth { NumberAnimation { duration: M3.durMedium; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatialFast } }

    readonly property color fg: tone === "filled" ? M3.textOnPrimary
        : tone === "tonal" ? M3.textOnPrimaryContainer
        : tone === "scrim" ? "white" : M3.textOnSurface

    Rectangle {
        anchors.fill: parent
        radius: mouse.pressed ? Math.min(height / 2, height * 0.3) : height / 2
        color: button.tone === "filled" ? M3.primary
            : button.tone === "tonal" ? M3.primaryContainer
            : button.tone === "scrim" ? Qt.rgba(0, 0, 0, 0.4) : "transparent"
        Behavior on radius { NumberAnimation { duration: M3.durFast; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatialFast } }
        Behavior on color { ColorAnimation { duration: M3.durFast } }
        // Hover layer in the button's own text colour, as M3's state layers are.
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: button.fg
            opacity: mouse.pressed ? 0.14 : hover.hovered ? 0.08 : 0
            Behavior on opacity { NumberAnimation { duration: M3.durFast } }
        }
    }
    Row {
        id: content
        anchors.centerIn: parent
        spacing: button.size * 0.2
        MIcon {
            anchors.verticalCenter: parent.verticalCenter
            visible: button.icon !== ""
            name: button.icon
            size: button.size * 0.55
            color: button.fg
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: button.text !== ""
            text: button.text
            color: button.fg
            font.pixelSize: Math.round(button.size * 0.36)
            font.weight: Font.Medium
        }
    }

    HoverHandler { id: hover; enabled: button.enabled; cursorShape: Qt.PointingHandCursor }
    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: button.enabled
        onClicked: button.clicked()
    }
    PlasmaCore.ToolTipArea {
        anchors.fill: parent
        active: button.tooltip !== ""
        mainText: button.tooltip
        textFormat: Text.PlainText
    }
}
