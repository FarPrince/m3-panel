// M3 Expressive clock for a Plasma panel, after caelestia's bar clock: the
// time in heavy Roboto Flex digits on the accent and the date beside it. The
// popup is KDE's own calendar with its event plugins, as in the Digital Clock.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.workspace.calendar as PlasmaCalendar
import org.kde.plasma.plasma5support as P5Support
import "common"

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property var cfg: Plasmoid.configuration

    // ---- time -----------------------------------------------------------------

    property date now: new Date()
    // Fire on the next whole second or minute, so the display never lags the
    // real clock by up to a minute after a wake from sleep.
    Timer {
        id: tick
        running: true
        repeat: false
        interval: 1000
        onTriggered: root.refresh()
    }
    function refresh() {
        now = new Date();
        const ms = cfg.showSeconds ? 1000 - now.getMilliseconds()
                                   : (60 - now.getSeconds()) * 1000 - now.getMilliseconds();
        tick.interval = Math.max(50, ms + 20);
        tick.restart();
    }
    Connections { target: root.cfg; function onShowSecondsChanged() { root.refresh(); } }

    readonly property bool twelveHour: cfg.hourFormat === 2
        || (cfg.hourFormat === 0 && Qt.locale().timeFormat(Locale.ShortFormat).toLowerCase().indexOf("a") >= 0)
    // Qt only formats 12-hour hours when the format also has AP in it.
    readonly property string hours: twelveHour ? Qt.formatTime(now, "h AP").split(" ")[0] : Qt.formatTime(now, "hh")
    readonly property string minutes: Qt.formatTime(now, "mm")
    readonly property string seconds: Qt.formatTime(now, "ss")
    readonly property string ampm: twelveHour ? Qt.formatTime(now, "AP") : ""

    // Roboto Flex is variable, so the digits get a heavy weight that a static
    // panel font doesn't have.
    FontLoader { id: flex; source: Qt.resolvedUrl("common/RobotoFlex.ttf") }
    readonly property string family: flex.status === FontLoader.Ready ? flex.name : Kirigami.Theme.defaultFont.family
    function digitFont(px) {
        return Qt.font({ family: family, pixelSize: Math.round(px), weight: Font.Normal,
                         variableAxes: flex.status === FontLoader.Ready ? { "wght": 700, "wdth": 100 } : {} });
    }

    // ---- other time zones ---------------------------------------------------------

    // Plasma's time engine, as KDE's Digital Clock uses it: each zone's UTC
    // offset (seconds) and city name. Times are worked out from `now`, so the
    // zones tick with the clock.
    P5Support.DataSource {
        id: zones
        engine: "time"
        connectedSources: ["Local"].concat(root.cfg.timeZones || [])
        interval: 60000
        intervalAlignment: P5Support.Types.AlignToMinute
    }
    function zoneInfo(id) {
        const d = zones.data[id], local = zones.data["Local"];
        if (!d || !local) return null;
        const shift = (d["Offset"] - local["Offset"]) * 1000;
        const when = new Date(now.getTime() + shift);
        const hours = shift / 3600000;
        const dayDiff = Math.round((new Date(when.getFullYear(), when.getMonth(), when.getDate())
                                    - new Date(now.getFullYear(), now.getMonth(), now.getDate())) / 86400000);
        return {
            city: String(d["Timezone City"] || id.split("/").pop()).replace(/_/g, " "),
            time: Qt.formatTime(when, twelveHour ? "h:mm AP" : "hh:mm"),
            diff: hours === 0 ? "Same time" : (hours > 0 ? "+" : "−") + Math.abs(hours) + " h",
            day: dayDiff > 0 ? "Tomorrow" : dayDiff < 0 ? "Yesterday" : ""
        };
    }
    readonly property var zoneList: {
        now; zones.data;
        return (cfg.timeZones || []).map(id => zoneInfo(id)).filter(z => z);
    }

    toolTipMainText: Qt.formatTime(now, Qt.locale().timeFormat(Locale.LongFormat))
    toolTipSubText: [Qt.formatDate(now, Qt.locale().dateFormat(Locale.LongFormat))]
        .concat(zoneList.map(z => z.city + "  " + z.time + (z.day ? " (" + z.day.toLowerCase() + ")" : ""))).join("\n")

    // ---- panel ----------------------------------------------------------------

    // On a panel the pill follows its thickness; on the desktop it uses a panel-like size.
    readonly property real thickness: Plasmoid.formFactor === PlasmaCore.Types.Planar ? Kirigami.Units.gridUnit * 2.2 : vertical ? width : height
    readonly property real slot: M3.slot(thickness)

    compactRepresentation: MouseArea {
        id: compact
        implicitWidth: pill.implicitWidth
        implicitHeight: pill.implicitHeight
        Layout.preferredWidth: root.vertical ? -1 : pill.implicitWidth
        Layout.preferredHeight: root.vertical ? pill.implicitHeight : -1
        Layout.minimumWidth: root.vertical ? -1 : Layout.preferredWidth
        Layout.minimumHeight: root.vertical ? Layout.preferredHeight : -1
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.expanded = !root.expanded

        Pill {
            id: pill
            anchors.centerIn: parent
            vertical: root.vertical
            thickness: root.slot + 8
            padding: Math.round(root.slot * 0.4)
            spacing: root.vertical ? 4 : Math.round(root.slot * 0.3)
            color: compact.containsMouse || root.expanded ? M3.containerHigh : M3.container
            Behavior on color { ColorAnimation { duration: M3.durFast } }

            MIcon {
                visible: root.cfg.showIcon
                name: "calendar_month"
                size: root.slot * 0.62
                color: M3.textOnSurface
            }

            // Date: one line on a horizontal panel, weekday over day on a vertical one.
            Text {
                visible: root.cfg.showDate
                text: root.vertical ? Qt.formatDate(root.now, "ddd\nd") : Qt.formatDate(root.now, "ddd d")
                horizontalAlignment: Text.AlignHCenter
                color: M3.textOnSurfaceVariant
                font.family: root.family
                font.pixelSize: Math.round(root.slot * 0.4)
                font.weight: Font.Medium
                lineHeight: 0.9
            }

            // Time: "12:34" in a row, or hours stacked over minutes.
            Text {
                text: root.vertical
                    ? root.hours + "\n" + root.minutes + (root.cfg.showSeconds ? "\n" + root.seconds : "")
                    : root.hours + ":" + root.minutes + (root.cfg.showSeconds ? ":" + root.seconds : "")
                horizontalAlignment: Text.AlignHCenter
                color: M3.textOnSurface
                font: root.digitFont(root.slot * (root.vertical ? 0.5 : 0.56))
                lineHeight: 0.85
            }
            Text {
                visible: root.ampm !== ""
                text: root.ampm
                color: M3.textOnSurfaceVariant
                font.family: root.family
                font.pixelSize: Math.round(root.slot * 0.32)
                font.weight: Font.Medium
            }
        }
    }

    // ---- popup: KDE's calendar ----------------------------------------------------

    // The popup is the calendar KDE's Digital Clock uses (MonthView), with the
    // same event plugins, so Akonadi/Google events show up just as they did
    // there. On the left, the agenda for the selected day.
    fullRepresentation: Item {
        id: full
        readonly property bool agenda: root.cfg.showAgenda
        // KDE's day cells draw an event bar 8 px from their top; it clears the
        // number only when cells are about 55 px tall, so the popup is sized
        // for that (KDE's own clock popup is similar).
        Layout.preferredWidth: Kirigami.Units.gridUnit * (agenda || root.zoneList.length > 0 ? 42 : 24)
        Layout.preferredHeight: Kirigami.Units.gridUnit * 28
        Layout.minimumWidth: Kirigami.Units.gridUnit * (agenda ? 34 : 20)
        Layout.minimumHeight: Kirigami.Units.gridUnit * 26

        PlasmaCalendar.EventPluginsManager {
            id: plugins
            enabledPlugins: root.cfg.calendarPlugins
        }

        Connections {
            target: root
            function onExpandedChanged() { if (root.expanded) monthView.resetToToday(); }
        }

        // Bumped when the plugins deliver events, so the agenda re-reads them.
        property int revision: 0
        Connections {
            target: monthView.daysModel
            function onAgendaUpdated() { full.revision++; }
        }
        readonly property var events: {
            revision;
            const list = monthView.daysModel ? monthView.daysModel.eventsForDate(monthView.currentDate) || [] : [];
            return list.slice().sort((a, b) => (b.isAllDay - a.isAllDay) || (a.startDateTime - b.startDateTime));
        }
        function timeOf(e) {
            if (e.isAllDay) return "All day";
            const f = root.twelveHour ? "h:mm AP" : "hh:mm";
            return Qt.formatTime(e.startDateTime, f) + " – " + Qt.formatTime(e.endDateTime, f);
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.largeSpacing * 2

            ColumnLayout {
                visible: full.agenda || root.zoneList.length > 0
                Layout.fillHeight: true
                Layout.preferredWidth: Kirigami.Units.gridUnit * 15
                Layout.maximumWidth: Kirigami.Units.gridUnit * 15
                spacing: Kirigami.Units.smallSpacing

                Text {
                    text: Qt.formatDate(monthView.currentDate, "dddd, yyyy")
                    color: M3.primary
                    font.family: root.family
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }
                Text {
                    Layout.fillWidth: true
                    text: Qt.formatDate(monthView.currentDate, "d MMMM")
                    color: M3.textOnSurface
                    font: root.digitFont(26)
                    elide: Text.ElideRight
                }

                // Other time zones, one row each.
                ColumnLayout {
                    visible: root.zoneList.length > 0
                    Layout.fillWidth: true
                    Layout.topMargin: Kirigami.Units.smallSpacing
                    spacing: 2
                    Repeater {
                        model: root.zoneList
                        Rectangle {
                            id: zone
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            implicitHeight: zoneRow.implicitHeight + 14
                            // A connected M3 list: big corners outside, small inside.
                            topLeftRadius: zone.index === 0 ? 14 : 4
                            topRightRadius: topLeftRadius
                            bottomLeftRadius: zone.index === root.zoneList.length - 1 ? 14 : 4
                            bottomRightRadius: bottomLeftRadius
                            color: M3.container
                            RowLayout {
                                id: zoneRow
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 8
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    Text {
                                        Layout.fillWidth: true
                                        text: zone.modelData.city
                                        color: M3.textOnSurface
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: [zone.modelData.day, zone.modelData.diff].filter(s => s).join(" · ")
                                        color: M3.textOnSurfaceVariant
                                        font.pixelSize: 11
                                    }
                                }
                                Text {
                                    text: zone.modelData.time
                                    color: M3.primary
                                    font: root.digitFont(18)
                                }
                            }
                        }
                    }
                }

                ListView {
                    id: agendaList
                    visible: full.agenda
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.topMargin: Kirigami.Units.smallSpacing
                    clip: true
                    spacing: 6
                    model: full.events
                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width
                        implicitHeight: eventText.implicitHeight + 16
                        radius: 14
                        color: M3.container
                        Rectangle {
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            width: 4
                            height: parent.height - 16
                            radius: 2
                            color: parent.modelData.eventColor || M3.primary
                        }
                        ColumnLayout {
                            id: eventText
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 20
                            anchors.rightMargin: 10
                            spacing: 1
                            Text {
                                Layout.fillWidth: true
                                text: parent.parent.modelData.title || ""
                                color: M3.textOnSurface
                                font.pixelSize: 14
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }
                            Text {
                                text: full.timeOf(parent.parent.modelData)
                                color: M3.textOnSurfaceVariant
                                font.pixelSize: 12
                            }
                        }
                    }
                    ColumnLayout {
                        anchors.centerIn: parent
                        visible: agendaList.count === 0
                        MIcon {
                            Layout.alignment: Qt.AlignHCenter
                            name: "event_available"
                            size: 40
                            color: M3.textOnSurfaceVariant
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: plugins.enabledPlugins.length > 0 ? "No events" : "No calendars enabled"
                            color: M3.textOnSurfaceVariant
                            font.pixelSize: 13
                        }
                    }
                }
            }

            PlasmaCalendar.MonthView {
                id: monthView
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: Kirigami.Units.gridUnit * 20
                Layout.minimumHeight: Kirigami.Units.gridUnit * 24
                eventPluginsManager: plugins
                today: root.now
                showWeekNumbers: root.cfg.showWeekNumbers
                borderOpacity: 0.25
            }
        }
    }

    Component.onCompleted: refresh()
}
