// Settings page of the M3 media pill.
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_maxWidth: maxWidth.value
    property alias cfg_showArtist: showArtist.checked
    property alias cfg_skipButtons: skipButtons.checked
    property alias cfg_hideWhenIdle: hideWhenIdle.checked
    property alias cfg_showProgress: showProgress.checked

    Kirigami.FormLayout {
        QQC2.SpinBox {
            id: maxWidth
            Kirigami.FormData.label: "Title width:"
            from: 4; to: 40
            textFromValue: v => v + " units"
            valueFromText: t => parseInt(t)
        }
        QQC2.CheckBox { id: showArtist; text: "Show the artist" }
        QQC2.CheckBox { id: showProgress; text: "Fill the pill as the track plays" }
        QQC2.CheckBox { id: skipButtons; Kirigami.FormData.label: "Buttons:"; text: "Previous and next" }
        QQC2.CheckBox { id: hideWhenIdle; Kirigami.FormData.label: "When nothing plays:"; text: "Hide (still shown while editing the panel)" }
    }
}
