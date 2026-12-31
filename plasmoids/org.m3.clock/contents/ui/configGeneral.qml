// Settings page of the M3 clock.
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.plasma.plasma5support as P5Support

KCM.SimpleKCM {
    property alias cfg_showDate: showDate.checked
    property alias cfg_showSeconds: showSeconds.checked
    property alias cfg_hourFormat: hourFormat.currentIndex
    property alias cfg_showIcon: showIcon.checked
    property alias cfg_showTimer: showTimer.checked
    property string cfg_view
    property int cfg_timerSeconds
    property alias cfg_timerSound: timerSound.checked
    property alias cfg_timerQuiet: timerQuiet.checked
    property alias cfg_showWeekNumbers: showWeekNumbers.checked
    property alias cfg_showNextEvent: showNextEvent.checked
    property alias cfg_nextEventLead: nextEventLead.value
    // timerState has no cfg_ property on purpose: this page would write back the
    // copy it opened with and undo a timer started in the meantime.
    property var cfg_calendarPlugins: []
    property var cfg_timeZones: []

    // Every zone Plasma's time engine knows, for the search below.
    P5Support.DataSource { id: timeEngine; engine: "time" }
    readonly property var allZones: (timeEngine.sources || []).filter(z => z.indexOf("/") > 0).sort()
    function addZone(z) {
        if (z && cfg_timeZones.indexOf(z) < 0) cfg_timeZones = cfg_timeZones.concat([z]);
    }
    function removeZone(z) { cfg_timeZones = cfg_timeZones.filter(x => x !== z); }

    readonly property var pluginNames: [
        { id: "pimevents", name: "PIM events (Akonadi, Google via Merkuro)" },
        { id: "holidaysevents", name: "Holidays" },
        { id: "astronomicalevents", name: "Astronomical events" },
        { id: "alternatecalendar", name: "Alternate calendar" }
    ]

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: hourFormat
            Kirigami.FormData.label: "Hours:"
            model: ["Follow the locale", "24-hour", "12-hour"]
        }
        QQC2.CheckBox { id: showSeconds; text: "Show seconds" }
        QQC2.CheckBox { id: showDate; Kirigami.FormData.label: "Show:"; text: "Weekday and date" }
        QQC2.CheckBox { id: showIcon; text: "Calendar icon" }
        QQC2.CheckBox { id: showNextEvent; text: "Next event, before it starts (loads your calendars at login)" }
        QQC2.SpinBox {
            id: nextEventLead
            enabled: showNextEvent.checked
            from: 5; to: 720; stepSize: 5
            textFromValue: v => v + " min before"
            valueFromText: t => parseInt(t)
        }

        Item { Kirigami.FormData.isSection: true }

        ColumnLayout {
            Kirigami.FormData.label: "Other time zones:"
            Layout.preferredWidth: Kirigami.Units.gridUnit * 20
            Repeater {
                model: cfg_timeZones
                RowLayout {
                    required property string modelData
                    QQC2.Label { Layout.fillWidth: true; text: modelData.replace(/_/g, " ") }
                    QQC2.ToolButton { icon.name: "list-remove"; onClicked: removeZone(modelData) }
                }
            }
            QQC2.Label {
                visible: cfg_timeZones.length === 0
                opacity: 0.7
                text: "None yet. Search to add one."
            }
            Kirigami.SearchField {
                id: zoneSearch
                Layout.fillWidth: true
                placeholderText: "Search zones (city or region)…"
            }
            ListView {
                id: matches
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(contentHeight, Kirigami.Units.gridUnit * 8)
                visible: zoneSearch.text.length > 0
                clip: true
                model: {
                    const q = zoneSearch.text.toLowerCase().replace(/ /g, "_");
                    return q ? allZones.filter(z => z.toLowerCase().indexOf(q) >= 0 && cfg_timeZones.indexOf(z) < 0).slice(0, 40) : [];
                }
                delegate: QQC2.ItemDelegate {
                    required property string modelData
                    width: ListView.view.width
                    text: modelData.replace(/_/g, " ")
                    icon.name: "list-add"
                    onClicked: { addZone(modelData); zoneSearch.text = ""; }
                }
            }
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.CheckBox { id: showTimer; Kirigami.FormData.label: "Popup:"; text: "Timer on the side rail" }
        QQC2.CheckBox { id: timerSound; text: "Ring when the timer ends" }
        QQC2.CheckBox { id: timerQuiet; text: "Do Not Disturb while the timer runs" }
        QQC2.CheckBox { id: showWeekNumbers; text: "Week numbers in the month" }
        Repeater {
            model: pluginNames
            QQC2.CheckBox {
                required property var modelData
                required property int index
                Kirigami.FormData.label: index === 0 ? "Events from:" : ""
                text: modelData.name
                checked: cfg_calendarPlugins.indexOf(modelData.id) >= 0
                onToggled: {
                    const list = cfg_calendarPlugins.filter(p => p !== modelData.id);
                    if (checked) list.push(modelData.id);
                    cfg_calendarPlugins = list;
                }
            }
        }
    }
}
