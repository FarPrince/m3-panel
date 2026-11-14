#!/bin/bash
# Copies common/ into every package's contents/ui/common/. Plasmoids can't
# import from one another, so each one ships its own copy. Edit common/, never
# the copies.
set -euo pipefail
cd "$(dirname "$0")/.."
for pkg in plasmoids/*/; do
    dest="$pkg/contents/ui/common"
    rm -rf "$dest"; mkdir -p "$dest"
    cp common/*.qml common/qmldir common/MaterialIconsRound-Regular.otf common/MaterialIcons-LICENSE.txt "$dest/"
done
echo "synced common/ into $(ls -d plasmoids/*/ | wc -l) packages"
