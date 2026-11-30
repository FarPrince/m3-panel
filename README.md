# M3 Panel

Material 3 Expressive widgets for the KDE Plasma 6 panel, modelled on the bar in [caelestia-kde](https://github.com/caelestia-kde/caelestia). They are ordinary plasmoids that sit on your existing panel next to [M3 Workspaces](https://github.com/FarPrince/m3-workspaces). They are QML only and have no build step. They use the same colours as M3 Workspaces: Material dark-scheme tones from your Plasma accent.

| Widget | Id | What it does |
| --- | --- | --- |
| M3 Dock | `org.m3.dock` | Pinned apps first, then other running apps. Dots count windows, minimised ones included; the focused app's dots join into a bar. An app asking for attention pulses red, then stays red until you go to it, and a speaker marks one playing sound (click it to mute). Hover an app for live previews of its windows: click one to go to it, and middle-click it or press × to close it. Click an app to start it or bring its window forward (clicking the app you're already in does nothing), and click again to cycle through its windows, or set it to show them all in KWin's Window View. Middle-click opens a new window, scrolling cycles an app's windows, and right-click opens a menu like KDE's task manager's: recent places and files (web pages too), the app's own actions (System Settings' pages, a browser's private window), media controls and Mute, Move to Desktop, pin or unpin, More (move, resize, minimise, maximise, fullscreen, keep above or below), configure, close and force close. Recent places need `sqlite3`. Pinned apps keep their slot whether or not they are running. Drag apps to reorder them, drag another app in among the pinned ones to pin it, and drag a pinned app off the dock to unpin it. Drop an app from Kickoff to pin it, or files on an app to open them in it; holding a drag over an app brings its window forward. With many apps open the icons shrink to keep the dock within a share of the screen (half, by default). The gap between pinned and other apps can be turned off or resized in the settings. Meta+1…Meta+0 open the matching entry. |
| M3 Clock | `org.m3.clock` | The time in bold digits in your desktop font, with an optional date and seconds, stacked on a vertical panel. Click for a calendar after the m3-widgets one: a side rail with the month (event dots, the shown days highlighted), a countdown timer and world clocks, and Schedule, Day, 3 days and Week views of your Plasma calendar events. The popup widens for the multi-day views. While the timer runs, the pill shows the countdown and fills as it goes; when it ends you get KDE's timer notification. |
| M3 Status Icons | `org.m3.status` | Caps Lock, microphone (while muted or recording), volume, Bluetooth (one icon per connected device), network, battery and KDE Connect phones (with their battery level; click one for Ring, Browse, Share file and its notifications). Volume and battery can show a percentage. Each icon appears only when it has something to say. Scroll over volume to change it, middle-click to mute, and click to open the matching Plasma applet. |
| M3 Launcher Button | `org.m3.launcher` | Your distribution's logo. Click opens KDE's Application Launcher (Kickoff), as the Meta key does; keep Kickoff on a panel, since its popup opens at its own button. Its settings can run a command instead, such as `m3-launcher toggle` for [m3-launcher](https://github.com/FarPrince/m3-launcher). |
| M3 Media | `org.m3.media` | Album art, title, artist and play/pause for the current player. Scroll skips tracks and middle-click plays or pauses. The pill fills as the track plays; click it for a cover-art player with a wavy seek bar, shuffle, repeat and a button that raises the player. Hides when nothing is open. |
| M3 Keep Awake | `org.m3.keepawake` | A coffee cup that blocks sleep and screen locking. It is the same switch as "Manually block sleep" in Plasma's battery applet. |
| M3 Notifications | `org.m3.notifications` | A bell with an unread count. Click for the notification history and a Do Not Disturb switch, and middle-click toggles Do Not Disturb. The history groups notifications by app (each phone app from KDE Connect gets its own group): an app with several shows its newest two under a heading, which can show the rest or clear them all. Transfers (Dolphin copies, downloads) sit above the history with a progress bar, Pause/Resume and Cancel, then say whether they finished, failed or were cancelled; click a finished one to open what it made. The app's own buttons (Reply, Open…) appear under each notification, clicking a notification does what the app set for it (or opens its file), and the X on hover removes it. Plasma still shows the popups. |
| M3 Weather | `org.m3.weather` | The condition icon and temperature from [Open-Meteo](https://open-meteo.com) (no key or account). Click for the current conditions, a 24-hour chart, and the week ahead. The chart shows the temperature with the condition icon, chance and amount of rain, and wind speed and direction every few hours; point at any hour to read its condition ("Light rain", "Sunny"), what would fall (rain, drizzle, sleet, snow, hail, freezing rain or drizzle) and its numbers. Search for your place in its settings; there is no default place. |

KDE's own System Tray stays on the panel. Once M3 Status Icons is there, you can hide the duplicate entries yourself: open the tray's settings (right-click the tray's arrow → Configure System Tray → Entries) and set **Networks**, **Bluetooth**, **Audio Volume** and **Power and Battery** to "Always hidden".

## Install

### From a release

Each [release](https://github.com/FarPrince/m3-panel/releases) has one `org.m3.<name>-<version>.tar.xz` per widget, so you can take only the ones you want:

```bash
kpackagetool6 -t Plasma/Applet -i org.m3.dock-*.tar.xz      # first install
kpackagetool6 -t Plasma/Applet -u org.m3.dock-*.tar.xz      # update
systemctl --user restart plasma-plasmashell                 # so Plasma loads new versions
```

You can also install a downloaded archive from the panel: Add Widgets… → Get New → Install Widget From Local File.

### From the source

```bash
tools/install.sh all                         # or: tools/install.sh org.m3.dock org.m3.clock
systemctl --user restart plasma-plasmashell  # so Plasma loads new versions
```

Then add the widgets from the panel's "Add Widgets…" list (search "M3"). `tools/build.sh` makes one `.tar.xz` per widget in `dist/`, and each one installs with `kpackagetool6 -t Plasma/Applet -i <file>`.

## If Plasma won't start

QML errors only ever break the widget they're in, but the KDE modules these widgets use are native code and could, after a bad update, crash plasmashell at login. To get your desktop back, open a terminal (or a text console with Ctrl+Alt+F3) and, from the source folder, run:

```bash
tools/safe-mode.sh
```

It moves your m3 widgets out of Plasma's widget folder (into `~/.local/share/m3-panel-safe-mode`). Then start Plasma again:

```bash
systemctl --user reset-failed plasma-plasmashell; systemctl --user restart plasma-plasmashell
```

Plasma shows each missing widget as a placeholder and keeps your layout and settings. Once the cause is fixed, `tools/safe-mode.sh --restore` puts the widgets back. The script doesn't change any of Plasma's own files or settings.

Without the source folder, do the same by hand: `mkdir -p ~/.local/share/m3-panel-safe-mode && mv ~/.local/share/plasma/plasmoids/org.m3.* ~/.local/share/m3-panel-safe-mode/`.

## Notes

- Status icons, keep-awake, media and notifications use Plasma's own private QML modules, the same ones its applets use. A Plasma update can change those. Each status icon loads on its own, so if a module breaks, that icon disappears and the rest stay.
- The dock can copy your pins from KDE's task manager: Configure M3 Dock → "Copy pins from KDE's task manager". This only reads Plasma's config.
- Fonts: Material Icons Round (Apache 2.0) is bundled. Text uses your desktop font.
