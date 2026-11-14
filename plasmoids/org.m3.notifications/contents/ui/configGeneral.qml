// Settings page of the M3 notifications bell.
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_showCount: showCount.checked
    property alias cfg_limit: limit.value

    Kirigami.FormLayout {
        QQC2.CheckBox { id: showCount; Kirigami.FormData.label: "Bell:"; text: "Show the unread count (otherwise a dot)" }
        QQC2.SpinBox { id: limit; Kirigami.FormData.label: "Keep in the list:"; from: 5; to: 200 }
        QQC2.Button {
            Kirigami.FormData.label: "Popups and sounds:"
            text: "Open notification settings"
            icon.name: "preferences-desktop-notification-bell"
            onClicked: KCM.KCMLauncher.openSystemSettings("kcm_notifications")
        }
    }
}
