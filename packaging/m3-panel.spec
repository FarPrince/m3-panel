# Build: packaging/build-rpm.sh  (the RPM lands in rpmbuild/, which git ignores)
Name:           m3-panel
Version:        0.7.0
Release:        1%{?dist}
Summary:        Material 3 Expressive panel widgets for KDE Plasma

# Widget code: personal use, no licence granted. Bundled font: Material
# Icons Round (Apache-2.0).
License:        GPL-3.0-or-later AND Apache-2.0
URL:            https://github.com/FarPrince/m3-panel
Source0:        %{name}-%{version}.tar.gz
BuildArch:      noarch
BuildRequires:  python3

# Panel, task, notification, media, battery, keyboard and calendar modules.
Requires:       plasma-workspace
Requires:       libplasma
Requires:       plasma5support
Requires:       kf6-kirigami
Requires:       kf6-kcmutils
# Keep Awake reads the battery through powerdevil's QML module.
Requires:       powerdevil
# Optional parts: the volume icon, the phone icon and panel, and the
# clock's timer notification and alarm each load only when these are installed.
Recommends:     plasma-pa
Recommends:     kde-connect
Recommends:     kf6-knotifications
Recommends:     qt6-qtmultimedia
# Each status icon loads on its own, so these only take away their own icon.
Recommends:     plasma-pa
Recommends:     plasma-nm
Recommends:     kf6-bluez-qt
Recommends:     kde-connect
Suggests:       m3-launcher

%description
Seven widgets for the KDE Plasma 6 panel in Google's Material 3 Expressive
style, modelled on the caelestia-kde bar: M3 Dock, M3 Clock, M3 Status
Icons, M3 Launcher Button, M3 Media, M3 Keep Awake and M3 Notifications.
They are ordinary QML plasmoids: add them from the panel's "Add Widgets…"
list (search "M3"). Plasma loads new versions after a log out or a restart
of plasmashell.

%prep
%autosetup

%build
# Plasmoids can't import from one another, so each package gets its own
# copy of common/.
tools/sync-common.sh

%install
dest=%{buildroot}%{_datadir}/plasma/plasmoids
install -d "$dest"
for pkg in plasmoids/*/; do
    cp -a "$pkg" "$dest"/
done
find "$dest" -name '*.qmlc' -delete

%check
# The widgets carry versions of their own, so each only has to name one.
for meta in %{buildroot}%{_datadir}/plasma/plasmoids/*/metadata.json; do
    python3 -c 'import json,sys; v=json.load(open(sys.argv[1]))["KPlugin"].get("Version"); sys.exit(None if v else sys.argv[1] + " has no version")' "$meta"
done

%files
%doc README.md
%license common/MaterialIcons-LICENSE.txt
%{_datadir}/plasma/plasmoids/org.m3.*/

%changelog
* Thu Dec 31 2026 FarPrince - 0.7.0-1
- Dock menu actions and Places, clock timer and next event, status icon
  badges, weather hours, Do Not Disturb on the bell
* Thu Dec 31 2026 FarPrince - 0.6.0-1
- Widgets now carry their own versions; this follows the newest of them

* Sat Nov 14 2026 FarPrince - 0.2.0-1
- Weather widget; reworked clock, media and status popups
- Performance and reliability fixes; tools/safe-mode.sh recovery

* Sat Nov 14 2026 FarPrince - 0.1.0-1
- First release: dock, clock, status icons, launcher button, media,
  keep-awake and notifications
