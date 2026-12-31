#!/bin/bash
# Lints every package, then opens each one in plasmawindowed and fails on QML
# errors. It runs on a private D-Bus with temporary data and config dirs, so the
# installed widgets and the live session are never touched (and session-bus
# data such as media players is empty there).
#
# Usage: tools/check.sh [package-id ...]        (default: all)
#        SHOTS=/some/dir tools/check.sh ...     also saves <id>-compact.png and
#                                               <id>-full.png into that dir
#        PANEL_THICKNESS=46 SHOTS=... tools/check.sh ...
#                                               sizes the widgets as on a panel of that
#                                               thickness (in px; the desktop default
#                                               is about 40) so the shots match a real panel
#        POPUP_SIZES=org.m3.clock=708x602,... SHOTS=... tools/check.sh ...
#                                               grabs those popups at that size (px) instead
#                                               of their default size
#        LIVEBUS=1 tools/check.sh ...           use the session bus instead, to
#                                               picture live data (media players);
#                                               the widget still only reads it
set -uo pipefail
cd "$(dirname "$0")/.."
here=$PWD
tools/sync-common.sh >/dev/null
ids=("$@"); [ ${#ids[@]} -eq 0 ] && ids=($(ls plasmoids))
status=0
# Files behind a Loader never load here, so parse every file first.
if python3 -c "import PySide6" 2>/dev/null; then python3 tools/qml-syntax.py || status=1; else echo "(PySide6 missing: skipping the QML syntax pass)"; fi
runner=(dbus-run-session); [ -n "${LIVEBUS:-}" ] && runner=(env)
# Never run the clock on the live bus: its calendar plugin makes your real
# Akonadi create a default iCal calendar inside the test's temporary data dir
# (this happened once; the resources had to be removed again).
if [ -n "${LIVEBUS:-}" ] && printf '%s\n' "${ids[@]}" | grep -qx org.m3.clock; then
    echo "LIVEBUS is not allowed for org.m3.clock (it would add calendars to your Akonadi)"; exit 2
fi
for id in "${ids[@]}"; do
    pkg=plasmoids/$id
    echo "== $id"
    T=$(mktemp -d)
    mkdir -p "$T/data/plasma/plasmoids" "$T/config"
    cp -r "$pkg" "$T/data/plasma/plasmoids/$id"
    # Your colour scheme, so screenshots use your accent.
    [ -f ~/.config/kdeglobals ] && cp ~/.config/kdeglobals "$T/config/"
    # The calendar's PIM plugin reads its calendar list from the host app's rc
    # file; inside Plasma that is plasmashellrc, here plasmawindowedrc.
    [ -f ~/.config/plasmashellrc ] && awk '/^\[/{on = ($0 == "[PIMEventsPlugin]")} on' ~/.config/plasmashellrc > "$T/config/plasmawindowedrc"
    if [ -n "${SHOTS:-}" ]; then
        mkdir -p "$SHOTS"
        # Invented apps for the dock's pins, so a shot never shows the apps you
        # really have installed or pinned.
        mkdir -p "$T/data/applications"
        for a in "Notes:accessories-text-editor" "Files:system-file-manager" "Music:multimedia-audio-player" "Photos:folder-pictures" "Terminal:utilities-terminal"; do
            n=${a%%:*}; printf '[Desktop Entry]\nType=Application\nName=%s\nIcon=%s\nExec=true\n' "$n" "${a#*:}" > "$T/data/applications/demo-${n,,}.desktop"
        done
        # Test-only hook, added to the temporary copy: grab both representations
        # and quit.
        python3 - "$T/data/plasma/plasmoids/$id/contents/ui/main.qml" "$SHOTS/$id" <<'PY'
import sys, re
path, out = sys.argv[1], sys.argv[2]
src = open(path).read()
import os
if os.environ.get("PANEL_THICKNESS"):
    src = src.replace("Kirigami.Units.gridUnit * 2.2", os.environ["PANEL_THICKNESS"])
popup = ""
size = ""
sz = dict(kv.split("=") for kv in os.environ.get("POPUP_SIZES", "").split(",") if "=" in kv)
m = re.search(r"org\.m3\.\w+", path)
if m and m.group(0) in sz:
    w, h = sz[m.group(0)].split("x")
    size = "f.anchors.fill = undefined; f.x = 0; f.y = 0; f.width = %s; f.height = %s;" % (w, h)
    popup = ("if (f) { f.parent = root; f.width = %s; f.height = %s; }"
             " if (root.Window.window) { root.Window.window.width = %s; root.Window.window.height = %s; }") % (w, h, w, h)
    src = re.sub(r"(\nimport [^\n]*\n)(?!import )", r"\1import QtQuick.Window\n", src, count=1)
hook = '''
    Timer {
        running: true; interval: %d
        onTriggered: {
            // On the desktop (planar) only the popup exists, so build the
            // panel representation by hand to picture it too.
            let c = root.compactRepresentationItem;
            if (!c && root.compactRepresentation && root.preferredRepresentation !== root.fullRepresentation) c = root.compactRepresentation.createObject(root);
            if (c) { c.width = c.implicitWidth; c.height = c.implicitHeight; }
            const f = root.fullRepresentationItem;
            // A panel-style applet keeps its popup in a window that never
            // shows offscreen; move the popup into the visible one to grab it.
            if (f && root.preferredRepresentation !== root.fullRepresentation) {
                f.parent = root;
                const L = f.Layout;
                f.width = L && L.preferredWidth > 0 ? L.preferredWidth : Math.max(f.implicitWidth, 360);
                f.height = L && L.preferredHeight > 0 ? L.preferredHeight : Math.max(f.implicitHeight, 450);
            }
            const done = () => Qt.callLater(Qt.quit);
            const grabFull = () => { __POPUP__
                if (!f) { done(); return; }
                // Give the resized window time to lay out before grabbing.
                const t = Qt.createQmlObject("import QtQuick; Timer { interval: 700; running: true }", root);
                t.triggered.connect(() => { __SIZE__ f.grabToImage(r => { r.saveToFile("%s-full.png"); done(); }); });
            };
            if (c) c.grabToImage(r => { r.saveToFile("%s-compact.png"); grabFull(); }); else grabFull();
        }
    }
    // In its own item: a widget may already have a Component.onCompleted of
    // its own, and a second one on the root is a QML error.
    Item { Component.onCompleted: { root.expanded = true; if (root.demo !== undefined) root.demo = true; } }
''' % (2500, out, out)
i = src.rstrip().rfind('}')
if path.endswith("org.m3.weather/contents/ui/main.qml"):
    hook = hook.replace("root.expanded = true;", 'root.expanded = true; root.cfg.place = "Sampleville"; root.cfg.latitude = 10; root.cfg.longitude = 10;', 1)
if path.endswith("org.m3.dock/contents/ui/main.qml"):
    hook = hook.replace("root.expanded = true;", 'root.expanded = true; root.cfg.launchers = ["applications:demo-notes.desktop", "applications:demo-files.desktop", "applications:demo-music.desktop", "applications:demo-photos.desktop", "applications:demo-terminal.desktop"];', 1)
hook = hook.replace("__POPUP__", popup).replace("__SIZE__", size)
src = src[:i] + hook + src[i:]
src = src.replace("Component.onCompleted: refresh()", "")
open(path, "w").write(src)
PY
    fi
    # On the private bus the run also gets its own runtime folder. Akonadi puts
    # its sockets there, so a test copy of the clock that starts a private
    # Akonadi would otherwise replace the real server's sockets and cut every
    # app (plasmashell's calendar too) off from it until Akonadi restarts.
    # Screenshots of the media widget need a player, and of the weather widget
    # a forecast: both are invented (a pretend MPRIS player on the private bus,
    # a canned Open-Meteo reply for an invented place), never real ones.
    launch=(plasmawindowed "$id"); extraenv=()
    if [ -n "${SHOTS:-}" ] && [ -z "${LIVEBUS:-}" ]; then
        if [ "$id" = org.m3.media ]; then
            python3 -c '
import sys; from PIL import Image, ImageDraw
im = Image.new("RGB", (400, 400)); d = ImageDraw.Draw(im)
for y in range(400): d.line([(0, y), (400, y)], fill=(40 + y // 4, 70 + y // 6, 150 - y // 5))
d.ellipse((110, 110, 290, 290), fill=(250, 200, 90)); d.ellipse((150, 100, 330, 280), fill=(60, 90, 170))
im.save(sys.argv[1])' "$T/cover.png"
            launch=(bash -c 'python3 "$1" "$2" & p=$!; trap "kill $p 2>/dev/null" EXIT TERM; sleep 1; plasmawindowed "$3" & wait $!' _ "$here/tools/demo-mpris.py" "$T/cover.png" "$id")
        elif [ "$id" = org.m3.weather ]; then
            python3 tools/demo-weather.py > "$T/forecast.json"
            extraenv=(QML_XHR_ALLOW_FILE_READ=1)
            python3 - "$T/data/plasma/plasmoids/$id/contents/ui/WeatherSource.qml" "$T/forecast.json" <<'PY'
import sys
path, fixture = sys.argv[1:]
src = open(path).read()
src = src.replace('xhr.open("GET", url);', 'xhr.open("GET", "file://%s");' % fixture)
src = src.replace('if (xhr.status !== 200) {', 'if (xhr.status !== 200 && xhr.status !== 0) {')
open(path, "w").write(src)
PY
        fi
    fi
    run=${XDG_RUNTIME_DIR:-}
    if [ -z "${LIVEBUS:-}" ]; then run=$T/run; mkdir -p "$run"; chmod 700 "$run"; fi
    out=$(cd "$T" && XDG_RUNTIME_DIR=$run XDG_DATA_HOME=$T/data XDG_DATA_DIRS=$T/data:/usr/share XDG_CONFIG_HOME=$T/config \
        QT_QPA_PLATFORM=offscreen QT_QPA_PLATFORMTHEME=kde QT_FORCE_STDERR_LOGGING=1 \
        QT_LOGGING_RULES="*.debug=false;kf.plasma.quick=true;qml=true;js=true" \
        env "${extraenv[@]}" timeout ${WAIT:-8} "${runner[@]}" "${launch[@]}" 2>&1)
    code=$?
    errs=$(echo "$out" | grep -E '\.qml:[0-9]+|error when loading|TypeError|ReferenceError|is not a type|not installed|Cannot assign|Component is not ready' \
        | grep -v 'Component is not ready' \
        | grep -v 'workspace/calendar/DayDelegate.qml:238:13: Unable to assign \[undefined\] to QString' \
        | { if [ -n "${SHOTS:-}" ]; then grep -v 'AppletPopup: Exposed with no visual parent'; else cat; fi; } | sort -u)
    # (That DayDelegate warning comes from KDE's own calendar while it builds the
    # year and decade views; Plasma's Digital Clock prints it too. The
    # AppletPopup one comes from the screenshot hook opening a popup with no
    # panel to sit on, so it is only ignored while taking screenshots.)
    # A widget that works runs until the timeout stops it (124), or until it has
    # taken its pictures (0). Anything else is a crash or a missing program,
    # which leaves no QML error to find.
    if [ -n "$errs" ]; then echo "$errs"; status=1
    elif [ "$code" -ne 124 ] && ! { [ "$code" -eq 0 ] && [ -n "${SHOTS:-}" ]; }; then
        echo "   FAILED: it stopped by itself (exit status $code)"; echo "$out" | tail -n 5; status=1
    else echo "   ok (no QML errors)"; fi
    # The private Akonadi can still be closing its database; give it a moment.
    rm -rf "$T" 2>/dev/null || { sleep 2; rm -rf "$T"; }
    # Put the transparent grabs on a dark panel-like background to look at.
    if [ -n "${SHOTS:-}" ]; then
        for f in "$SHOTS/$id"-*.png; do
            [ -f "$f" ] && python3 -c '
import sys; from PIL import Image
im = Image.open(sys.argv[1]).convert("RGBA"); pad = 12
bg = Image.new("RGBA", (im.width + pad * 2, im.height + pad * 2), (30, 31, 34, 255))
bg.alpha_composite(im, (pad, pad)); bg.convert("RGB").save(sys.argv[1])' "$f"
        done
    fi
done
exit $status
