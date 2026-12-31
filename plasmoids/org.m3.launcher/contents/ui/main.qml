// M3 Expressive launcher button for a Plasma panel, after caelestia's bar OS
// icon: the distribution logo in a round accent button that opens KDE's
// Application Launcher (Kickoff), or runs a command of your choice.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.workspace.dbus as DBus
import org.kde.kirigami as Kirigami
import "common"

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property var cfg: Plasmoid.configuration
    preferredRepresentation: fullRepresentation
    // Plasma only draws a widget's own tooltip around its compact form, which
    // this widget doesn't use, so the button shows its own.
    toolTipMainText: ""
    toolTipSubText: ""

    readonly property real thickness: Plasmoid.formFactor === PlasmaCore.Types.Planar
        ? Kirigami.Units.gridUnit * 2.2 : vertical ? width : height
    readonly property real slot: M3.slot(thickness)

    // With no command set, a click opens KDE's Application Launcher the way
    // the Meta key does: plasmashell's activateLauncherMenu toggles the
    // launcher applet (Kickoff, Kicker or the dashboard) on the screen the
    // pointer is on. That goes through the applet itself rather than a
    // shortcut, so it works whatever keys are bound, but such an applet must
    // be on a panel; its popup opens at its own button.
    function openKickoff() {
        DBus.SessionBus.asyncCall({
            service: "org.kde.plasmashell", path: "/PlasmaShell", iface: "org.kde.PlasmaShell",
            member: "activateLauncherMenu", arguments: []
        });
    }

    // Leaving, on the button's right-click menu. Log out, restart and shut down
    // open KDE's own confirmation screen (its session service, as Kickoff's
    // buttons do), so nothing here ends the session by itself.
    function session(member) {
        DBus.SessionBus.asyncCall({
            service: "org.kde.LogoutPrompt", path: "/LogoutPrompt", iface: "org.kde.LogoutPrompt",
            member: member, arguments: []
        });
    }
    function lockScreen() {
        DBus.SessionBus.asyncCall({
            service: "org.freedesktop.ScreenSaver", path: "/ScreenSaver", iface: "org.freedesktop.ScreenSaver",
            member: "Lock", arguments: []
        });
    }
    Plasmoid.contextualActions: [
        PlasmaCore.Action { text: "Lock Screen"; icon.name: "system-lock-screen"; onTriggered: root.lockScreen() },
        PlasmaCore.Action { text: "Log Out…"; icon.name: "system-log-out"; onTriggered: root.session("promptLogout") },
        PlasmaCore.Action { text: "Restart…"; icon.name: "system-reboot"; onTriggered: root.session("promptReboot") },
        PlasmaCore.Action { text: "Shut Down…"; icon.name: "system-shutdown"; onTriggered: root.session("promptShutDown") }
    ]

    P5Support.DataSource {
        id: exec
        engine: "executable"
        onNewData: (source, data) => disconnectSource(source)
    }
    // The executable engine ignores a command it is already running, so each
    // click gets a unique (harmless) suffix.
    property int runs: 0
    function launch() {
        if (cfg.command) exec.connectSource(cfg.command + " #" + (++runs));
        else openKickoff();
    }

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
            PlasmaCore.ToolTipArea {
                anchors.fill: parent
                mainText: "Launcher"
                subText: root.cfg.command ? "Search apps, files and more" : "Open the Application Launcher"
            }
        }
    }
}
