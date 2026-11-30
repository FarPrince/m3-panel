// Settings page of the M3 dock.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasma5support as P5Support

KCM.SimpleKCM {
    id: page
    property var cfg_launchers: []
    property alias cfg_iconScale: iconScale.value
    property alias cfg_currentDesktopOnly: currentDesktopOnly.checked
    property alias cfg_currentActivityOnly: currentActivityOnly.checked
    property alias cfg_currentScreenOnly: currentScreenOnly.checked
    property alias cfg_separator: separator.checked
    property alias cfg_separatorSize: separatorSize.value
    property alias cfg_limitLength: limitLength.checked
    property alias cfg_maxLength: maxLength.value
    property alias cfg_previews: previews.checked
    property alias cfg_windowView: windowView.checked

    // A note under a setting, in the page's secondary text.
    component Hint: QQC2.Label {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 22
        wrapMode: Text.Wrap
        opacity: 0.7
    }

    // Reads (never writes) the pins of KDE's own task manager. It looks in the
    // current panel layout first, then in the newest copy of it under
    // ~/Downloads/panel-backup-*/ (made before the M3 dock replaced it), and
    // prints "<file>|<launchers>".
    readonly property string importCommand: "for f in \"${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc\" "
        + "$(ls -t \"$HOME\"/Downloads/panel-backup-*/plasma-org.kde.plasma.desktop-appletsrc* 2>/dev/null); do "
        + "l=$(awk '/^\\[.*\\]$/{g=$0} "
        + "/^plugin=org.kde.plasma.(icontasks|taskmanager)$/{a[g \"[Configuration][General]\"]=1} "
        + "/^launchers=/{l[g]=substr($0,11)} "
        + "END{for(k in l) if(k in a){print l[k]; exit}}' \"$f\"); "
        + "if [ -n \"$l\" ]; then echo \"$f|$l\"; break; fi; done"

    P5Support.DataSource {
        id: exec
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            const line = String(data.stdout || "").trim();
            const bar = line.indexOf("|");
            if (bar > 0 && line.length > bar + 1) {
                const from = line.slice(0, bar);
                page.cfg_launchers = line.slice(bar + 1).split(",").filter(s => s);
                importStatus.text = page.cfg_launchers.length + " pins copied"
                    + (from.indexOf("panel-backup") >= 0 ? " from your panel backup" : "") + ". Apply to keep them.";
            } else {
                importStatus.text = "KDE's task manager isn't on a panel, and no panel backup has one.";
            }
        }
    }

    Kirigami.FormLayout {
        ColumnLayout {
            Kirigami.FormData.label: "Pinned apps:"
            Layout.fillWidth: true
            QQC2.TextArea {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 22
                Layout.preferredHeight: Kirigami.Units.gridUnit * 7
                text: page.cfg_launchers.join("\n")
                onEditingFinished: page.cfg_launchers = text.split("\n").map(s => s.trim()).filter(s => s)
                font.family: "monospace"
            }
            Hint {
                text: "One per line. Right-click an app in the dock to pin or unpin it, and drag pinned apps to reorder them."
            }
            RowLayout {
                QQC2.Button {
                    text: "Copy pins from KDE's task manager"
                    icon.name: "edit-copy"
                    onClicked: exec.connectSource(page.importCommand)
                }
                QQC2.Label { id: importStatus; opacity: 0.7 }
            }
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.SpinBox {
            id: iconScale
            Kirigami.FormData.label: "Icon size:"
            from: 40; to: 90; stepSize: 2
            textFromValue: v => v + "%"
            valueFromText: t => parseInt(t)
        }
        QQC2.CheckBox { id: separator; text: "Gap between pinned and other apps" }
        QQC2.SpinBox {
            id: separatorSize
            Kirigami.FormData.label: "Gap size:"
            enabled: separator.checked
            // A share of the pill's content size, so the gap scales with the panel.
            from: 5; to: 300; stepSize: 5
            textFromValue: v => v + "%"
            valueFromText: t => parseInt(t)
        }
        RowLayout {
            Kirigami.FormData.label: "Length:"
            QQC2.CheckBox { id: limitLength; text: "At most" }
            QQC2.SpinBox {
                id: maxLength
                enabled: limitLength.checked
                from: 10; to: 100; stepSize: 5
                textFromValue: v => v + "%"
                valueFromText: t => parseInt(t)
            }
            QQC2.Label { text: "of the screen"; enabled: limitLength.checked }
        }
        Hint {
            text: "With many apps open, the icons shrink to keep the dock within this length, down to half their size."
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.CheckBox { id: previews; Kirigami.FormData.label: "Windows:"; text: "Show previews on hover" }
        QQC2.CheckBox { id: windowView; text: "Clicking an app with several windows shows them all" }
        Hint {
            text: windowView.checked ? "Uses KWin's Window View. If that effect is off, clicks cycle through the windows instead."
                                     : "Each click brings the app's next window forward."
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.CheckBox { id: currentDesktopOnly; Kirigami.FormData.label: "Show windows from:"; text: "Current desktop only" }
        QQC2.CheckBox { id: currentActivityOnly; text: "Current activity only" }
        QQC2.CheckBox { id: currentScreenOnly; text: "This screen only" }
    }
}
