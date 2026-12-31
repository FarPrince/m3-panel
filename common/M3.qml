// Shared Material 3 Expressive look for the m3-panel plasmoids: colour roles
// from the Plasma accent, motion curves and the bundled icon font.
// The source lives in common/ at the repo root; tools/sync-common.sh copies it
// into each package, because plasmoids can't import from each other.
pragma Singleton
import QtQuick
import org.kde.kirigami as Kirigami

QtObject {
    // Material's dark-scheme roles from the accent's hue, the same maths as
    // m3-workspaces so the widgets match it on the panel. A grey accent stays grey.
    readonly property color accent: Kirigami.Theme.highlightColor
    readonly property real hue: Math.max(0, accent.hslHue)
    readonly property real sat: accent.hslSaturation < 0.05 ? 0 : Math.max(accent.hslSaturation, 0.45)
    function tone(t) { return Qt.hsla(hue, sat, t / 100, 1); }

    readonly property color primary: tone(80)
    // Never name these on + Capital: QML reads that as a signal handler and
    // the colour silently stays black.
    readonly property color textOnPrimary: tone(20)
    readonly property color primaryContainer: tone(30)
    readonly property color textOnPrimaryContainer: tone(90)
    readonly property color error: "#ffb4ab"
    readonly property color errorContainer: "#93000a"

    // One rule for the panel: icons and the time in textOnSurface, secondary
    // text (dates, percentages) and "off" states in textOnSurfaceVariant, and
    // the accent only behind things that are switched on or active.
    readonly property color textOnSurface: Kirigami.Theme.textColor
    readonly property color textOnSurfaceVariant: Qt.alpha(Kirigami.Theme.textColor, 0.7)
    // The pill behind each group on the panel, and a step up for hovers.
    readonly property color container: Qt.alpha(Kirigami.Theme.textColor, 0.07)
    readonly property color containerHigh: Qt.tint(Qt.alpha(Kirigami.Theme.textColor, 0.13), Qt.alpha(primary, 0.18))
    readonly property color hover: Qt.alpha(Kirigami.Theme.textColor, 0.08)

    // Material 3 Expressive motion (spatial overshoots, effects don't).
    readonly property var spatial: [0.38, 1.21, 0.22, 1.0, 1.0, 1.0]
    readonly property var spatialFast: [0.42, 1.67, 0.21, 0.9, 1.0, 1.0]
    readonly property var effects: [0.34, 0.80, 0.34, 1.0, 1.0, 1.0]
    // How far a pressed control shrinks; one value so every widget feels alike.
    readonly property real pressScale: 0.92
    readonly property int durFast: 200
    readonly property int durMedium: 350

    // Bundled, so the icons don't depend on a font installed on the system.
    readonly property FontLoader iconLoader: FontLoader { source: Qt.resolvedUrl("MaterialIconsRound-Regular.otf") }
    readonly property string iconFont: iconLoader.status === FontLoader.Ready ? iconLoader.name : "Material Icons Round"

    // Size of a pill and its icons for a given panel thickness.
    function slot(thickness) { return Math.max(22, Math.round(thickness * 0.66)); }

    // A time of day as the locale writes it, without seconds. (Passing
    // Locale.ShortFormat to Qt.formatTime gives the ISO form, seconds included:
    // it takes the number for a Qt.DateFormat.)
    function timeText(t) {
        return Qt.formatTime(t, Qt.locale().timeFormat(Locale.ShortFormat).replace(/[:.]ss/, ""));
    }
}
