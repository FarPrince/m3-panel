<h1 align="center">M3 Panel</h1>

<p align="center">
  <b>Material 3 Expressive widgets for the KDE Plasma 6 panel.</b><br>
  Eight plasmoids modelled on the bar in <a href="https://github.com/caelestia-kde/caelestia">caelestia-kde</a>. QML only, no build step.
</p>

<p align="center">
  <img src="docs/images/panel.png" width="760" alt="A Plasma panel with the M3 launcher, dock, keep awake, weather, status, notifications and clock widgets, and the clock's calendar popup open below it">
</p>

They are ordinary plasmoids that sit on your existing panel next to [M3 Workspaces](https://github.com/FarPrince/m3-workspaces), and use the same colours: Material dark-scheme tones from your Plasma accent. Take only the ones you want.

## The widgets

| Widget | Look | Id | In short |
| --- | --- | --- | --- |
| **M3 Dock** | <img src="docs/images/dock.png" width="233" alt="The M3 Dock with five pinned apps"> | `org.m3.dock` | Pinned and running apps, with window previews and a full right-click menu |
| **M3 Clock** | <img src="docs/images/clock.png" width="152" alt="The M3 Clock pill showing the date and time"> | `org.m3.clock` | Time and date, a calendar popup, a countdown timer and world clocks |
| **M3 Status Icons** | <img src="docs/images/status.png" width="153" alt="The M3 Status Icons pill with a phone, network and battery"> | `org.m3.status` | Caps Lock, microphone, volume, Bluetooth, network, battery and KDE Connect phones |
| **M3 Launcher Button** | <img src="docs/images/launcher.png" width="66" alt="The M3 Launcher Button"> | `org.m3.launcher` | Your distribution's logo. Opens Kickoff, or any command |
| **M3 Media** | <img src="docs/images/media.png" width="298" alt="The M3 Media pill with a track playing"> | `org.m3.media` | Album art, title and play/pause for the current player, with a cover-art popup |
| **M3 Keep Awake** | <img src="docs/images/keepawake.png" width="66" alt="The M3 Keep Awake button"> | `org.m3.keepawake` | A coffee cup that blocks sleep and screen locking |
| **M3 Notifications** | <img src="docs/images/notifications.png" width="66" alt="The M3 Notifications bell"> | `org.m3.notifications` | A bell that opens KDE's own Notifications widget |
| **M3 Weather** | <img src="docs/images/weather.png" width="90" alt="The M3 Weather pill showing 8 degrees"> | `org.m3.weather` | Condition and temperature from [Open-Meteo](https://open-meteo.com), no key or account |

<details>
<summary><b>M3 Dock in detail</b></summary>

Pinned apps first, then other running apps. Dots count windows (minimised ones included), and the focused app's dots join into a bar. An app asking for attention pulses red, then stays red until you go to it. A speaker marks one playing sound (click it to mute).

- **Previews.** Hover an app for live previews of its windows. Click one to go to it, and middle-click it or press × to close it.
- **Click** an app to start it or bring its window forward (clicking the app you're already in does nothing). Click again to cycle through its windows, or set it to show them all in KWin's Window View. Middle-click opens a new window and scrolling cycles an app's windows.
- **Right-click** opens a menu like KDE's task manager's: your Places for a file manager, otherwise recent places and files (web pages too), the app's own actions (System Settings' pages, a browser's private window), media controls and Mute, Move to Desktop, pin or unpin, More (move, resize, minimise, maximise, fullscreen, keep above or below, hide from screen sharing), configure, close and force close. Recent places need `sqlite3`.
- **Pinning and reordering.** Pinned apps keep their slot whether or not they're running. Drag apps to reorder them, drag another app in among the pinned ones to pin it, and drag a pinned app off the dock to unpin it. Drop an app from Kickoff to pin it, or files on an app to open them in it. Holding a drag over an app brings its window forward.
- **Minimising.** Windows shrink into their app's icon and come back out of it, with KWin's default Squash effect.
- **Layout.** With many apps open the icons shrink to keep the dock within a share of the screen (half by default). The gap between pinned and other apps can be turned off or resized in the settings.
- **Meta+1…Meta+9** open the matching entry. The tenth has no keys until you give it some in System Settings → Shortcuts.

</details>

<details>
<summary><b>M3 Clock in detail</b></summary>

<p align="center">
  <img src="docs/images/clock-popup.png" width="560" alt="The M3 Clock calendar popup with the month, a timer, world clocks and a schedule of events">
</p>

The time in bold digits in your desktop font, with an optional date and seconds, stacked on a vertical panel. Click for a calendar after the m3-widgets one: a side rail with the month (event dots, the shown days highlighted), a countdown timer and world clocks, and Schedule, Day, 3 days and Week views of your Plasma calendar events. Click an event to read its notes and open their links. The popup widens for the multi-day views.

While the timer runs, the pill shows the countdown and fills as it goes. When it ends you get KDE's timer notification and an alarm sound (the settings can turn it off). The edit chip beside the preset lengths takes any other length: `5`, `1:30`, `1h 20m` or `90s`. It also takes a time to run until, such as `at 15:30` or `3pm`, which starts at once. The bell on the timer turns on Do Not Disturb while a timer runs. A timer carries on after Plasma restarts.

The pill can also show your next event with its title and time ("in 12 min"), starting an hour before it by default. It's off at first, because it loads your calendars at login: turn it on in the settings.

</details>

<details>
<summary><b>Status Icons, Launcher Button, Media, Notifications and Weather in detail</b></summary>

**M3 Status Icons.** Caps Lock, microphone (while muted or recording), volume, Bluetooth (one icon per connected device), network (with a lock while a NetworkManager VPN is up, and a warning while there is no internet), power profile (when it isn't Balanced), battery and KDE Connect phones (with battery level; click one for Ring, Browse, Share file and its notifications, which you can reply to where the app allows it). Volume and battery can show a percentage. Each icon appears only when it has something to say. Scroll over volume to change it, or over battery to change the screen's brightness. Middle-click volume or the microphone to mute it, and click an icon to open the matching Plasma applet. The microphone's tooltip names the apps using it. On Wi-Fi that wants you to sign in, clicking the network icon opens the sign-in page. Both network warnings need NetworkManager's connectivity check, which most distributions turn on.

**M3 Launcher Button.** Click opens KDE's Application Launcher (Kickoff), as the Meta key does. Right-click has Lock Screen, Log Out, Restart and Shut Down, the last three with KDE's own confirmation. Keep Kickoff on a panel, since its popup opens at its own button. The settings can run a command instead, such as `m3-launcher toggle` for [m3-launcher](https://github.com/FarPrince/m3-launcher).

**M3 Media.** Album art, title, artist and play/pause for the current player. Scroll skips tracks and middle-click plays or pauses. The pill fills as the track plays. Click it for a cover-art player with a wavy seek bar, shuffle, repeat and a button that raises the player. With two or more players open, it also lets you pick which one to follow. Hides when nothing is open.

**M3 Keep Awake.** The same switch as "Manually block sleep" in Plasma's battery applet. Right-click to keep awake for 30 minutes, 1, 2 or 4 hours; the button shows the time left.

**M3 Notifications.** A bell in the panel's pill, crossed out while Do Not Disturb is on. It fills and shows a number while notifications are unread (the setting can turn that off). Middle-click turns Do Not Disturb on or off, and right-click turns it on for an hour, until this evening (20:00) or until tomorrow (06:00). A timed one ends early if Plasma restarts. Click opens KDE's own Notifications widget (history, transfers, Do Not Disturb). That widget has to be in the System Tray (hidden is fine) and have a keyboard shortcut set (right-click it → Configure → Keyboard Shortcuts). Without one, the click opens System Settings' Notifications page and the tooltip says how to set it, because Plasma only registers the shortcut once it has keys.

<p align="center">
  <img src="docs/images/weather-popup.png" width="330" alt="The M3 Weather popup with current conditions, a 24-hour chart and the week ahead">
</p>

**M3 Weather.** Condition icon and temperature, with an umbrella and a time when rain or snow is due within three hours. Click for current conditions, when it will rain, sunrise, sunset and UV, a 24-hour chart and the week ahead. The chart shows temperature with the condition icon, chance and amount of rain, and wind speed and direction every few hours. Click a day to see its hours, sun times and UV instead, and click it again to go back. Point at any hour to read its condition, what would fall (rain, drizzle, sleet, snow, hail, freezing rain or drizzle) and its numbers. Search for your place in its settings; there is no default place.

</details>

KDE's own System Tray stays on the panel. Once M3 Status Icons is there, you can hide the duplicates: right-click the tray's arrow → Configure System Tray → Entries, and set **Networks**, **Bluetooth**, **Audio Volume** and **Power and Battery** to "Always hidden".

## Install

### From a release

Each [release](https://github.com/FarPrince/m3-panel/releases) has one `org.m3.<name>-<version>.tar.xz` per widget:

```bash
kpackagetool6 -t Plasma/Applet -i org.m3.dock-*.tar.xz      # first install
kpackagetool6 -t Plasma/Applet -u org.m3.dock-*.tar.xz      # update
systemctl --user restart plasma-plasmashell                 # so Plasma loads new versions
```

You can also install a downloaded archive from the panel: Add Widgets… → Get New → Install Widget From Local File.

### From source

```bash
tools/install.sh all                         # or: tools/install.sh org.m3.dock org.m3.clock
systemctl --user restart plasma-plasmashell  # so Plasma loads new versions
```

Then add the widgets from the panel's "Add Widgets…" list (search "M3"). `tools/build.sh` makes one `.tar.xz` per widget in `dist/`.

<details>
<summary><b>If Plasma won't start</b></summary>

QML errors only break the widget they're in, but the KDE modules these widgets use are native code and could, after a bad update, crash plasmashell at login. To get your desktop back, open a terminal (or a text console with Ctrl+Alt+F3) and, from the source folder, run:

```bash
tools/safe-mode.sh
```

It moves your m3 widgets out of Plasma's widget folder (into `~/.local/share/m3-panel-safe-mode`). Then start Plasma again:

```bash
systemctl --user reset-failed plasma-plasmashell; systemctl --user restart plasma-plasmashell
```

Plasma shows each missing widget as a placeholder and keeps your layout and settings. Once the cause is fixed, `tools/safe-mode.sh --restore` puts the widgets back. The script doesn't change any of Plasma's own files or settings.

Without the source folder, do it by hand: `mkdir -p ~/.local/share/m3-panel-safe-mode && mv ~/.local/share/plasma/plasmoids/org.m3.* ~/.local/share/m3-panel-safe-mode/`.

</details>

## Notes

- Status icons, keep-awake, media and notifications use Plasma's own private QML modules, the same ones its applets use. A Plasma update can change those. Each status icon loads on its own, so if a module breaks, that icon disappears and the rest stay.
- The dock can copy your pins from KDE's task manager (Configure M3 Dock → "Copy pins from KDE's task manager"). This only reads Plasma's config.
- Fonts: Material Icons Round (Apache 2.0) is bundled. Text uses your desktop font.

## Contributing

[CLAUDE.md](CLAUDE.md) covers the layout and conventions. `tools/check.sh` loads every package in `plasmawindowed` and fails on QML errors.

## License

GPL-3.0-or-later. See [LICENSE](LICENSE). The bundled Material Icons Round font is Apache 2.0.
