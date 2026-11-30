// Settings page of the M3 launcher button.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_icon: icon.text
    property alias cfg_tint: tint.checked
    property alias cfg_command: command.text

    Kirigami.FormLayout {
        QQC2.TextField {
            id: icon
            Kirigami.FormData.label: "Icon name:"
            placeholderText: "fedora-logo-icon"
        }
        QQC2.CheckBox { id: tint; text: "Draw it in the accent colour (symbolic icons only)" }
        QQC2.TextField {
            id: command
            Kirigami.FormData.label: "Command:"
            Layout.preferredWidth: Kirigami.Units.gridUnit * 20
            placeholderText: "Empty: open the Application Launcher"
        }
        QQC2.Label {
            Layout.preferredWidth: Kirigami.Units.gridUnit * 20
            wrapMode: Text.Wrap
            opacity: 0.7
            text: "With no command, a click opens KDE's Application Launcher, which has to be on a panel. For m3-launcher, enter: m3-launcher toggle"
        }
    }
}
