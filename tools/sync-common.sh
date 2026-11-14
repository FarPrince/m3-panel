#!/bin/bash
# Copies common/ into every package's contents/ui/common/. Plasmoids can't
# import from one another, so each one ships its own copy. Edit common/, never
# the copies. Roboto Flex is large, so only packages that list it in
# NEEDS_TEXT_FONT get it.
set -euo pipefail
cd "$(dirname "$0")/.."
NEEDS_TEXT_FONT=" org.m3.clock "
for pkg in plasmoids/*/; do
    id=$(basename "$pkg")
    dest="$pkg/contents/ui/common"
    rm -rf "$dest"; mkdir -p "$dest"
    cp common/*.qml common/qmldir common/MaterialIconsRound-Regular.otf common/MaterialIcons-LICENSE.txt "$dest/"
    if [[ $NEEDS_TEXT_FONT == *" $id "* ]]; then
        cp common/RobotoFlex.ttf common/RobotoFlex-OFL.txt "$dest/"
    fi
done
echo "synced common/ into $(ls -d plasmoids/*/ | wc -l) packages"
