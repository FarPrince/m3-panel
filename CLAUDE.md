# CLAUDE.md

Material 3 Expressive panel widgets (plasmoids) for KDE Plasma 6, after caelestia-kde's bar. They are QML only. README.md says what each one does; this file covers how to work on them.

## Ground rules

- **Never risk plasmashell.** These widgets run inside it. Don't install, update or restart the shell without the user's go-ahead. Test with `tools/check.sh`, which runs on a private D-Bus with temporary data and config dirs.
- caelestia-kde is reference only. Never install it (its installer replaces Plasma's shell package).
- Nothing writes outside a widget's own settings. The one exception is Do Not Disturb, which writes the same setting as Plasma's Notifications applet. The dock's "copy pins" only reads `plasma-org.kde.plasma.desktop-appletsrc`.
- Out of scope unless asked: quick settings, audio mixer, system monitor, clipboard, notes, Kup, a custom system tray (KDE's tray stays).

## Layout

- `common/`: the shared look. It holds `M3` (singleton: colour roles, motion curves, icon font), `MIcon`, `Pill`, `IconButton`, `M3Switch`, and the fonts. Plasmoids can't import from each other, so `tools/sync-common.sh` copies it into each `plasmoids/<id>/contents/ui/common/`. Those copies are git-ignored; **edit `common/`, never the copies**. Only packages listed in `NEEDS_TEXT_FONT` get Roboto Flex (1.7 MB).
- `plasmoids/<id>/`: one package each (`metadata.json`, `contents/ui/main.qml`, `contents/ui/configGeneral.qml`, `contents/config/{main.xml,config.qml}`). Each `cfg_<name>` in a settings page must match an entry in `main.xml`.
- `org.m3.status/contents/ui/icons/`: one file per status icon. Each is loaded through a Loader, which sets `host` (the PlasmoidItem) and `size`, and each exposes `shown`. Keep every private-module import inside its icon file, so a broken module costs only that icon.

## Conventions

- Colours come only from `M3`. The pill is tone 80 and its label tone 20 of the accent hue, the same maths as m3-workspaces; keep the two matching. Icons and the time use `textOnSurface`; secondary text (dates, percentages) and "off" states use `textOnSurfaceVariant`; the accent only appears behind something that is on or active. Never name a property `on` + Capital letter: QML reads it as a signal handler and the colour stays black.
- Size from the panel: `thickness` is the panel's height (or width when vertical), or 2.2 grid units on the desktop. `M3.slot(thickness)` gives the pill content size.
- A panel-only widget uses `preferredRepresentation: fullRepresentation`. A widget with a popup puts its pill in `compactRepresentation`. Either way, give that item `implicitWidth`/`implicitHeight` (the screenshot hook uses them) as well as `Layout.preferred*` hints.
- Icons are Material Icons Round ligatures. The bundled font is current upstream; the older copy in the widgets repo lacks some glyphs (lan, the Wi-Fi bars, coffee). Check new names against the font's codepoints list.
- Facts found the hard way:
  - `Mpris2Model` has no `count`; test `currentPlayer`.
  - The executable engine ignores a command that is already running, so add a unique `#n` suffix.
  - `Qt.formatTime(d, "h")` is 24-hour unless the format contains `AP`.
  - `InhibitionControl.requestedInhibitions` entries are `{prettyName, appName, reason, active}`.
  - Plasma reports Wi-Fi as `network-wireless-<0..100>`.
  - `TasksModel.launchInPlace` doesn't reliably keep a pinned app's window row in the launcher's place, and a desktop switch removes and re-adds rows. The dock therefore builds its own keyed order (`order`, `sync()` in its main.qml) and only animates keys that come or go. The dock filters by desktop itself (`windowsHere()`); TasksModel's desktop filter hid pinned launchers when the app had a window elsewhere. Delegates read TasksModel through `root.rev` inside each read: a QModelIndex for the same row compares equal, so a binding on the index alone misses data changes.
  - The dock's row sits at the pill's start edge, not centred: the pill's width eases while the row's changes at once, so a centred row slid the pinned apps whenever another app came or went.
  - The dock's force close kills the app's window PIDs (`AppPid`), never by name.
  - TasksModel's `filterHidden` means "hide minimised windows", so the dock leaves it off: with it on, minimising the focused app took its window and dot off the dock.
  - A MouseArea counts the second press of a double-click as another click unless `doubleClicked` is handled, so the dock's tiles handle it with an empty function.
  - A TapHandler inside another item's TapHandler doesn't take the click for itself: both fire. Use a MouseArea button (`PopupButton`, `IconButton`) inside a clickable card.
  - With `groupMode: GroupApplicationsFlat`, the notification history is one flat list: an app's group row (`isGroup`) is followed by its notifications (`isInGroup`), each carrying the group's `groupChildrenCount`, `expandedGroupChildrenCount` and `isGroupExpanded`. Expand with `setData(index, true, IsGroupExpandedRole)` on the group row; `close()` on the group row closes all of it. A test outside plasmashell gets its own notification server on a private bus (`dbus-run-session`, and use `console.warn`: Fedora drops `console.log`).
  - Never hand the notification history (`NotificationManager.Notifications`) straight to a view. plasmashell kept crashing in `QQmlDelegateModelItem::setModelIndex` under `_q_itemsInserted`, inside the proxy chain's insert for a new notification, whatever the delegates did. The list shows a keyed copy (`rows`/`info`, `sync()` in its main.qml) refreshed on a short timer, and actions find their live row again by key (`liveRow()`).
  - A list row's size must never depend on its `index`: Qt renumbers rows one at a time, and a row that resized mid-renumbering made the list free a row Qt then used (QTBUG-76254 pattern). Inside a card, anything whose height follows its width (a `Flow` of buttons, wrapped text) goes in positioners (`Column`), not nested Layouts, which kept a stale one-row height and let the buttons spill onto the next card.
  - Never read a role that holds a QObject (`JobDetailsRole`) through `Notifications.data()` from QML: a parentless object returned to QML becomes QML's, its garbage collector deletes it while Plasma's job list still holds it, and the next read of that job crashes the shell. Read plain roles only (percentage, state, summary, body). Jobs live in their own ungrouped `Notifications` (`jobs`), ahead of the history.
  - A notification group is keyed by app name + origin + desktop entry, not the desktop entry alone: KDE Connect's phone notifications all share KDE Connect's entry, one per phone app.
  - `plasmawindowed` never starts the notification server; `plasmashell` calls `NotificationManager::Server::init()` from C++. A test that needs real notifications preloads a small shim that calls it from `QCoreApplication::exec()`. D-Bus activation on a test bus leaves `ksecretd`, portals and `kactivitymanagerd` running after the bus dies, so kill every process whose `XDG_RUNTIME_DIR` is the test's.
  - A PlasmoidItem with no `toolTipMainText` shows its name and description as a tooltip over the whole widget, on top of any inner tooltips. Set both tooltip texts to `""` when the widget's parts have their own.
- Comments explain why, in plain sentences, with British spelling.

## Checking a change

```bash
tools/check.sh                       # every package: loads in plasmawindowed, fails on QML errors
tools/check.sh org.m3.dock           # one package
SHOTS=/some/dir tools/check.sh ...   # also saves <id>-compact.png / <id>-full.png, on a dark background
LIVEBUS=1 SHOTS=... tools/check.sh org.m3.media   # use the session bus to picture live players (read only)
```

Private-bus runs also get their own `XDG_RUNTIME_DIR`: a private Akonadi otherwise replaces the real one's sockets in `/run/user/<uid>/akonadi/` and cuts the live clock, Merkuro and the launcher off until `akonadictl restart`. Any other harness must do the same. Never use LIVEBUS for org.m3.clock: its calendar plugin talks to the real Akonadi, which then creates a default iCal resource in the test's temporary data dir (check.sh refuses it). Network, Bluetooth, audio and battery are visible even on the private bus. Media players, notification history and windows are not. Windows are visible from plasmawindowed (it talks to the live compositor) once `currentActivityOnly` is off in a temporary copy, which is how the dock's slot order was checked; focus, minimise and drag still need the real panel.

## Releasing

For a release, bump `KPlugin.Version` in the `metadata.json` of each widget that changed, commit, then run `tools/build.sh`, which writes `dist/<id>-<version>.tar.xz` from the working tree (so build from a clean one). Test each one with `kpackagetool6 -t Plasma/Applet -p "$(mktemp -d)" -i <archive>`. GitHub releases carry these per-widget archives, not an RPM.

`packaging/` still builds a single RPM of all eight (`packaging/build-rpm.sh`; the spec's `%check` wants every widget at the spec's `Version`), but it is not published.
