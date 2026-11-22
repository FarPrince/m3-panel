// The next 24 hours: a smooth temperature curve over rain-chance bars. Every
// few hours (as many columns as fit) a column shows the condition icon above
// the curve and the chance and amount of rain, the wind and the hour below it.
// Pointing at the chart picks one hour and spells it out on the line above, so
// every hour's condition ("Light rain", "Sunny") can be read, not just the
// labelled ones. The canvas only repaints when the data, colours, size or the
// picked hour change.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "common"

Item {
    id: chart

    property var points: []
    property var source              // the WeatherSource, for labels and units
    property color line: M3.primary
    property color fill: M3.primaryContainer
    property color rain
    property color label: M3.textOnSurfaceVariant

    readonly property real gu: Kirigami.Units.gridUnit
    readonly property int fontPx: Math.round(gu * 0.62)
    readonly property int count: points ? points.length : 0
    readonly property real step: count > 0 ? width / count : 0
    // Label every n-th hour, the smallest n whose columns are wide enough
    // for "0.4 mm" and "14 ↑".
    readonly property int stride: {
        const s = [1, 2, 3, 4, 6].find(n => n * step >= gu * 2.6);
        return s || 6;
    }
    function xOf(i) { return (i + 0.5) * step; }

    // -1 while nothing is pointed at; the readout then shows the first hour.
    property int picked: -1
    readonly property int shown: picked >= 0 && picked < count ? picked : 0
    readonly property var cur: count > 0 ? points[shown] : null

    // Row heights, shared by the canvas (which draws in the band between the
    // icons and the columns' bottom stacks) and the columns.
    readonly property real readoutH: fontPx * 1.9
    readonly property real iconH: gu * 1.2
    readonly property real rainH: fontPx * 2.3
    readonly property real windH: gu * 1.0
    readonly property real hourH: fontPx * 1.5
    readonly property real bandTop: readoutH + iconH + fontPx + 6
    readonly property real bandBottom: height - rainH - windH - hourH - 4

    function hh(h) { return (h < 10 ? "0" : "") + h; }
    function amount(v) {
        if (!(v > 0)) return "";
        const imperial = source && source.imperial;
        // Open-Meteo rounds to 0.1 mm / 0.01 in; less than that reads as a trace.
        return imperial ? (v < 0.01 ? "<0.01" : v.toFixed(2)) + " in" : (v < 0.1 ? "<0.1" : v.toFixed(1)) + " mm";
    }
    function compass(deg) {
        return ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][Math.round(((deg % 360) + 360) % 360 / 45) % 8];
    }

    // ---- readout ------------------------------------------------------------

    RowLayout {
        id: readout
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: chart.readoutH
        spacing: Kirigami.Units.smallSpacing * 2
        Text {
            text: !chart.cur ? "" : (chart.picked < 0 ? "Now" : chart.hh(chart.cur.hour) + ":00")
                + " · " + (chart.source ? chart.source.label(chart.cur.code, chart.cur.isDay) : "")
            color: M3.textOnSurface
            font.pixelSize: Math.round(chart.fontPx * 1.15)
            font.weight: Font.Medium
        }
        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideLeft
            color: chart.label
            font.pixelSize: Math.round(chart.fontPx * 1.1)
            text: {
                const c = chart.cur;
                if (!c || !chart.source) return "";
                const a = chart.amount(c.precip);
                return Math.round(c.temp) + "°  ·  Rain " + Math.round(c.pop) + "%" + (a ? ", " + a : "")
                    + "  ·  Wind " + Math.round(c.wind) + " " + chart.source.windUnit + " " + chart.compass(c.windDir);
            }
        }
    }

    // ---- curve and bars -----------------------------------------------------

    Canvas {
        id: canvas
        anchors.fill: parent

        Connections {
            target: chart
            function onPointsChanged() { canvas.requestPaint(); }
            function onLineChanged() { canvas.requestPaint(); }
            function onFillChanged() { canvas.requestPaint(); }
            function onRainChanged() { canvas.requestPaint(); }
            function onLabelChanged() { canvas.requestPaint(); }
            function onPickedChanged() { canvas.requestPaint(); }
            function onStrideChanged() { canvas.requestPaint(); }
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d"), p = chart.points, w = width;
            ctx.reset();
            const top = chart.bandTop, bottom = chart.bandBottom;
            if (!p || p.length < 2 || bottom - top < 20) return;
            const x = i => chart.xOf(i);
            const temps = p.map(v => v.temp), lo = Math.min.apply(null, temps), hi = Math.max.apply(null, temps);
            const y = t => bottom - 6 - (hi === lo ? 0.5 : (t - lo) / (hi - lo)) * (bottom - top - 12);
            const step = chart.step;

            // Rain-chance bars, from the bottom of the band.
            const r = chart.rain;
            p.forEach((v, i) => {
                if (v.pop <= 0) return;
                const bh = v.pop / 100 * (bottom - top) * 0.6;
                ctx.fillStyle = Qt.rgba(r.r, r.g, r.b, i === chart.picked ? 0.75 : 0.45);
                ctx.fillRect(x(i) - step * 0.3, bottom - bh, step * 0.6, bh);
            });

            // The curve runs edge to edge: flat from the edges to the first and
            // last hours' centres.
            const curve = () => {
                ctx.moveTo(0, y(p[0].temp));
                ctx.lineTo(x(0), y(p[0].temp));
                for (let i = 1; i < p.length; i++) {
                    const x0 = x(i - 1), x1 = x(i), mx = (x0 + x1) / 2;
                    ctx.bezierCurveTo(mx, y(p[i - 1].temp), mx, y(p[i].temp), x1, y(p[i].temp));
                }
                ctx.lineTo(w, y(p[p.length - 1].temp));
            };
            ctx.beginPath(); curve(); ctx.lineTo(w, bottom); ctx.lineTo(0, bottom); ctx.closePath();
            ctx.fillStyle = Qt.rgba(chart.fill.r, chart.fill.g, chart.fill.b, 0.55); ctx.fill();
            ctx.beginPath(); curve();
            ctx.strokeStyle = chart.line; ctx.lineWidth = 3; ctx.lineCap = "round"; ctx.stroke();

            // The picked hour: a guide down the column and a dot on the curve.
            if (chart.picked >= 0 && chart.picked < p.length) {
                const px = x(chart.picked), py = y(p[chart.picked].temp), l = chart.label;
                ctx.strokeStyle = Qt.rgba(l.r, l.g, l.b, 0.35); ctx.lineWidth = 1;
                ctx.beginPath(); ctx.moveTo(px, chart.readoutH); ctx.lineTo(px, bottom); ctx.stroke();
                ctx.fillStyle = chart.line;
                ctx.beginPath(); ctx.arc(px, py, 5, 0, Math.PI * 2); ctx.fill();
            }

            ctx.fillStyle = chart.label;
            ctx.textAlign = "center";
            ctx.font = chart.fontPx + "px '" + Kirigami.Theme.defaultFont.family + "'";
            for (let i = 0; i < p.length; i += chart.stride)
                ctx.fillText(Math.round(p[i].temp) + "°", x(i), y(p[i].temp) - 8);
        }
    }

    // ---- labelled columns ---------------------------------------------------

    Repeater {
        model: chart.count > 1 ? Math.ceil(chart.count / chart.stride) : 0
        Item {
            id: col
            required property int index
            readonly property int at: index * chart.stride
            readonly property var v: chart.points[at] || ({})
            readonly property bool picked: chart.picked === at
            width: chart.step * chart.stride
            height: chart.height
            x: chart.xOf(at) - width / 2

            MIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                y: chart.readoutH
                width: parent.width
                height: chart.iconH
                size: chart.iconH * 0.85
                name: chart.source ? chart.source.icon(col.v.code, col.v.isDay) : ""
                color: col.picked ? M3.textOnSurface : chart.label
            }

            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: chart.bandBottom + 4
                width: parent.width

                // Chance of rain, and the amount when there is any.
                Item {
                    width: parent.width
                    height: chart.rainH
                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            // A dry hour shows a dash, so the rainy ones stand out.
                            text: col.v.pop > 0 ? Math.round(col.v.pop) + "%" : "–"
                            color: col.v.pop > 0 ? chart.rain : chart.label
                            font.pixelSize: chart.fontPx
                            font.weight: col.v.pop > 0 ? Font.DemiBold : Font.Normal
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: chart.amount(col.v.precip)
                            color: chart.label
                            font.pixelSize: Math.round(chart.fontPx * 0.9)
                        }
                    }
                }

                // Wind: speed, with an arrow pointing where it blows to (the
                // reported direction is where it comes from).
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: chart.windH
                    spacing: 1
                    MIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "navigation"
                        size: chart.fontPx * 1.15
                        rotation: (col.v.windDir || 0) + 180
                        color: chart.label
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Math.round(col.v.wind || 0)
                        color: chart.label
                        font.pixelSize: chart.fontPx
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: chart.hourH
                    verticalAlignment: Text.AlignBottom
                    text: chart.hh(col.v.hour || 0)
                    color: col.picked ? M3.textOnSurface : chart.label
                    font.pixelSize: chart.fontPx
                    font.weight: col.picked ? Font.DemiBold : Font.Normal
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        anchors.topMargin: chart.readoutH
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        function pick(mx) { chart.picked = chart.step > 0 ? Math.max(0, Math.min(chart.count - 1, Math.floor(mx / chart.step))) : -1; }
        onPositionChanged: mouse => pick(mouse.x)
        onEntered: pick(mouseX)
        onExited: chart.picked = -1
    }
}
