// M3 Expressive "cookie" shape, the m3-widgets one: a circle with a
// scalloped edge. It stays still on purpose; turning it would redraw the
// popup every frame for as long as it shows.
import QtQuick
import QtQuick.Shapes

Shape {
    id: root

    property color color
    property int lobes: 8
    property real depth: 0.07          // lobe depth as a fraction of the radius

    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        fillColor: root.color
        strokeColor: "transparent"
        PathPolyline {
            path: {
                const pts = [], cx = root.width / 2, cy = root.height / 2, r = Math.min(cx, cy);
                for (let i = 0; i <= 240; i++) {
                    const a = i / 240 * Math.PI * 2;
                    const k = r * (1 - root.depth + root.depth * Math.cos(a * root.lobes));
                    pts.push(Qt.point(cx + k * Math.cos(a), cy + k * Math.sin(a)));
                }
                return pts;
            }
        }
    }
}
