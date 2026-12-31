// The next 24 hours, or the hours of a picked day: a smooth temperature curve over rain-chance bars. Every
// few hours (as many columns as fit) a column shows the condition icon above
// the curve and the chance and amount of rain, the wind and the hour below it.
// Pointing at the chart picks one hour and spells it out on the line above, so
// every hour's condition ("Light rain", "Sunny") can be read, not just the
// labelled ones. The canvas only repaints when the data, colours or size
// change; the picked hour's guide and dot are separate items, so pointing at
// the chart moves them without redrawing the curve. They glide from hour to
// hour, the dot riding the curve, and the line above slides to the new hour.
// When the chart gets short it drops the wind row first, then the rain row,
// then the icons, and draws nothing once even the curve and hours don't fit
// (`fits`).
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
    // False while the popup is closed. A hidden window doesn't always send the
    // pointer's leave event, so the picked hour is dropped here as well.
    property bool active: true
    onActiveChanged: { if (!active) picked = -1; syncReadout(); }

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
    // The hour the readout shows. It trails `shown` by half a slide, so the
    // text swaps while it is out of sight (see readoutSlide).
    property int readIndex: 0
    readonly property var cur: count > 0 ? points[Math.min(readIndex, count - 1)] : null
    onShownChanged: syncReadout()
    function syncReadout() {
        if (!active) {                       // closed: no one to see a slide
            readoutSlide.stop();
            readIndex = shown;
            readoutShift.x = 0;
            readout.opacity = 1;
            return;
        }
        const d = Math.sign(shown - readIndex);
        // A slide the same way is already under way: it picks up the latest
        // hour when it swaps, or catches up when it finishes.
        if (d === 0 || readoutSlide.running && readoutSlide.dir === d) return;
        readoutSlide.dir = d;
        readoutSlide.restart();
    }

    // Where the guide and dot are, in hours: eases to the picked hour, so
    // they glide rather than jump. A fresh pick (nothing shown before) jumps.
    property real pos: 0
    Behavior on pos {
        id: glide
        NumberAnimation { duration: M3.durFast; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.effects }
    }
    onPickedChanged: {
        if (picked < 0) return;              // stay put while the guide fades out
        glide.enabled = guide.opacity > 0;
        pos = picked;
        glide.enabled = true;
    }

    // Row heights, shared by the canvas (which draws in the band between the
    // icons and the columns' bottom stacks) and the columns.
    readonly property real readoutH: fontPx * 1.9
    readonly property real iconH: gu * 1.2
    readonly property real rainH: fontPx * 2.3
    readonly property real windH: gu * 1.0
    readonly property real hourH: fontPx * 1.5
    readonly property real tempH: fontPx + 6     // the temperature labels over the curve
    readonly property real bandMin: gu * 2     // below this the curve is too flat to read
    // The smallest height that still shows the readout, a curve and the hours.
    readonly property real minimumHeight: readoutH + tempH + bandMin + hourH + 4
    readonly property bool fits: height >= minimumHeight
    // Rows that fit, dropped in this order as the chart gets shorter.
    readonly property bool showWind: height >= minimumHeight + iconH + rainH + windH
    readonly property bool showRain: height >= minimumHeight + iconH + rainH
    readonly property bool showIcons: height >= minimumHeight + iconH
    readonly property real bandTop: readoutH + (showIcons ? iconH : 0) + tempH
    readonly property real bandBottom: height - (showRain ? rainH : 0) - (showWind ? windH : 0) - hourH - 4

    // The curve's vertical scale, worked out once per data change and shared by
    // the canvas and the picked hour's dot.
    readonly property real lo: count ? Math.min.apply(null, points.map(v => v.temp)) : 0
    readonly property real hi: count ? Math.max.apply(null, points.map(v => v.temp)) : 0
    function yOf(t) { return bandBottom - 6 - (hi === lo ? 0.5 : (t - lo) / (hi - lo)) * (bandBottom - bandTop - 12); }

    // The dot's height at a fractional hour, on the drawn curve itself: each
    // segment is a cubic with both control points at the segment's middle x,
    // so solve its x for the curve parameter (a few Newton steps), then take y.
    function curveY(at) {
        if (count < 1) return 0;
        const f = Math.max(0, Math.min(count - 1, at)), i = Math.min(Math.floor(f), count - 2);
        if (i < 0) return yOf(points[0].temp);
        const u = f - i;
        let t = u;
        for (let k = 0; k < 4; k++) {
            const d = 1.5 - 3 * t + 3 * t * t;   // dx/dt, never below 0.75
            t = Math.max(0, Math.min(1, t - (1.5 * t - 1.5 * t * t + t * t * t - u) / d));
        }
        const y0 = yOf(points[i].temp), y1 = yOf(points[i + 1].temp);
        return y0 + (y1 - y0) * (3 * t * t - 2 * t * t * t);
    }

    function hh(h) { return (h < 10 ? "0" : "") + h; }
    function amount(v) {
        if (!(v > 0)) return "";
        const imperial = source && source.imperial;
        // Open-Meteo rounds to 0.1 mm / 0.01 in; less than that reads as a trace.
        return imperial ? (v < 0.01 ? "<0.01" : v.toFixed(2)) + " in" : (v < 0.1 ? "<0.1" : v.toFixed(1)) + " mm";
    }

    // ---- readout ------------------------------------------------------------

    RowLayout {
        id: readout
        visible: chart.fits
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: chart.readoutH
        spacing: Kirigami.Units.smallSpacing * 2
        transform: Translate { id: readoutShift }

        // Out towards where the pointer came from, swap, in from where it went.
        SequentialAnimation {
            id: readoutSlide
            property int dir: 1
            onFinished: chart.syncReadout()
            ParallelAnimation {
                NumberAnimation { target: readoutShift; property: "x"; to: -6 * readoutSlide.dir; duration: 70; easing.type: Easing.InCubic }
                NumberAnimation { target: readout; property: "opacity"; to: 0; duration: 70 }
            }
            ScriptAction { script: { chart.readIndex = chart.shown; readoutShift.x = 6 * readoutSlide.dir; } }
            ParallelAnimation {
                NumberAnimation { target: readoutShift; property: "x"; to: 0; duration: M3.durFast; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.effects }
                NumberAnimation { target: readout; property: "opacity"; to: 1; duration: M3.durFast }
            }
        }

        Text {
            id: hourText
            Layout.maximumWidth: readout.width * 0.55
            elide: Text.ElideRight
            // The first forecast hour, not "Now": its numbers are a forecast and can
            // differ from the current reading in the header.
            text: !chart.cur ? "" : chart.hh(chart.cur.hour) + ":00"
                + " · " + (chart.source ? chart.source.label(chart.cur.code, chart.cur.isDay) : "")
            color: M3.textOnSurface
            font.pixelSize: Math.round(chart.fontPx * 1.15)
            font.weight: Font.Medium
        }
        Text {
            id: details
            // What falls (rain, snow, sleet, hail…), its chance and amount.
            // When there isn't room the amount goes and the spacing
            // tightens, so a narrow popup still shows every hour's
            // temperature and what to expect. The wind's direction is the
            // arrow after this text.
            readonly property var parts: {
                const c = chart.cur;
                if (!c || !chart.source) return null;
                return { temp: Math.round(c.temp) + "°", fall: (c.kind || "Rain") + " " + Math.round(c.pop) + "%",
                         amount: chart.amount(c.precip), wind: Math.round(c.wind) + " " + chart.source.windUnit };
            }
            readonly property string full: !parts ? "" : [parts.temp, parts.fall + (parts.amount ? ", " + parts.amount : ""), parts.wind].join("  ·  ")
            readonly property string brief: !parts ? "" : [parts.temp, parts.fall, parts.wind].join(" · ")
            TextMetrics { id: fullWidth; font: details.font; text: details.full }
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideRight
            color: chart.label
            font.pixelSize: Math.round(chart.fontPx * 1.1)
            // Measured against the row, not this text's own width, which
            // follows the text chosen here. The arrow sits 2 px after it.
            text: fullWidth.advanceWidth <= readout.width - hourText.width - readout.spacing - 2 - windArrow.width ? full : brief
        }
        // Where the wind blows to, as in the columns below (the reported
        // direction is where it comes from).
        MIcon {
            id: windArrow
            Layout.leftMargin: 2 - readout.spacing
            visible: !!chart.cur
            name: "navigation"
            size: Math.round(chart.fontPx * 1.25)
            rotation: chart.cur ? (chart.cur.windDir || 0) + 180 : 0
            color: chart.label
        }
    }

    // ---- curve and bars -----------------------------------------------------

    Canvas {
        id: canvas
        anchors.fill: parent
        visible: chart.fits

        Connections {
            target: chart
            function onPointsChanged() { canvas.requestPaint(); }
            function onLineChanged() { canvas.requestPaint(); }
            function onFillChanged() { canvas.requestPaint(); }
            function onRainChanged() { canvas.requestPaint(); }
            function onLabelChanged() { canvas.requestPaint(); }
            function onStrideChanged() { canvas.requestPaint(); }
            // The band moves with the height and with the font size.
            function onBandTopChanged() { canvas.requestPaint(); }
            function onBandBottomChanged() { canvas.requestPaint(); }
        }
        onWidthChanged: requestPaint()

        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d"), p = chart.points, w = width;
            ctx.reset();
            const top = chart.bandTop, bottom = chart.bandBottom;
            if (!p || p.length < 2 || bottom - top < 20) return;
            const x = i => chart.xOf(i);
            const y = t => chart.yOf(t);
            const step = chart.step;

            // Rain-chance bars, from the bottom of the band.
            const r = chart.rain;
            ctx.fillStyle = Qt.rgba(r.r, r.g, r.b, 0.45);
            p.forEach((v, i) => {
                if (v.pop <= 0) return;
                const bh = v.pop / 100 * (bottom - top) * 0.6;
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

            ctx.fillStyle = chart.label;
            ctx.textAlign = "center";
            ctx.font = chart.fontPx + "px '" + Kirigami.Theme.defaultFont.family + "'";
            for (let i = 0; i < p.length; i += chart.stride)
                ctx.fillText(Math.round(p[i].temp) + "°", x(i), y(p[i].temp) - 8);
        }
    }

    // The picked hour: a guide down its column and a dot on the curve. Both
    // follow `pos`, and fade in and out rather than blink.
    Rectangle {
        id: guide
        opacity: chart.picked >= 0 && chart.picked < chart.count ? 1 : 0
        visible: opacity > 0 && chart.count > 1 && chart.fits
        Behavior on opacity { NumberAnimation { duration: M3.durFast } }
        x: Math.round(chart.xOf(chart.pos))
        y: chart.readoutH
        width: 1
        height: Math.max(0, chart.bandBottom - chart.readoutH)
        color: Qt.alpha(chart.label, 0.35)
    }
    Rectangle {
        opacity: guide.opacity
        visible: guide.visible
        scale: 0.6 + 0.4 * opacity
        width: 10; height: 10; radius: 5
        x: chart.xOf(chart.pos) - 5
        y: visible ? chart.curveY(chart.pos) - 5 : 0
        color: chart.line
    }

    // ---- labelled columns ---------------------------------------------------

    Repeater {
        model: chart.count > 1 && chart.fits ? Math.ceil(chart.count / chart.stride) : 0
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
                visible: chart.showIcons
                y: chart.readoutH
                width: parent.width
                height: chart.iconH
                size: chart.iconH * 0.85
                name: chart.source ? chart.source.icon(col.v.code, col.v.isDay) : ""
                color: col.picked ? M3.textOnSurface : chart.label
                scale: col.picked ? 1.15 : 1
                Behavior on color { ColorAnimation { duration: M3.durFast } }
                Behavior on scale { NumberAnimation { duration: M3.durMedium; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatial } }
            }

            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: chart.bandBottom + 4
                width: parent.width

                // Chance of rain, and the amount when there is any.
                Item {
                    visible: chart.showRain
                    width: parent.width
                    height: chart.rainH
                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            // A dry hour shows a dash, so the rainy ones stand out.
                            text: col.v.pop > 0 ? Math.round(col.v.pop) + "%" : "–"
                            color: chart.label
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
                    visible: chart.showWind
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
                    // Colour and size rather than weight, which can't ease.
                    color: col.picked ? M3.textOnSurface : chart.label
                    font.pixelSize: chart.fontPx
                    scale: col.picked ? 1.2 : 1
                    Behavior on color { ColorAnimation { duration: M3.durFast } }
                    Behavior on scale { NumberAnimation { duration: M3.durMedium; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatial } }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        anchors.topMargin: chart.readoutH
        enabled: chart.fits
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        function pick(mx) { chart.picked = chart.step > 0 ? Math.max(0, Math.min(chart.count - 1, Math.floor(mx / chart.step))) : -1; }
        onPositionChanged: mouse => pick(mouse.x)
        onEntered: pick(mouseX)
        onExited: chart.picked = -1
    }
}
