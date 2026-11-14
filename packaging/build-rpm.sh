#!/bin/bash
# Build the RPM from the committed tree (HEAD) into rpmbuild/.
# Uncommitted changes are not packaged. Usage: packaging/build-rpm.sh
set -eu
root=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)
spec="$root/packaging/m3-panel.spec"
version=$(awk '/^Version:/ {print $2}' "$spec")
top="$root/rpmbuild"
mkdir -p "$top"/{SOURCES,SPECS,BUILD,RPMS}
git -C "$root" archive --format=tar.gz --prefix="m3-panel-$version/" \
    -o "$top/SOURCES/m3-panel-$version.tar.gz" HEAD
cp "$spec" "$top/SPECS/"
rpmbuild --define "_topdir $top" -bb "$top/SPECS/m3-panel.spec"
find "$top/RPMS" -name '*.rpm' -newer "$top/SPECS/m3-panel.spec"
