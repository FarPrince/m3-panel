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
    property bool quiet: false      // Do Not Disturb while it runs
    property bool twelveHour: false
    signal quietToggled()
    readonly property bool valid: parseTime(entry.text) > 0 || parseLength(entry.text) > 0
    readonly property real pt: Kirigami.Theme.defaultFont.pointSize
    readonly property bool idle: !timer.running && !timer.paused

    implicitHeight: body.implicitHeight + Kirigami.Units.largeSpacing * 2

    readonly property var presets: [1, 5, 10, 25]   // minutes
    property bool entering: false                   // the custom-length field is open
    // Whether the current length is one that no preset chip stands for.
    readonly property bool custom: presets.every(m => timer.total !== m * 60000)

    // Reads a time of day into the next moment it comes round (ms since epoch),
    // or 0 if it isn't one: "at 15:30", "until 9", "3pm", "at 3:30 pm". It takes
    // "at" or am/pm to tell it from a length, as "15:30" is minutes and seconds.
    function parseTime(str) {
        const m = /^(at|until|till?)?\s*(\d{1,2})(?:[:.](\d{2}))?\s*([ap])?\.?(?:m\.?)?$/.exec(str.trim().toLowerCase());
        if (!m || !(m[1] || m[4])) return 0;
        // A bare "m" is a length in minutes, not half of "pm".
        if (!m[4] && /m\.?$/.test(str.trim().toLowerCase())) return 0;
        let h = Number(m[2]);
        const min = Number(m[3] || 0);
        if (min > 59 || h > 23 || m[4] && (h < 1 || h > 12)) return 0;
        if (m[4]) h = h % 12 + (m[4] === "p" ? 12 : 0);
        const now = new Date(), at = day => new Date(now.getFullYear(), now.getMonth(), now.getDate() + day, h, min);
        let next = at(0) > now ? at(0) : at(1);
        // On a 12-hour clock a bare "at 3" is whichever 3 o'clock is next.
        if (twelveHour && !m[4] && h >= 1 && h <= 12) {
            h = (h + 12) % 24;
            const other = at(0) > now ? at(0) : at(1);
            if (other < next) next = other;
        }
        return next.getTime();
    }
    // Reads a length typed by hand into seconds, or 0 if it isn't one. Bare
    // numbers are minutes; "1:30" is minutes and seconds, "1:02:03" adds
    // hours; "1h 20m", "90s" and "1.5h" name their units.
    function parseLength(str) {
        const t = str.trim().toLowerCase();
        if (!t) return 0;
        let secs = 0;
        if (/^\d+(\.\d+)?$/.test(t)) secs = parseFloat(t) * 60;
        else if (/^\d+(:\d{1,2}){1,2}$/.test(t)) {
            const p = t.split(":").map(Number);
            if (p.slice(1).some(n => n > 59)) return 0;
            secs = p.length === 3 ? p[0] * 3600 + p[1] * 60 + p[2] : p[0] * 60 + p[1];
        } else if (/^(\d+(\.\d+)?\s*[hms]\s*)+$/.test(t)) {
            const re = /(\d+(?:\.\d+)?)\s*([hms])/g;
            let m;
            while ((m = re.exec(t))) secs += parseFloat(m[1]) * (m[2] === "h" ? 3600 : m[2] === "m" ? 60 : 1);
        } else return 0;
        secs = Math.round(secs);
        return secs >= 1 && secs <= 99 * 3600 ? secs : 0;
    }
    // A length waits for the play button. A time starts at once, or it would be
    // off by however long that took.
    function submitCustom() {
        const time = parseTime(entry.text);
        if (time > 0) { timer.startUntil(time); entering = false; return; }
        const secs = parseLength(entry.text);
        if (secs <= 0) return;
        timer.set(secs);
        entering = false;
    }
    // Starting the timer closes the field, like the chips folding away.
    onIdleChanged: if (!idle) entering = false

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

            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: Kirigami.Units.smallSpacing
                spacing: 0
                Text {
                    Layout.fillWidth: true
                    text: card.timer.running ? "Ends at " + card.timer.endText : "Timer"
                    elide: Text.ElideRight
                    color: M3.primary
                    font.pointSize: card.pt * 0.85
                    font.weight: Font.DemiBold
                }
                // Do Not Disturb for as long as the timer runs. Kept in the
                // settings, so it can be left on for every timer.
                PopupButton {
                    tone: card.quiet ? "tonal" : "plain"
                    icon: card.quiet ? "notifications_off" : "notifications_none"
                    size: Kirigami.Units.gridUnit * 1.4
                    tooltip: card.quiet ? "Do Not Disturb while the timer runs" : "Notifications as usual while the timer runs"
                    onClicked: card.quietToggled()
                }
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
                enabled: card.idle && !card.entering
                visible: !card.entering
                spacing: 3
                // Fade faster than the slot folds, so they're gone before the buttons pass.
                opacity: card.chipsShown * card.chipsShown
                scale: 0.9 + 0.1 * card.chipsShown
                transformOrigin: Item.Top
                Repeater {
                    model: card.presets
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
                        MouseArea { id: chipArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: card.timer.set(chip.modelData * 60) }
                    }
                }
                // Any other length: opens the field below. Lit while the timer
                // holds a length none of the presets stand for.
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    height: Kirigami.Units.gridUnit * 1.4
                    radius: height / 2
                    color: card.custom ? M3.primaryContainer : customArea.containsMouse ? M3.hover : "transparent"
                    border.width: card.custom ? 0 : 1
                    border.color: Qt.alpha(M3.textOnSurface, 0.2)
                    MIcon {
                        anchors.centerIn: parent
                        name: "edit"
                        size: card.pt * 1.1
                        color: card.custom ? M3.textOnPrimaryContainer : M3.textOnSurfaceVariant
                    }
                    MouseArea {
                        id: customArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { entry.text = ""; card.entering = true; entry.forceActiveFocus(); }
                    }
                }
              }
              // The custom length: type it and press Enter (or the tick).
              RowLayout {
                width: parent.width
                visible: card.entering
                spacing: 3
                Rectangle {
                    Layout.fillWidth: true
                    height: Kirigami.Units.gridUnit * 1.4
                    radius: height / 2
                    color: "transparent"
                    border.width: 1
                    border.color: entry.text.length > 0 && !card.valid ? M3.error : M3.primary
                    TextInput {
                        id: entry
                        anchors.fill: parent
                        anchors.leftMargin: Kirigami.Units.largeSpacing
                        anchors.rightMargin: Kirigami.Units.largeSpacing
                        verticalAlignment: TextInput.AlignVCenter
                        color: M3.textOnSurface
                        selectionColor: M3.primary
                        selectedTextColor: M3.textOnPrimary
                        font.family: Kirigami.Theme.defaultFont.family
                        font.pointSize: card.pt * 0.9
                        clip: true
                        // Takes the focus when the field opens; Escape gives it up.
                        onAccepted: card.submitCustom()
                        Keys.onEscapePressed: card.entering = false
                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            visible: !entry.text
                            elide: Text.ElideRight
                            text: "20, 1h 5m, at " + (card.twelveHour ? "3 pm" : "15:30")
                            color: M3.textOnSurfaceVariant
                            font: entry.font
                        }
                    }
                }
                PopupButton {
                    tone: "filled"
                    icon: "check"
                    size: Kirigami.Units.gridUnit * 1.4
                    tooltip: card.parseTime(entry.text) > 0 ? "Start" : "Set"
                    enabled: card.valid
                    onClicked: card.submitCustom()
                }
                PopupButton {
                    tone: "tonal"
                    icon: "close"
                    size: Kirigami.Units.gridUnit * 1.4
                    tooltip: "Cancel"
                    onClicked: card.entering = false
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
