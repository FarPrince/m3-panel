// Settings page of the M3 notifications bell.
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_showUnread: showUnread.checked

    Kirigami.FormLayout {
        QQC2.CheckBox {
            id: showUnread
            text: "Show the number of unread notifications on the bell"
        }
    }
}
