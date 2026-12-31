// Settings page of the M3 weather pill: the place (searched by name through
// Open-Meteo's geocoding, so no coordinates need typing), units and what the
// pill and popup show.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page

    property string cfg_place
    property real cfg_latitude
    property real cfg_longitude
    property string cfg_units
    property alias cfg_showHourly: showHourly.checked
    property alias cfg_showCondition: showCondition.checked
    property alias cfg_showRain: showRain.checked

    property var results: []
    property string status: ""

    function find() {
        const q = search.text.trim();
        if (q.length < 2) { results = []; status = ""; return; }
        status = "Searching…";
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            if (search.text.trim() !== q) return;      // a newer search is on its way
            let found = [];
            try {
                found = (JSON.parse(xhr.responseText).results || []).map(r => ({
                    name: r.name, detail: [r.admin1, r.country].filter(x => !!x && x !== r.name).join(", "),
                    latitude: r.latitude, longitude: r.longitude }));
            } catch (e) {}
            results = found;
            status = xhr.status !== 200 ? "Search unavailable" : found.length === 0 ? "No place found" : "";
        };
        xhr.open("GET", "https://geocoding-api.open-meteo.com/v1/search?count=6&language=en&name=" + encodeURIComponent(q));
        xhr.send();
    }

    Kirigami.FormLayout {
        QQC2.Label {
            Kirigami.FormData.label: "Place:"
            text: page.cfg_place || "None chosen yet"
            font.weight: Font.DemiBold
        }
        QQC2.TextField {
            id: search
            Layout.preferredWidth: Kirigami.Units.gridUnit * 16
            placeholderText: "Search for a town or city"
            onTextChanged: debounce.restart()
            onAccepted: page.find()
        }
        Timer { id: debounce; interval: 450; onTriggered: page.find() }
        QQC2.Label {
            visible: page.status !== ""
            text: page.status
            opacity: 0.7
        }
        Repeater {
            model: page.results
            QQC2.ItemDelegate {
                required property var modelData
                Layout.preferredWidth: Kirigami.Units.gridUnit * 16
                text: modelData.detail ? modelData.name + " — " + modelData.detail : modelData.name
                onClicked: {
                    page.cfg_place = modelData.name;
                    page.cfg_latitude = modelData.latitude;
                    page.cfg_longitude = modelData.longitude;
                    search.text = "";
                    page.results = [];
                }
            }
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: "Units:"
            textRole: "label"
            valueRole: "key"
            model: [{ key: "metric", label: "°C, km/h" }, { key: "imperial", label: "°F, mph" }]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(page.cfg_units))
            onActivated: page.cfg_units = currentValue
        }
        QQC2.CheckBox { id: showCondition; Kirigami.FormData.label: "Panel:"; text: "Name the condition next to the temperature" }
        QQC2.CheckBox { id: showRain; text: "Say when rain or snow is due within three hours" }
        QQC2.CheckBox { id: showHourly; Kirigami.FormData.label: "Popup:"; text: "Chart the next 24 hours" }
        QQC2.Label {
            Layout.preferredWidth: Kirigami.Units.gridUnit * 16
            wrapMode: Text.Wrap
            opacity: 0.7
            text: "Weather data by Open-Meteo.com. Searches and forecasts go to Open-Meteo with the place's coordinates only."
        }
    }
}
