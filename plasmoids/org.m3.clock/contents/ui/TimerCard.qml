// The side rail's countdown: a ring that empties as time runs out, with the
// time left inside it, preset lengths while it's idle, and start/pause,
// +1 min and reset. The timer itself lives in main.qml so it keeps running
// while the popup is closed.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "common"

Rectangle {
    id: card

    required property var timer     // main.qml's timer state and functions
    readonly property real pt: Kirigami.Theme.defaultFont.pointSize
    readonly property bool idle: !timer.running && !timer.paused

    implicitHeight: body.implicitHeight + Kirigami.Units.largeSpacing * 2

    // Starting the timer folds the preset chips away and slides the buttons up,
    // while +1 min and reset grow out beside start/pause; resetting reverses
    // it. Everything eases rather than jumping, so the card's height (and the
    // rail below it) moves smoothly too.
    property real chipsShown: idle ? 1 : 0
    Behavior on chipsShown { NumberAnimation { duration: M3.durMedium; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.effects } }

    // A button that grows in from the left, its slot widening as it does.
    component Grow: Item {
        id: grow
        property bool shown
        property real gap: 4
        default property alias content: holder.data
        property real f: shown ? 1 : 0
        Behavior on f { NumberAnimation { duration: M3.durMedium; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatialFast } }
        readonly property real k: Math.max(0, f)   // the curve dips below 0 on its way out
        visible: k > 0.001
        Layout.preferredWidth: (holder.width + gap) * k
        Layout.preferredHeight: holder.height
        Item {
            id: holder
            x: grow.gap
            // Only clickable while shown, not while shrinking away.
            enabled: grow.shown
            width: childrenRect.width
            height: childrenRect.height
            opacity: Math.min(1, grow.k)
            scale: 0.5 + 0.5 * grow.k
            transformOrigin: Item.Left
        }
    }
    radius: Kirigami.Units.gridUnit
    color: M3.container

    RowLayout {
        id: body
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.largeSpacing

        Item {
            Layout.preferredWidth: Kirigami.Units.gridUnit * 4.2
            Layout.preferredHeight: Layout.preferredWidth

            // Repaints once a second while it runs, and only while it shows.
            Canvas {
                id: ring
                anchors.fill: parent
                readonly property real fraction: card.timer.total > 0 ? card.timer.left / card.timer.total : 0
                readonly property color fg: card.timer.finished ? M3.error : M3.primary
                readonly property color bg: Qt.alpha(M3.textOnSurface, 0.12)
                onFractionChanged: requestPaint()
                onFgChanged: requestPaint()
                onWidthChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d"), r = width / 2 - 4, c = width / 2;
                    ctx.reset();
                    ctx.lineWidth = 6;
                    ctx.lineCap = "round";
                    ctx.strokeStyle = bg;
                    ctx.beginPath(); ctx.arc(c, c, r, 0, Math.PI * 2); ctx.stroke();
                    if (fraction > 0.002) {
                        ctx.strokeStyle = fg;
                        ctx.beginPath(); ctx.arc(c, c, r, -Math.PI / 2, -Math.PI / 2 + fraction * Math.PI * 2); ctx.stroke();
                    }
                }
            }
            Text {
                anchors.centerIn: parent
                text: card.timer.finished ? "Done" : card.timer.text(card.idle ? card.timer.total : card.timer.left)
                color: card.timer.finished ? M3.error : M3.textOnSurface
                font.family: Kirigami.Theme.defaultFont.family
                font.pointSize: card.pt * (text.length > 5 ? 1.05 : 1.35)
                font.weight: Font.Bold
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            // No spacing: the chips' slot carries its own gap, so it folds to nothing.
            spacing: 0

            Text {
                Layout.bottomMargin: Kirigami.Units.smallSpacing
                text: "Timer"
                color: M3.primary
                font.pointSize: card.pt * 0.85
                font.weight: Font.DemiBold
            }

            // Lengths to pick while idle, sharing one line; once started, +1 min instead.
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: (chips.implicitHeight + Kirigami.Units.smallSpacing) * card.chipsShown
                visible: card.chipsShown > 0.001
                clip: true
              RowLayout {
                id: chips
                width: parent.width
                // Picking a length resets the timer, so the chips stop taking
                // clicks the moment it starts, not when they've faded out.
                enabled: card.idle
                spacing: 3
                // Fade faster than the slot folds, so they're gone before the buttons pass.
                opacity: card.chipsShown * card.chipsShown
                scale: 0.9 + 0.1 * card.chipsShown
                transformOrigin: Item.Top
                Repeater {
                    model: [1, 5, 10, 25]
                    Rectangle {
                        id: chip
                        required property int modelData
                        readonly property bool on: card.timer.total === modelData * 60000
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        height: Kirigami.Units.gridUnit * 1.4
                        radius: height / 2
                        color: on ? M3.primaryContainer : chipArea.containsMouse ? M3.hover : "transparent"
                        border.width: on ? 0 : 1
                        border.color: Qt.alpha(M3.textOnSurface, 0.2)
                        Text {
                            id: chipText
                            anchors.centerIn: parent
                            text: chip.modelData + "m"
                            color: chip.on ? M3.textOnPrimaryContainer : M3.textOnSurfaceVariant
                            font.pointSize: card.pt * 0.8
                            font.weight: Font.Medium
                        }
                        MouseArea { id: chipArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: card.timer.set(chip.modelData) }
                    }
                }
              }
            }

            RowLayout {
                // Fills the column so it keeps its width once the chips fold away;
                // otherwise the whole column slid sideways.
                Layout.fillWidth: true
                spacing: 0
                PopupButton {
                    tone: "filled"
                    icon: card.timer.running ? "pause" : "play_arrow"
                    size: Kirigami.Units.gridUnit * 1.9
                    wide: size * 1.5
                    tooltip: card.timer.running ? "Pause" : card.timer.paused ? "Resume" : "Start"
                    enabled: card.timer.total > 0
                    onClicked: card.timer.running ? card.timer.pause() : card.timer.start()
                }
                Grow {
                    shown: !card.idle
                    PopupButton {
                        tone: "tonal"
                        icon: "more_time"
                        size: Kirigami.Units.gridUnit * 1.9
                        tooltip: "Add a minute"
                        onClicked: card.timer.add(1)
                    }
                }
                Grow {
                    shown: !card.idle || card.timer.finished
                    PopupButton {
                        tone: "tonal"
                        icon: "restart_alt"
                        size: Kirigami.Units.gridUnit * 1.9
                        tooltip: "Reset"
                        onClicked: card.timer.reset()
                    }
                }
                // Takes the spare width: a layout whose children all have fixed
                // widths can't stretch, so fillWidth above wouldn't hold.
                Item { Layout.fillWidth: true }
            }
        }
    }
}
