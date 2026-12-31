// M3 Expressive weather for a Plasma panel, after the m3-widgets weather
// card: the condition icon and temperature on the panel; click for the
// scalloped badge, the next 24 hours and the week, any day of which can be
// clicked for its own hours. Data comes from
// Open-Meteo (no key, no account). There is no default place: until one is
// chosen in the settings the pill offers to pick one.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import "common"

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property var cfg: Plasmoid.configuration
    preferredRepresentation: compactRepresentation

    readonly property real thickness: Plasmoid.formFactor === PlasmaCore.Types.Planar
        ? Kirigami.Units.gridUnit * 2.2 : vertical ? width : height
    readonly property real slot: M3.slot(thickness)
    readonly property real pt: Kirigami.Theme.defaultFont.pointSize

    readonly property bool hasPlace: cfg.place !== ""
    readonly property var now: weather.current
    function deg(t) { return Math.round(t) + "°"; }
    // "Rain from 14:00 to 16:00", "Snow until 9:00".
    readonly property string rainText: {
        const r = weather.nextRain;
        if (!r) return "";
        if (r.falling) return r.kind + (r.end ? " until " + M3.timeText(r.end) : " for the rest of the day");
        return r.kind + " from " + M3.timeText(r.time) + (r.end ? " to " + M3.timeText(r.end) : "");
    }
    // In the pill only shortly before it starts; once it falls, the condition icon says so.
    readonly property bool rainSoon: cfg.showRain && !!now && !!weather.nextRain && !weather.nextRain.falling
        && weather.nextRain.start - weather.clock <= 3 * 3600000
    function configure() { Plasmoid.internalAction("configure").trigger(); }

    // Material's tertiary roles, a sixth of the colour wheel on from the
    // accent, for the badge and rain bars (common/M3 only has the primary).
    readonly property real tertiaryHue: (M3.hue + 1 / 6) % 1
    readonly property color tertiary: Qt.hsla(tertiaryHue, M3.sat, 0.8, 1)
    readonly property color tertiaryContainer: Qt.hsla(tertiaryHue, M3.sat, 0.3, 1)
    readonly property color textOnTertiaryContainer: Qt.hsla(tertiaryHue, M3.sat, 0.9, 1)

    WeatherSource {
        id: weather
        enabled: root.hasPlace
        latitude: root.cfg.latitude
        longitude: root.cfg.longitude
        imperial: root.cfg.units === "imperial"
    }

    toolTipMainText: !hasPlace ? "Weather" : now ? deg(now.temp) + " " + weather.label(now.code, now.isDay) : cfg.place
    toolTipSubText: !hasPlace ? "Click to choose a place"
        : now ? cfg.place + (weather.today ? "\nHigh " + deg(weather.today.max) + ", low " + deg(weather.today.min) : "")
                + (rainText ? "\n" + rainText : "")
                + (weather.error ? "\n" + weather.error + " (showing the last reading)" : "")
        : weather.error || "Loading…"

    // ---- panel ----------------------------------------------------------------

    compactRepresentation: Item {
        implicitWidth: pill.implicitWidth
        implicitHeight: pill.implicitHeight
        Layout.preferredWidth: root.vertical ? -1 : implicitWidth
        Layout.preferredHeight: root.vertical ? implicitHeight : -1
        Layout.minimumWidth: root.vertical ? -1 : Layout.preferredWidth
        Layout.minimumHeight: root.vertical ? Layout.preferredHeight : -1

        Pill {
            id: pill
            anchors.centerIn: parent
            vertical: root.vertical
            thickness: root.slot + 8
            padding: root.vertical ? 4 : 6
            spacing: 4
            color: root.expanded ? M3.containerHigh : area.containsMouse ? Qt.tint(M3.container, M3.hover) : M3.container
            Behavior on color { ColorAnimation { duration: M3.durFast } }

            MIcon {
                width: root.slot
                height: root.slot
                size: root.slot * 0.7
                name: !root.hasPlace ? "add_location_alt" : root.now ? weather.icon(root.now.code, root.now.isDay) : "cloud_sync"
                color: root.now ? M3.textOnSurface : M3.textOnSurfaceVariant
            }
            Text {
                visible: root.hasPlace && !!root.now
                height: root.vertical ? implicitHeight : root.slot
                verticalAlignment: Text.AlignVCenter
                rightPadding: root.vertical ? 0 : 2
                color: M3.textOnSurface
                font.pixelSize: Math.round(root.slot * (root.vertical ? 0.38 : 0.46))
                font.weight: Font.DemiBold
                text: root.now ? root.deg(root.now.temp) : ""
            }
            // An umbrella, and on a horizontal panel the time it's needed from.
            MIcon {
                visible: root.rainSoon
                width: root.vertical ? root.slot : implicitWidth
                height: root.vertical ? implicitHeight : root.slot
                size: root.slot * 0.5
                name: "umbrella"
                color: M3.primary
            }
            Text {
                visible: root.rainSoon && !root.vertical
                height: root.slot
                verticalAlignment: Text.AlignVCenter
                rightPadding: 4
                color: M3.textOnSurfaceVariant
                font.pixelSize: Math.round(root.slot * 0.42)
                text: root.rainSoon ? M3.timeText(weather.nextRain.time) : ""
            }
            Text {
                visible: !root.vertical && root.cfg.showCondition && !!root.now
                height: root.slot
                verticalAlignment: Text.AlignVCenter
                rightPadding: 4
                color: M3.textOnSurfaceVariant
                font.pixelSize: Math.round(root.slot * 0.42)
                text: root.now ? weather.label(root.now.code, root.now.isDay) : ""
            }
        }

        MouseArea {
            id: area
            anchors.fill: pill
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.hasPlace ? root.expanded = !root.expanded : root.configure()
        }
    }

    // ---- popup: the m3-widgets weather card -----------------------------------

    fullRepresentation: Item {
        id: card
        Layout.preferredWidth: Kirigami.Units.gridUnit * 22
        Layout.preferredHeight: Kirigami.Units.gridUnit * (root.cfg.showHourly ? 25 : 14)
        Layout.minimumWidth: Kirigami.Units.gridUnit * 16
        // Room for the header and the days, and the two gaps around the
        // chart (or the filler in its place); the chart takes what is left and
        // draws only what fits in it.
        Layout.minimumHeight: Math.max(Kirigami.Units.gridUnit * 10,
            pad * 2 + header.implicitHeight + facts.implicitHeight + days.implicitHeight + Kirigami.Units.largeSpacing * 3)

        readonly property real pad: Kirigami.Units.gridUnit
        readonly property real badgeSize: Kirigami.Units.gridUnit * 4.5
        readonly property real dayWidth: Kirigami.Units.gridUnit * 2.6
        readonly property int dayCount: Math.min(weather.daily.length, Math.floor((width - pad * 2) / dayWidth))
        readonly property bool showChart: root.cfg.showHourly && weather.hourly.length > 1
        // The day clicked below, or null for today and the next 24 hours. Kept
        // as its date, so a refresh (and midnight) can't change which day it is.
        property string pickedDay
        readonly property var picked: weather.daily.find(d => d.day === pickedDay) || null
        Connections { target: root; function onExpandedChanged() { card.pickedDay = ""; } }

        // Nothing to show yet: say why, and offer the settings when it's the place.
        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width - card.pad * 2
            visible: !root.now
            spacing: Kirigami.Units.largeSpacing
            MIcon {
                Layout.alignment: Qt.AlignHCenter
                name: !root.hasPlace ? "add_location_alt" : weather.error ? "cloud_off" : "cloud_sync"
                size: Kirigami.Units.gridUnit * 2.5
                color: M3.textOnSurfaceVariant
            }
            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                color: M3.textOnSurfaceVariant
                font.pointSize: root.pt * 1.1
                text: !root.hasPlace ? "Choose a place to see its weather" : weather.error || "Loading weather…"
            }
            PopupButton {
                Layout.alignment: Qt.AlignHCenter
                visible: !root.hasPlace || weather.error !== ""
                tone: "tonal"
                icon: root.hasPlace ? "refresh" : "settings"
                text: root.hasPlace ? "Try again" : "Choose a place"
                size: Kirigami.Units.gridUnit * 2.2
                onClicked: root.hasPlace ? weather.refresh() : root.configure()
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: card.pad
            visible: !!root.now
            spacing: Kirigami.Units.largeSpacing

            RowLayout {
                id: header
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing * 1.5

                Item {
                    Layout.preferredWidth: card.badgeSize
                    Layout.preferredHeight: card.badgeSize
                    Scallop { anchors.fill: parent; color: root.tertiaryContainer }
                    MIcon {
                        anchors.centerIn: parent
                        name: root.now ? weather.icon(root.now.code, root.now.isDay) : ""
                        size: card.badgeSize * 0.52
                        color: root.textOnTertiaryContainer
                    }
                }

                Text {
                    id: temp
                    // A new reading rolls in: the old one drops away, the new one rises.
                    readonly property string target: root.now ? root.deg(root.now.temp) : ""
                    property bool rising: true
                    color: M3.textOnSurface
                    font.pointSize: root.pt * 3.6
                    font.weight: Font.Bold
                    text: target
                    transform: Translate { id: roll }
                    onTargetChanged: {
                        if (text === "" || target === "") { text = target; return; }
                        rising = parseInt(target) > parseInt(text);
                        rollAnim.restart();
                    }
                    SequentialAnimation {
                        id: rollAnim
                        ParallelAnimation {
                            NumberAnimation { target: roll; property: "y"; to: temp.rising ? -14 : 14; duration: M3.durFast; easing.type: Easing.InCubic }
                            NumberAnimation { target: temp; property: "opacity"; to: 0; duration: M3.durFast }
                        }
                        ScriptAction { script: { temp.text = temp.target; roll.y = temp.rising ? 14 : -14; } }
                        ParallelAnimation {
                            NumberAnimation { target: roll; property: "y"; to: 0; duration: M3.durMedium; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatial }
                            NumberAnimation { target: temp; property: "opacity"; to: 1; duration: M3.durMedium }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        Layout.fillWidth: true
                        text: root.now ? weather.label(root.now.code, root.now.isDay) : ""
                        color: M3.textOnSurface
                        font.pointSize: root.pt * 1.15
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.cfg.place
                        color: M3.textOnSurfaceVariant
                        font.pointSize: root.pt * 0.9
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        color: M3.textOnSurfaceVariant
                        font.pointSize: root.pt * 0.9
                        elide: Text.ElideRight
                        text: root.now ? "Feels " + root.deg(root.now.feels) + " · " + Math.round(root.now.wind) + " " + weather.windUnit : ""
                    }
                    Text {
                        Layout.fillWidth: true
                        visible: weather.error !== ""
                        text: weather.error + ", showing " + M3.timeText(weather.updated)
                        color: M3.error
                        font.pointSize: root.pt * 0.85
                        elide: Text.ElideRight
                    }
                }
            }

            // Rain ahead, the sun's times and the day's highest UV index, for
            // today or the picked day.
            RowLayout {
                id: facts
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing
                readonly property var day: card.picked || weather.today
                component Fact: Row {
                    property string icon
                    property string label
                    spacing: 4
                    MIcon { anchors.verticalCenter: parent.verticalCenter; name: parent.icon; size: root.pt * 1.5; color: M3.primary }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: parent.label; color: M3.textOnSurfaceVariant; font.pointSize: root.pt * 0.9 }
                }
                Fact { icon: "umbrella"; label: !card.picked ? root.rainText || "Dry for 12 hours"
                    : card.picked.pop > 0 ? weather.precipKind(card.picked.code, 0, 0) + " " + Math.round(card.picked.pop) + "%" : "Dry" }
                Item { Layout.fillWidth: true }
                Fact {
                    visible: !!facts.day && !!facts.day.sunrise && !!facts.day.sunset
                    icon: "wb_twilight"
                    label: visible ? M3.timeText(facts.day.sunrise) + " – " + M3.timeText(facts.day.sunset) : ""
                }
                Fact {
                    visible: !!facts.day && facts.day.uv >= 0
                    icon: "light_mode"
                    label: visible ? "UV " + Math.round(facts.day.uv) : ""
                }
            }

            HourlyChart {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: card.showChart
                points: card.picked ? weather.hours.filter(h => h.day === card.pickedDay) : weather.hourly
                source: weather
                active: root.expanded
                rain: root.tertiary
            }
            Item { Layout.fillHeight: true; visible: !card.showChart }

            // Even columns across the card, as many days as fit. Click one for
            // its hours in the chart, and again (or today) to go back.
            Row {
                id: days
                Layout.fillWidth: true
                Repeater {
                    model: weather.daily.slice(0, card.dayCount)
                    Item {
                        id: day
                        required property var modelData
                        required property int index
                        readonly property bool isToday: !!weather.today && modelData.day === weather.today.day
                        readonly property bool picked: card.picked ? card.pickedDay === modelData.day : false
                        width: days.width / Math.max(1, card.dayCount)
                        implicitHeight: column.implicitHeight + Kirigami.Units.smallSpacing * 2
                        Rectangle {
                            anchors.fill: parent
                            radius: Kirigami.Units.gridUnit * 0.75
                            color: day.picked ? M3.primaryContainer : dayArea.containsMouse ? M3.hover : "transparent"
                            Behavior on color { ColorAnimation { duration: M3.durFast } }
                        }
                        ColumnLayout {
                            id: column
                            anchors.centerIn: parent
                            spacing: 3
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: day.isToday ? "Today" : Qt.formatDate(day.modelData.date, "ddd")
                                color: day.picked ? M3.textOnPrimaryContainer : day.isToday ? M3.primary : M3.textOnSurfaceVariant
                                font.pointSize: root.pt * 0.8
                                font.weight: day.isToday ? Font.Bold : Font.Medium
                            }
                            MIcon {
                                Layout.alignment: Qt.AlignHCenter
                                name: weather.icon(day.modelData.code, true)
                                size: Kirigami.Units.gridUnit * 1.3
                                color: day.picked ? M3.textOnPrimaryContainer : M3.textOnSurface
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: root.deg(day.modelData.max)
                                color: day.picked ? M3.textOnPrimaryContainer : M3.textOnSurface
                                font.pointSize: root.pt
                                font.weight: Font.Medium
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: root.deg(day.modelData.min)
                                color: day.picked ? M3.textOnPrimaryContainer : M3.textOnSurfaceVariant
                                font.pointSize: root.pt * 0.85
                            }
                        }
                        MouseArea {
                            id: dayArea
                            anchors.fill: parent
                            enabled: card.showChart
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: card.pickedDay = day.isToday || day.picked ? "" : day.modelData.day
                        }
                    }
                }
            }
        }
    }
}
