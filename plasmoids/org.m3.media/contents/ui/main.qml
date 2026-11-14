// M3 Expressive now-playing pill for a Plasma panel, after caelestia's bar
// media: round album art, the title, and play/pause. Scroll skips tracks;
// clicking the art or title opens KDE's Media Player widget.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.private.mpris as Mpris
import org.kde.kirigami as Kirigami
import "common"

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property var cfg: Plasmoid.configuration
    preferredRepresentation: fullRepresentation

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

    // Clicking opens KDE's Media Player widget from the tray; without one,
    // it raises the player's window.
    TrayPopups { id: trayPopups }
    function openPopup() {
        trayPopups.open("media", () => { if (root.hasPlayer && root.player.canRaise) root.player.Raise(); });
    }

    toolTipMainText: hasPlayer ? title : "No media playing"
    toolTipSubText: hasPlayer ? [artist, player.album].filter(s => s).join(" — ") : ""

    fullRepresentation: Item {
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

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                property real acc: 0
                onWheel: event => {
                    if (!root.hasPlayer) return;
                    acc += event.angleDelta.y || -event.angleDelta.x;
                    if (acc >= 120 && root.player.canGoPrevious) { root.player.Previous(); acc = 0; }
                    else if (acc <= -120 && root.player.canGoNext) { root.player.Next(); acc = 0; }
                }
            }

            // Album art, round, turning slowly while music plays.
            Item {
                width: root.slot
                height: root.slot
                scale: root.artScale
                MouseArea {
                    anchors.fill: parent
                    z: 1
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openPopup()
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
                    id: art
                    anchors.fill: parent
                    radius: width / 2
                    source: root.hasPlayer ? root.player.artUrl || "" : ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(width * 2, height * 2)
                    visible: status === Image.Ready
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 300 } }
                    color: "transparent"
                    RotationAnimator on rotation {
                        from: 0; to: 360; duration: 20000
                        loops: Animation.Infinite
                        running: root.playing && art.visible
                    }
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
                    else root.openPopup();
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
}
