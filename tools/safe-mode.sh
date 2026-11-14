#!/bin/bash
# Gets the desktop back if one of these widgets ever makes plasmashell crash
# at login. QML errors can't do that, but the KDE modules the widgets load
# (task list, media players, KDE Connect, Akonadi, Bluetooth) are native code
# and can. Run it from a terminal, or from a text console (Ctrl+Alt+F3, log
# in, then Ctrl+Alt+F1 or F2 to go back).
#
#   tools/safe-mode.sh            moves your m3 widgets aside
#   tools/safe-mode.sh --restore  puts them back
#
# Plasma then shows each missing widget as a small placeholder instead of
# loading it, and your panel layout and the widgets' settings are kept, so
# --restore brings everything back as it was. This never touches Plasma's own
# files or settings. Widgets installed from the RPM live in /usr/share and need
# `sudo dnf remove m3-panel` instead.
set -euo pipefail
here="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids"
aside="${XDG_DATA_HOME:-$HOME/.local/share}/m3-panel-safe-mode"

if [ "${1:-}" = "--restore" ]; then
    [ -d "$aside" ] || { echo "Nothing to restore."; exit 0; }
    mkdir -p "$here"
    for d in "$aside"/org.m3.*; do
        [ -e "$d" ] || continue
        id=$(basename "$d")
        if [ -e "$here/$id" ]; then echo "skipped $id (already installed)"; else mv "$d" "$here/" && echo "restored $id"; fi
    done
    rmdir "$aside" 2>/dev/null || true
else
    moved=0
    mkdir -p "$aside"
    for d in "$here"/org.m3.*; do
        [ -e "$d" ] || continue
        id=$(basename "$d")
        rm -rf "${aside:?}/$id"
        mv "$d" "$aside/" && echo "moved aside $id" && moved=$((moved + 1))
    done
    [ "$moved" -gt 0 ] || echo "No m3 widgets in $here."
    [ -d /usr/share/plasma/plasmoids/org.m3.clock ] && echo "The RPM's widgets are still installed: sudo dnf remove m3-panel"
fi

# systemd stops restarting the shell after a few crashes in a row; clear that
# so it starts again. The user's own session only; nothing system-wide.
echo
echo "Now start the shell again:"
echo "  systemctl --user reset-failed plasma-plasmashell; systemctl --user restart plasma-plasmashell"
