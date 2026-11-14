// Settings page of the M3 keep-awake toggle.
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_showAppInhibitions: showAppInhibitions.checked

    Kirigami.FormLayout {
        QQC2.CheckBox {
            id: showAppInhibitions
            text: "Tint the cup when an app is blocking sleep by itself"
        }
    }
}
