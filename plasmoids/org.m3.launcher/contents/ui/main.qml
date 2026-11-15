// M3 Expressive launcher button for a Plasma panel, after caelestia's bar OS
// icon: the distribution logo in a round accent button that toggles the M3
// launcher.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import "common"

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property var cfg: Plasmoid.configuration
    preferredRepresentation: fullRepresentation
    toolTipMainText: "Launcher"
    toolTipSubText: "Search apps, files and more"

    readonly property real thickness: Plasmoid.formFactor === PlasmaCore.Types.Planar
        ? Kirigami.Units.gridUnit * 2.2 : vertical ? width : height
    readonly property real slot: M3.slot(thickness)

    // The RPM puts `m3-launcher` on PATH and its `toggle` starts the launcher
    // if needed. Without it, find a running launcher wherever it was started
    // from (Quickshell lists each instance's PID, then its config path) and
    // talk to that one, rather than guessing where its source folder is.
    readonly property string command: cfg.command
        || "if command -v m3-launcher >/dev/null; then m3-launcher toggle; "
         + "else pid=$(qs list --all 2>/dev/null | awk '/Process ID:/ { pid = $3 } "
         + "/Config path:.*m3-launcher/ { print pid; exit }'); "
         + "[ -n \"$pid\" ] && qs ipc --pid \"$pid\" call launcher toggle; fi"

    P5Support.DataSource {
        id: exec
        engine: "executable"
        onNewData: (source, data) => disconnectSource(source)
    }
    // The executable engine ignores a command it is already running, so each
    // click gets a unique (harmless) suffix.
    property int runs: 0
    function launch() { exec.connectSource(command + " #" + (++runs)); }

    fullRepresentation: Item {
        implicitWidth: button.width
        implicitHeight: button.height
        Layout.preferredWidth: root.vertical ? -1 : button.width
        Layout.preferredHeight: root.vertical ? button.height : -1
        Layout.minimumWidth: root.vertical ? -1 : Layout.preferredWidth
        Layout.minimumHeight: root.vertical ? Layout.preferredHeight : -1

        Rectangle {
            id: button
            anchors.centerIn: parent
            width: root.slot + 8
            height: width
            radius: width / 2
            color: mouse.containsMouse ? M3.containerHigh : M3.container
            Behavior on color { ColorAnimation { duration: M3.durFast } }

            Kirigami.Icon {
                anchors.centerIn: parent
                width: Math.round(root.slot * 0.68)
                height: width
                source: root.cfg.icon || "fedora-logo-icon"
                fallback: "start-here-kde-plasma"
                isMask: root.cfg.tint
                color: M3.primary
            }

            // Square-ish on press, round at rest: M3 Expressive's shape morph.
            scale: mouse.pressed ? M3.pressScale : 1
            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatialFast } }
            Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatialFast } }
            states: State { when: mouse.pressed; PropertyChanges { button.radius: button.width * 0.3 } }

            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.launch()
            }
        }
    }
}
