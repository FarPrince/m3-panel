# M3 Panel

Material 3 Expressive widgets for the KDE Plasma 6 panel, modelled on the bar in [caelestia-kde](https://github.com/caelestia-kde/caelestia). They are ordinary plasmoids that sit on your existing panel next to [M3 Workspaces](https://github.com/FarPrince/m3-workspaces). They are QML only and have no build step. They use the same colours as M3 Workspaces: Material dark-scheme tones from your Plasma accent.

| Widget | Id | What it does |
| --- | --- | --- |
| M3 Dock | `org.m3.dock` | Pinned apps first, then other running apps. Dots count windows; the focused app's dots join into a bar. Click to start, focus or minimise. Middle-click opens a new window, scrolling cycles an app's windows, and right-click pins, unpins, closes or force-closes. Pinned apps keep their slot whether or not they are running. Drag pinned apps to reorder them. Meta+1…Meta+0 open the matching entry. |
| M3 Clock | `org.m3.clock` | The time in heavy Roboto Flex digits, with an optional date and seconds, stacked on a vertical panel. Click for a month calendar with your Plasma calendar events and any extra time zones you add. |
| M3 Status Icons | `org.m3.status` | Caps Lock, microphone (while muted or recording), volume, Bluetooth (one icon per connected device), network, battery and KDE Connect phones (with their battery level). Volume and battery can show a percentage. Each icon appears only when it has something to say. Scroll over volume to change it, middle-click to mute, and click to open the matching Plasma applet. |
| M3 Launcher Button | `org.m3.launcher` | Your distribution's logo. Click toggles [m3-launcher](https://github.com/FarPrince/m3-launcher). |
| M3 Media | `org.m3.media` | Album art, title, artist and play/pause for the current player. Scroll skips tracks, and clicking the title raises the player. Hides when nothing is open. |
| M3 Keep Awake | `org.m3.keepawake` | A coffee cup that blocks sleep and screen locking. It is the same switch as "Manually block sleep" in Plasma's battery applet. |
| M3 Notifications | `org.m3.notifications` | A bell with an unread count. Click for the notification history and a Do Not Disturb switch, and middle-click toggles Do Not Disturb. Plasma still shows the popups. |

KDE's own System Tray stays on the panel. Once M3 Status Icons is there, you can hide the duplicate entries yourself: open the tray's settings (right-click the tray's arrow → Configure System Tray → Entries) and set **Networks**, **Bluetooth**, **Audio Volume** and **Power and Battery** to "Always hidden".

## Install

### From the RPM (Fedora)

Download `m3-panel-<version>.noarch.rpm` from the [releases](https://github.com/FarPrince/m3-panel/releases) and install it:

```bash
sudo dnf install ./m3-panel-*.noarch.rpm
systemctl --user restart plasma-plasmashell  # or log out and back in
```

It puts all seven widgets in `/usr/share/plasma/plasmoids`. A copy you installed yourself in `~/.local/share/plasma/plasmoids` takes precedence over the RPM's, so remove those first (widgets already on the panel stay there): `for w in clock dock status launcher media keepawake notifications; do kpackagetool6 -t Plasma/Applet -r org.m3.$w; done`.

To build the RPM yourself: `packaging/build-rpm.sh` packages the committed tree into `rpmbuild/`.

### From the source

```bash
tools/install.sh all                         # or: tools/install.sh org.m3.dock org.m3.clock
systemctl --user restart plasma-plasmashell  # so Plasma loads new versions
```

Then add the widgets from the panel's "Add Widgets…" list (search "M3"). `tools/build.sh` makes one `.tar.xz` per widget in `dist/`, and each one installs with `kpackagetool6 -t Plasma/Applet -i <file>`.

## Notes

- Status icons, keep-awake, media and notifications use Plasma's own private QML modules, the same ones its applets use. A Plasma update can change those. Each status icon loads on its own, so if a module breaks, that icon disappears and the rest stay.
- The dock can copy your pins from KDE's task manager: Configure M3 Dock → "Copy pins from KDE's task manager". This only reads Plasma's config.
- Fonts: Material Icons Round (Apache 2.0) and Roboto Flex (OFL), both bundled.
