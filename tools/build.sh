#!/bin/bash
# Builds one installable archive per widget into dist/:
#   dist/org.m3.<name>-<version>.tar.xz  (top-level folder named after the id)
# Install one with: kpackagetool6 -t Plasma/Applet -i dist/<file>
set -euo pipefail
cd "$(dirname "$0")/.."
tools/sync-common.sh
mkdir -p dist
for pkg in plasmoids/*/; do
    id=$(basename "$pkg")
    v=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["KPlugin"]["Version"])' "$pkg/metadata.json")
    tar -C plasmoids --exclude='*.qmlc' -cJf "dist/$id-$v.tar.xz" "$id"
    echo "dist/$id-$v.tar.xz"
done
