// The next 24 hours: a smooth temperature curve over rain-chance bars, with
// the temperature and hour every four hours. It only repaints when the data,
// colours or size change.
import QtQuick
import org.kde.kirigami as Kirigami
import "common"

Canvas {
    id: chart

    property var points: []
    property color line: M3.primary
    property color fill: M3.primaryContainer
    property color rain
    property color label: M3.textOnSurfaceVariant
    readonly property int fontPx: Math.round(Kirigami.Units.gridUnit * 0.62)

    onPointsChanged: requestPaint()
    onLineChanged: requestPaint()
    onFillChanged: requestPaint()
    onRainChanged: requestPaint()
    onLabelChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d"), p = points, w = width, h = height;
        ctx.reset();
        if (!p || p.length < 2 || h < 30) return;
        const top = fontPx + 6, bottom = h - fontPx - 4, step = w / (p.length - 1);
        const temps = p.map(v => v.temp), lo = Math.min.apply(null, temps), hi = Math.max.apply(null, temps);
        const y = t => bottom - 6 - (hi === lo ? 0.5 : (t - lo) / (hi - lo)) * (bottom - top - 12);
        ctx.fillStyle = Qt.rgba(rain.r, rain.g, rain.b, 0.45);
        p.forEach((v, i) => {
            if (v.pop <= 0) return;
            const bh = v.pop / 100 * (bottom - top) * 0.6;
            ctx.fillRect(i * step - step * 0.3, bottom - bh, step * 0.6, bh);
        });
        const curve = () => {
            ctx.moveTo(0, y(p[0].temp));
            for (let i = 1; i < p.length; i++) {
                const x0 = (i - 1) * step, x1 = i * step, mx = (x0 + x1) / 2;
                ctx.bezierCurveTo(mx, y(p[i - 1].temp), mx, y(p[i].temp), x1, y(p[i].temp));
            }
        };
        ctx.beginPath(); curve(); ctx.lineTo(w, bottom); ctx.lineTo(0, bottom); ctx.closePath();
        ctx.fillStyle = Qt.rgba(fill.r, fill.g, fill.b, 0.55); ctx.fill();
        ctx.beginPath(); curve();
        ctx.strokeStyle = line; ctx.lineWidth = 3; ctx.lineCap = "round"; ctx.stroke();
        ctx.fillStyle = label;
        ctx.font = fontPx + "px '" + Kirigami.Theme.defaultFont.family + "'";
        for (let i = 0; i < p.length; i += 4) {
            const x = i * step;
            ctx.textAlign = i === 0 ? "left" : "center";
            if (i > 0) ctx.fillText(Math.round(p[i].temp) + "°", x, y(p[i].temp) - 7);
            ctx.fillText((p[i].hour < 10 ? "0" : "") + p[i].hour, x, h - 2);
        }
    }
}
