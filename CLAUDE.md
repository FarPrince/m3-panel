# CLAUDE.md

Material 3 Expressive panel widgets (plasmoids) for KDE Plasma 6, after caelestia-kde's bar. They are QML only. README.md says what each one does; this file covers how to work on them.

## Ground rules

- **Never risk plasmashell.** These widgets run inside it. Don't install, update or restart the shell without the user's go-ahead. Test with `tools/check.sh`, which runs on a private D-Bus with temporary data and config dirs.
- caelestia-kde is reference only. Never install it (its installer replaces Plasma's shell package).
- Nothing writes outside a widget's own settings. The dock's "copy pins" only reads `plasma-org.kde.plasma.desktop-appletsrc`.
- Out of scope unless asked: quick settings, audio mixer, system monitor, clipboard, notes, Kup, a custom system tray (KDE's tray stays).

## Layout

- `common/`: the shared look. It holds `M3` (singleton: colour roles, motion curves, icon font), `MIcon`, `Pill`, `IconButton`, `M3Switch`, `QuietHold` and the fonts. Plasmoids can't import from each other, so `tools/sync-common.sh` copies it into each `plasmoids/<id>/contents/ui/common/`. Those copies are git-ignored; **edit `common/`, never the copies**. Only packages listed in `NEEDS_TEXT_FONT` get Roboto Flex (1.7 MB).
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
  - KDE's task manager menu backend (`Backend`: jump lists, recent documents, places) is compiled into its own applet, so other plasmoids can't import it. The dock's menu gets desktop actions from Kicker's `SimpleFavoritesModel` (an in-memory list; `actionList` per row, run with `trigger()`), kept in `AppActions.qml` behind a Loader since Kicker is private. It doesn't resolve `preferred://` URLs (6.8 answers with the browser whatever the name), so pass the storage id, `<AppId>.desktop`. An `applications:` URL is read as an app only from 6.8; 6.7 reads it as a file and offers just "Properties", so `AppActions.idFor` strips it. A file manager's Places (apps whose desktop file lists the `FileManager` category, found by the same shell call as the recent-files lookup) come from the desktop folder view's `PlacesModel` (`org.kde.private.desktopcontainment.folder`, in `Places.qml` behind a Loader), the model KDE's own menu reads through `KFilePlacesModel`; they replace the recent entries, as in KDE's menu. Never give a Loader the id `places`: inside `recent` it shadows its property of that name. Kicker's recent files are local files only, so Recent Places (`inode/directory`) and Recent Files (everything else, web pages included; most have no `ResourceInfo` row, hence the left join) are read from the activity statistics database with `sqlite3 -readonly`, and forgotten through `org.kde.ActivityManager`'s `DeleteStatsForResource`. A menu is as wide as its widest entry, so recent entries are cut (`TextMetrics`) to the width of the dock's own entries. A submenu is a `PlasmaExtras.Menu` whose `visualParent` is the parent item's `action`. Never set `visible` on a MenuItem bound to a shared internal action: it hides that action everywhere.
  - The notifications bell opens KDE's own widget through `common/TrayPopups.qml` (the widget's `activate widget <id>` global shortcut, found in Plasma's layout file), which only works if that shortcut has keys; otherwise it opens System Settings' Notifications page. Plasma has no other way for one widget to open another's popup, and the widget's history can't be embedded (compiled into the applet). The unread count is `unreadNotificationsCount` on a `NotificationManager.Notifications` with no view (`UnreadCount.qml`), the property KDE's own tray badge reads; never attach a list to it. Plasma registers `activate widget <id>` only when the widget has keys, so there is no way to open the panel without one.
  - The clock's timer plays its alarm itself (`TimerAlarm.qml`, QtMultimedia, freedesktop sounds): KDE's `plasma_applet_timer` "timerFinished" event ships with no sound, so its notification is silent. Don't play it in tests.
  - The launcher button opens Kickoff with plasmashell's D-Bus `activateLauncherMenu`, the Meta key's own route: it needs a launcher applet on a panel, and the popup opens at that applet.
  - TasksModel's `filterHidden` means "hide minimised windows", so the dock leaves it off: with it on, minimising the focused app took its window and dot off the dock.
  - KWin's Squash plays nothing for a window with no icon geometry, so the dock publishes one for every window (`requestPublishDelegateGeometry`). On Wayland it is the item's place in the panel's window, so it is sent again when anything the dock sits in moves, not only the tiles. A KWin script can read it back as a window's `iconGeometry`.
  - "Hide from Screen Sharing" (`requestToggleExcludeFromCapture`) needs Plasma 6.6 and Wayland; the menu leaves it out otherwise.
  - A MouseArea counts the second press of a double-click as another click unless `doubleClicked` is handled, so the dock's tiles handle it with an empty function.
  - A TapHandler inside another item's TapHandler doesn't take the click for itself: both fire. Use a MouseArea button (`PopupButton`, `IconButton`) inside a clickable card.
  - The dock's window previews are one item that every tile's `ToolTipArea` shares as its `mainItem`; the tooltip window takes it in when it opens, so it waits in a hidden holder item (its own `visible` stays true). Pictures come from `TaskManager.ScreencastingRequest` (the window's id from `WinIdList`) and `PipeWireSourceItem`, in Thumbnail.qml behind a Loader. A `PipeWireSourceItem` only runs its stream while it is visible, so never bind its `visible` (or a parent's) to its `ready`: it then never gets a first frame. Hide it with opacity instead. The stream needs the Wayland compositor and screencast rights (plasmashell and plasmawindowed have them), so check.sh, which renders offscreen, never shows one. A live test must not use `dbus-run-session` with the real `XDG_RUNTIME_DIR`: the private bus starts a second set of portals there. Give it its own runtime dir with the `wayland-0` and `pipewire-0` sockets linked in. check.sh renders with Qt's software backend, which draws no shader effects: `MultiEffect` masks show nothing there.
  - Window View for chosen windows is KWin's D-Bus `org.kde.KWin.Effect.WindowView1.activate(as)` with their `WinIdList` ids, as KDE's task manager calls it.
  - `DBus.SignalWatcher` hears nothing unless both `service` and `path` are set. Unread counts and progress (Unity's `com.canonical.Unity.LauncherEntry.Update`) come from each app's own bus name and path, and many apps only send them while `com.canonical.Unity` is on the bus, which KDE's task manager registers. So the dock has no badges.
  - `Qt.formatTime(d, Locale.ShortFormat)` gives the ISO form with seconds (the number is read as a `Qt.DateFormat`). Use `M3.timeText(d)`.
  - The clock keeps its running timer in its own settings (`timerState`, written at once with `Plasmoid.configuration.writeConfig()`). It is deliberately not a `cfg_` property on the settings page: Apply would write back an old copy.
  - Event descriptions come from outside and may be HTML (Google's are). `EventDetails.qml` reduces them to text and puts back only line breaks and http(s) links, as numbers into a list, since StyledText doesn't decode `&amp;` in an address. The calendar plugin passes on neither the location nor the meeting link.
  - The next event is off by default: it needs an `EventStore` outside the popup, which starts the calendar plugins at login.
  - A calendar plugin is one object for the whole of Plasma, and every answer it gives is added to every `Calendar`'s `daysModel` whose days it covers. So one model holds several copies of an event, and QML gets no event id to tell copies from twins. `EventStore` shows an event once unless something visible differs (title, description, times, type, colour); never count copies.
  - Do Not Disturb is the notification server's `Inhibited` D-Bus property. The bell switches it by invoking the "toggle do not disturb" action of plasmashell's kglobalaccel component, which KDE's widget registers even with no keys set, unlike `activate widget <id>`.
  - A timed Do Not Disturb (the bell's menu, the clock's timer) is an `Inhibit` on the notification server, held by `common/QuietHold.qml`. It works from inside plasmashell, needs no write to KDE's settings and goes when Plasma does. Keep the reply's cookie in a `var` and hand it back as it came: it is a D-Bus uint32, which an `int` property loses. KDE's toggle revokes every such hold, so handing back a cookie that is already gone is normal.
  - `InhibitionControl.isManuallyInhibited` only changes while `org.kde.Solid.PowerManagement` is on the bus, so a stand-in needs that name too.
  - `ScreenBrightnessControl.isBrightnessAvailable` is true even with no screen it can dim; check that `displays` has rows too.
  - Row 0 of `Mpris2Model` is the multiplexer ("whichever is playing"), so two players make three rows; `currentIndex` is writable.
  - `ConnectionIcon.connectionIcon` ends in `-locked` while a VPN or WireGuard connection run by NetworkManager is up. It never ends in `-limited` unless its `connectivity` property is bound to `NetworkStatus.connectivity`, and `-locked` wins over it, so the no-internet badge reads `NetworkStatus.connectivity` itself.
  - KDE Connect can list one phone notification twice with only one copy answerable, so the phone panel keeps the copy with `repliable`. The reply being typed lives on the panel, by notification id, because delegates are rebuilt when a notification changes.
  - A PlasmoidItem with no `toolTipMainText` shows its name and description as a tooltip over the whole widget, on top of any inner tooltips. Set both tooltip texts to `""` when the widget's parts have their own.
- Comments explain why, in plain sentences, with British spelling.

## Checking a change

```bash
tools/check.sh                       # every package: loads in plasmawindowed, fails on QML errors
tools/check.sh org.m3.dock           # one package
SHOTS=/some/dir tools/check.sh ...   # also saves <id>-compact.png / <id>-full.png, on a dark background
LIVEBUS=1 SHOTS=... tools/check.sh org.m3.media   # use the session bus to picture live players (read only)
```

Private-bus runs also get their own `XDG_RUNTIME_DIR`: a private Akonadi otherwise replaces the real one's sockets in `/run/user/<uid>/akonadi/` and cuts the live clock, Merkuro and the launcher off until `akonadictl restart`. Any other harness must do the same. Never use LIVEBUS for org.m3.clock: its calendar plugin talks to the real Akonadi, which then creates a default iCal resource in the test's temporary data dir (check.sh refuses it). Network, Bluetooth, audio and battery are visible even on the private bus. Media players, notification history and windows are not. A whole test session works too, with nothing of yours in it: `kwin_wayland --virtual` running plasmashell with its own `HOME`, `XDG_RUNTIME_DIR` and D-Bus. Windows are visible from plasmawindowed (it talks to the live compositor) once `currentActivityOnly` is off in a temporary copy, which is how the dock's slot order was checked; focus, minimise and drag still need the real panel.

## Releasing

For a release, bump `KPlugin.Version` in the `metadata.json` of each widget that changed, commit, then run `tools/build.sh`, which writes `dist/<id>-<version>.tar.xz` from the working tree (so build from a clean one). Test each one with `kpackagetool6 -t Plasma/Applet -p "$(mktemp -d)" -i <archive>`. GitHub releases carry these per-widget archives, not an RPM.

`packaging/` still builds a single RPM of all eight (`packaging/build-rpm.sh`; widgets carry their own versions, so the spec's `%check` only wants each one to have a version), but it is not published.
