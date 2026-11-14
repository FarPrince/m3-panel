#!/bin/bash
# Installs or updates widgets for your user (~/.local/share/plasma/plasmoids).
# Usage: tools/install.sh org.m3.clock [org.m3.dock ...]   or  tools/install.sh all
# Plasma picks up an update after `systemctl --user restart plasma-plasmashell`;
# this script never restarts the shell itself.
set -euo pipefail
cd "$(dirname "$0")/.."
tools/sync-common.sh >/dev/null
ids=("$@"); [ "${ids[0]:-}" = all ] && ids=($(ls plasmoids))
[ ${#ids[@]} -eq 0 ] && { echo "usage: $0 <package-id ...|all>"; exit 1; }
for id in "${ids[@]}"; do
    if kpackagetool6 -t Plasma/Applet -s "$id" >/dev/null 2>&1; then
        kpackagetool6 -t Plasma/Applet -u "plasmoids/$id"
    else
        kpackagetool6 -t Plasma/Applet -i "plasmoids/$id"
    fi
done
