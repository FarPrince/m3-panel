// M3 Expressive now-playing pill for a Plasma panel, after caelestia's bar
// media: round album art, the title, and play/pause. The pill fills with a
// tonal accent as the track plays. Scroll skips tracks; clicking opens a
// popup like the m3-widgets "cover" media player.
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.private.mpris as Mpris
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg
import "common"

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property var cfg: Plasmoid.configuration
    preferredRepresentation: compactRepresentation

    readonly property real thickness: Plasmoid.formFactor === PlasmaCore.Types.Planar
        ? Kirigami.Units.gridUnit * 2.2 : vertical ? width : height
    readonly property real slot: M3.slot(thickness)

    // Row 0 is Plasma's multiplexer, which follows whichever player is playing.
    Mpris.Mpris2Model { id: mpris }
    readonly property var player: mpris.currentPlayer
    readonly property bool hasPlayer: !!player
    readonly property bool playing: hasPlayer && player.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property string title: hasPlayer ? player.track || player.identity || "" : ""
    readonly property string artist: hasPlayer ? player.artist || "" : ""

    // ---- position -------------------------------------------------------------
    // MPRIS only reports the position on seeks and state changes; Plasma's
    // container works out the current one when asked. Once a second is enough:
    // the pill's fill moves a pixel or so per second, and the popup's times
    // show whole seconds.
    readonly property real length: hasPlayer ? player.length || 0 : 0        // µs
    readonly property real position: hasPlayer ? player.position || 0 : 0    // µs
    readonly property real progress: length > 0 ? Math.max(0, Math.min(1, position / length)) : 0
    Timer {
        interval: 1000
        repeat: true
        // Only while the popup shows the time: the pill's fill works the
        // position out from the clock, and seeks and track changes report
        // themselves, so a closed popup needs no D-Bus call every second.
        running: root.playing && root.length > 0 && root.expanded
        onTriggered: root.player.updatePosition()
    }
    // The pill's fill doesn't jump once a second: between position reports
    // it is worked out from the clock, and it ticks as often as the fill's
    // edge moves a quarter pixel (about seven times a second for a song).
    // That is as smooth as the panel can show, without the every-frame
    // redraws a running animation would cost plasmashell.
    readonly property real rate: hasPlayer && player.rate > 0 ? player.rate : 1
    property real fillSpan: 200          // pixels the fill travels, set by the pill
    property real glide: progress
    property real syncedAt: 0
    property real syncedProgress: 0
    function resync() {
        syncedAt = Date.now(); syncedProgress = progress;
        // A report within a pixel of the estimate just becomes the new base
        // (the next tick picks it up); only a seek or new track jumps now.
        if (!playing || Math.abs(progress - glide) * fillSpan >= 1.5) glide = progress;
    }
    onProgressChanged: resync()
    onPlayingChanged: resync()
    onRateChanged: resync()
    // A new track that starts at the position last reported (0, usually)
    // changes nothing above, and the fill carried on from the old track's
    // start, so begin again and ask where the player is.
    onLengthChanged: restartFill()
    function restartFill() {
        resync();
        if (hasPlayer) player.updatePosition();
    }
    Timer {
        // A quarter pixel per tick, but never faster than 24 fps (the same slow
        // clock material-3-expressive-qt uses for its travelling wave).
        interval: Math.max(42, Math.min(1000, root.length / 1000 / root.rate / Math.max(1, root.fillSpan) / 4))
        repeat: true
        running: root.playing && root.length > 0 && root.cfg.showProgress && !root.collapsed
        onTriggered: root.glide = Math.min(1, root.syncedProgress + (Date.now() - root.syncedAt) * 1000 * root.rate / root.length)
    }
    function clockTime(us) {
        const s = Math.max(0, Math.floor(us / 1e6)), h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60);
        const two = n => (n < 10 ? "0" : "") + n;
        return (h > 0 ? h + ":" + two(m) : m) + ":" + two(s % 60);
    }
    function seekTo(fraction) {
        if (hasPlayer && player.canSeek && length > 0)
            player.position = Math.round(fraction * length);
    }
    function cycleLoop() {
        const s = player.loopStatus;
        player.loopStatus = s === Mpris.LoopStatus.None ? Mpris.LoopStatus.Playlist
            : s === Mpris.LoopStatus.Playlist ? Mpris.LoopStatus.Track : Mpris.LoopStatus.None;
    }

    // ---- song change animation ----------------------------------------------------
    // The label shows shownTitle/shownArtist, which follow the player one step
    // behind: the old title slides up and fades, then the new one rises in with
    // M3's spatial overshoot, and the art pops. Pausing or seeking doesn't count.
    readonly property string trackKey: title + "\u0001" + artist
    property string shownTitle: title
    property string shownArtist: artist
    property real labelShift: 0
    property real labelOpacity: 1
    property real artScale: 1
    onTrackKeyChanged: {
        restartFill();
        if (shownTitle === "" || !hasPlayer) { shownTitle = title; shownArtist = artist; return; }
        songChange.restart();
    }
    SequentialAnimation {
        id: songChange
        ParallelAnimation {
            NumberAnimation { target: root; property: "labelShift"; to: -0.5; duration: 160; easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "labelOpacity"; to: 0; duration: 160; easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "artScale"; to: 0.7; duration: 160; easing.type: Easing.InCubic }
        }
        ScriptAction { script: { root.shownTitle = root.title; root.shownArtist = root.artist; root.labelShift = 0.5; } }
        ParallelAnimation {
            NumberAnimation { target: root; property: "labelShift"; to: 0; duration: 450; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatial }
            NumberAnimation { target: root; property: "labelOpacity"; to: 1; duration: 250; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.effects }
            NumberAnimation { target: root; property: "artScale"; to: 1; duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatialFast }
        }
    }

    readonly property bool editMode: Plasmoid.containment && Plasmoid.containment.corona
        ? Plasmoid.containment.corona.editMode === true : false
    readonly property bool idle: !hasPlayer
    readonly property bool collapsed: idle && cfg.hideWhenIdle && !editMode
    // Loaded on the first open and then kept: its task list is filled by the
    // time the popup next opens, instead of being rebuilt empty each time.
    property bool raiserWanted: false
    onExpandedChanged: if (root.expanded) raiserWanted = true
    Loader { id: raiser; active: root.raiserWanted; source: "Raiser.qml" }

    // Nothing to show in the popup: close it if the player quits while it's open.
    onHasPlayerChanged: if (!hasPlayer) expanded = false

    toolTipTextFormat: Text.PlainText    // titles come from web pages too
    toolTipMainText: hasPlayer ? title : "No media playing"
    toolTipSubText: hasPlayer ? [artist, player.album].filter(s => s).join(" — ") : ""

    // ---- panel ----------------------------------------------------------------

    compactRepresentation: Item {
        implicitWidth: root.collapsed ? 0 : pill.implicitWidth
        implicitHeight: root.collapsed ? 0 : pill.implicitHeight
        Layout.preferredWidth: root.vertical ? -1 : implicitWidth
        Layout.preferredHeight: root.vertical ? implicitHeight : -1
        Layout.minimumWidth: root.vertical ? -1 : Layout.preferredWidth
        Layout.minimumHeight: root.vertical ? Layout.preferredHeight : -1
        Layout.maximumWidth: root.vertical ? -1 : Layout.preferredWidth

        Pill {
            id: pill
            anchors.centerIn: parent
            visible: !root.collapsed
            vertical: root.vertical
            thickness: root.slot + 8
            padding: 4
            spacing: 6
            color: root.expanded ? M3.containerHigh : M3.container
            Behavior on color { ColorAnimation { duration: M3.durFast } }
            progress: root.cfg.showProgress && root.length > 0 ? root.glide : -1
            animateProgress: !root.playing
            Binding { target: root; property: "fillSpan"; value: Math.max(1, (root.vertical ? pill.height - pill.width : pill.width - pill.height)) }
            progressColor: Qt.alpha(M3.primary, root.playing ? 0.24 : 0.14)

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                property WheelSteps steps: WheelSteps {}
                onWheel: event => {
                    if (!root.hasPlayer) return;
                    const n = steps.add(event);
                    if (n > 0 && root.player.canGoPrevious) root.player.Previous();
                    else if (n < 0 && root.player.canGoNext) root.player.Next();
                }
            }

            // Album art, round and still.
            Item {
                width: root.slot
                height: root.slot
                scale: root.artScale
                MouseArea {
                    anchors.fill: parent
                    z: 1
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.expanded = !root.expanded
                }
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: M3.primaryContainer
                    MIcon {
                        anchors.centerIn: parent
                        name: root.hasPlayer ? "music_note" : "music_off"
                        size: root.slot * 0.6
                        color: M3.textOnPrimaryContainer
                    }
                }
                Kirigami.ShadowedImage {
                    anchors.fill: parent
                    radius: width / 2
                    source: root.hasPlayer ? root.player.artUrl || "" : ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(width * 2, height * 2)
                    visible: status === Image.Ready
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 300 } }
                    color: "transparent"
                }
            }

            // Title (and artist) on a horizontal panel.
            MouseArea {
                visible: !root.vertical && root.hasPlayer
                width: Math.min(label.implicitWidth, Kirigami.Units.gridUnit * root.cfg.maxWidth)
                height: root.slot
                clip: true
                Behavior on width { NumberAnimation { duration: 450; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatial } }
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                onClicked: m => {
                    if (m.button === Qt.MiddleButton) root.player.PlayPause();
                    else root.expanded = !root.expanded;
                }
                Text {
                    id: label
                    width: parent.width
                    height: parent.height
                    y: root.labelShift * parent.height
                    opacity: root.labelOpacity
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    textFormat: Text.StyledText
                    color: M3.textOnSurface
                    font.pixelSize: Math.round(root.slot * 0.42)
                    font.weight: Font.Medium
                    text: {
                        const esc = s => s.replace(/&/g, "&amp;").replace(/</g, "&lt;");
                        const t = esc(root.shownTitle);
                        return root.cfg.showArtist && root.shownArtist
                            ? t + " <font color=\"" + M3.textOnSurfaceVariant + "\">· " + esc(root.shownArtist) + "</font>" : t;
                    }
                }
            }

            IconButton {
                visible: root.cfg.skipButtons && root.hasPlayer
                size: root.slot
                icon: "skip_previous"
                enabled: root.hasPlayer && root.player.canGoPrevious
                onClicked: root.player.Previous()
            }
            IconButton {
                visible: root.hasPlayer
                size: root.slot
                icon: root.playing ? "pause" : "play_arrow"
                checked: true
                tooltip: root.playing ? "Pause" : "Play"
                onClicked: root.player.PlayPause()
            }
            IconButton {
                visible: root.cfg.skipButtons && root.hasPlayer
                size: root.slot
                icon: "skip_next"
                enabled: root.hasPlayer && root.player.canGoNext
                onClicked: root.player.Next()
            }
        }
    }

    // ---- popup: the m3-widgets cover player -----------------------------------

    fullRepresentation: Item {
        id: full
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        Layout.preferredHeight: Kirigami.Units.gridUnit * 25
        Layout.minimumWidth: Kirigami.Units.gridUnit * 16
        Layout.minimumHeight: Kirigami.Units.gridUnit * 20

        readonly property real pt: Kirigami.Theme.defaultFont.pointSize

        // The art is a card inside the theme's frame, like the content of
        // the other popups, so the frame's own edge shows round it. Its
        // corners take the frame's own radius (the size of the theme's corner
        // piece), so the two curves match whatever the Plasma theme is.
        KSvg.Svg { id: frameSvg; imagePath: "dialogs/background" }
        readonly property real corner: Math.max(0, frameSvg.elementSize("topleft").width)

        ColumnLayout {
            anchors.centerIn: parent
            visible: !root.hasPlayer
            MIcon { Layout.alignment: Qt.AlignHCenter; name: "music_off"; size: Kirigami.Units.gridUnit * 2.5; color: M3.textOnSurfaceVariant }
            Text { Layout.alignment: Qt.AlignHCenter; text: "Nothing playing"; color: M3.textOnSurfaceVariant; font.pointSize: full.pt * 1.1 }
        }

        Item {
            id: cover
            anchors.fill: parent
            visible: root.hasPlayer

            // The art (or, until it's in, a tonal block with a note), faded out
            // towards the bottom through its own alpha, so the text below sits
            // on the popup's real background, not on a grey stand-in.
            Item {
                id: bleed
                anchors.fill: parent
                Item {
                    id: artSource
                    anchors.fill: parent
                    visible: false
                    layer.enabled: true
                    Rectangle {
                        anchors.fill: parent
                        color: M3.primaryContainer
                        opacity: art.status === Image.Ready ? 0 : 1
                        Behavior on opacity { NumberAnimation { duration: M3.durMedium } }
                        MIcon {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: -parent.height * 0.22
                            name: "music_note"
                            size: Math.min(parent.width * 0.3, Kirigami.Units.gridUnit * 5)
                            color: M3.textOnPrimaryContainer
                        }
                    }
                    Image {
                        id: art
                        anchors.fill: parent
                        source: root.hasPlayer ? root.player.artUrl || "" : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize: Qt.size(Math.max(512, width), Math.max(512, height))
                        opacity: status === Image.Ready ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: M3.durMedium } }
                    }
                }
                // Rounded like the popup, and fading out from just above the title.
                Rectangle {
                    id: artMask
                    anchors.fill: parent
                    radius: full.corner
                    visible: false
                    layer.enabled: true
                    gradient: Gradient {
                        GradientStop { position: 0.3; color: "white" }
                        GradientStop { position: 0.62; color: Qt.rgba(1, 1, 1, 0.25) }
                        GradientStop { position: 0.85; color: "transparent" }
                    }
                }
                MultiEffect {
                    anchors.fill: parent
                    source: artSource
                    maskEnabled: true
                    maskSource: artMask
                    // MultiEffect starts the soft edge `spread` below the
                    // threshold: at 0 that range lies below every mask value,
                    // so nothing was masked and the corners stayed square.
                    // 0.5 with a spread of 1 maps the mask's alpha 0..1 onto
                    // a smooth 0..1, keeping both the round corners and the fade.
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }
            }

            // Which player to follow, once there are two or more: "auto" (Plasma's
            // own pick, whichever is playing) and then each player's icon.
            Row {
                id: picker
                anchors { top: parent.top; left: parent.left; margins: Kirigami.Units.largeSpacing }
                visible: players.count > 2
                spacing: Kirigami.Units.smallSpacing
                readonly property real side: Kirigami.Units.gridUnit * 2
                Repeater {
                    id: players
                    model: mpris
                    Rectangle {
                        id: choice
                        required property int index
                        required property string identity
                        required property string iconName
                        required property bool isMultiplexer
                        readonly property bool current: mpris.currentIndex === index
                        width: picker.side
                        height: width
                        radius: width / 2
                        color: current ? M3.primary : Qt.rgba(0, 0, 0, choiceArea.containsMouse ? 0.55 : 0.4)
                        Behavior on color { ColorAnimation { duration: M3.durFast } }
                        MIcon {
                            anchors.centerIn: parent
                            visible: choice.isMultiplexer
                            name: "auto_awesome"
                            size: parent.width * 0.55
                            color: choice.current ? M3.textOnPrimary : "white"
                        }
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            visible: !choice.isMultiplexer
                            width: Math.round(parent.width * 0.6)
                            height: width
                            source: choice.iconName || "emblem-music-symbolic"
                        }
                        MouseArea {
                            id: choiceArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mpris.currentIndex = choice.index
                        }
                        PlasmaCore.ToolTipArea {
                            anchors.fill: parent
                            mainText: choice.isMultiplexer ? "Follow whichever is playing" : choice.identity
                            textFormat: Text.PlainText
                        }
                    }
                }
            }

            // Raise the player's window.
            PopupButton {
                anchors { top: parent.top; right: parent.right; margins: Kirigami.Units.largeSpacing }
                visible: root.hasPlayer && raiser.item !== null && (raiser.item.revision, raiser.item.canRaise(root.player))
                icon: "open_in_new"
                size: Kirigami.Units.gridUnit * 2
                tone: "scrim"
                tooltip: "Open " + (root.hasPlayer ? root.player.identity : "player")
                onClicked: { raiser.item.raise(root.player); root.expanded = false; }
            }

            ColumnLayout {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Kirigami.Units.gridUnit }
                spacing: Kirigami.Units.smallSpacing

                Text {
                    Layout.fillWidth: true
                    text: root.title
                    textFormat: Text.PlainText
                    color: M3.textOnSurface
                    font.pointSize: full.pt * 1.5
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    text: [root.artist, root.hasPlayer ? root.player.album : ""].filter(s => s).join(" — ")
                    textFormat: Text.PlainText
                    color: M3.textOnSurfaceVariant
                    font.pointSize: full.pt
                    elide: Text.ElideRight
                }
                WavyProgress {
                    Layout.fillWidth: true
                    Layout.topMargin: Kirigami.Units.smallSpacing
                    visible: root.length > 0
                    value: root.progress
                    animate: root.playing
                    advance: root.length > 0 ? root.rate * 1e6 / root.length : 0
                    seekable: root.hasPlayer && root.player.canSeek
                    onSeek: f => root.seekTo(f)
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: root.length > 0
                    Text { text: root.clockTime(root.position); color: M3.textOnSurfaceVariant; font.pointSize: full.pt * 0.85; font.features: { "tnum": 1 } }
                    Item { Layout.fillWidth: true }
                    Text { text: root.clockTime(root.length); color: M3.textOnSurfaceVariant; font.pointSize: full.pt * 0.85; font.features: { "tnum": 1 } }
                }

                // Shuffle, previous, play, next, repeat.
                RowLayout {
                    id: controls
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: Kirigami.Units.smallSpacing
                    spacing: Kirigami.Units.largeSpacing
                    readonly property real side: Kirigami.Units.gridUnit * 2.6
                    readonly property real play: Kirigami.Units.gridUnit * 3.2

                    PopupButton {
                        visible: root.hasPlayer && root.player.shuffle !== Mpris.ShuffleStatus.Unknown
                        icon: "shuffle"
                        size: controls.side * 0.85
                        tone: root.hasPlayer && root.player.shuffle === Mpris.ShuffleStatus.On ? "tonal" : "plain"
                        tooltip: "Shuffle"
                        onClicked: root.player.shuffle = root.player.shuffle === Mpris.ShuffleStatus.On ? Mpris.ShuffleStatus.Off : Mpris.ShuffleStatus.On
                    }
                    PopupButton {
                        icon: "skip_previous"; size: controls.side; tone: "tonal"
                        enabled: root.hasPlayer && root.player.canGoPrevious
                        onClicked: root.player.Previous()
                    }
                    // A circle while paused; widens into a rounded rectangle while playing.
                    PopupButton {
                        icon: root.playing ? "pause" : "play_arrow"
                        size: controls.play
                        wide: root.playing ? controls.play * 1.5 : controls.play
                        tone: "filled"
                        enabled: root.hasPlayer && (root.player.canPlay || root.player.canPause)
                        onClicked: root.player.PlayPause()
                    }
                    PopupButton {
                        icon: "skip_next"; size: controls.side; tone: "tonal"
                        enabled: root.hasPlayer && root.player.canGoNext
                        onClicked: root.player.Next()
                    }
                    PopupButton {
                        visible: root.hasPlayer && root.player.loopStatus !== Mpris.LoopStatus.Unknown
                        icon: root.hasPlayer && root.player.loopStatus === Mpris.LoopStatus.Track ? "repeat_one" : "repeat"
                        size: controls.side * 0.85
                        tone: root.hasPlayer && root.player.loopStatus !== Mpris.LoopStatus.None ? "tonal" : "plain"
                        tooltip: "Repeat"
                        onClicked: root.cycleLoop()
                    }
                }
            }
        }
    }
}
