# Plasma Control Center

A macOS-style **Control Center** widget for **KDE Plasma 6**. Click one icon in your panel to get floating glass tiles for your everyday quick settings.

![Control Center main view and expanded Wi-Fi list](docs/screenshot.png)

## Features

- **Wi-Fi**: toggle on/off, see the connected network, and expand into a list of nearby networks to connect or disconnect.
- **Bluetooth**: toggle on/off, see what's connected, and expand into your paired devices with type icons and battery level.
- **Now Playing**: album art, title, artist and controls for any MPRIS media player.
- **Focus** (Do Not Disturb), **Night Light**, **Dark Mode** and **Airplane Mode** toggles.
- **Screenshot** (Spectacle region capture) and **Lock Screen** buttons.
- **Display** brightness and **Sound** volume sliders. Click the speaker to mute.
- **App shortcuts**: pin your favourite apps as tiles and launch them in one click.
- Liquid Glass styling: glossy tiles with specular edges, soft shadows, glass slider knobs and springy animations.
- Monochrome symbolic icons that follow your Plasma theme colors.
- No extra dependencies beyond tools most Plasma distros already ship.

## Requirements

- KDE Plasma **6.0 or newer**
- `nmcli` (NetworkManager) for Wi-Fi
- `bluetoothctl` (BlueZ) for Bluetooth
- `wpctl` (PipeWire / WirePlumber) for volume
- `busctl`, `kreadconfig6`, `kwriteconfig6`, `plasma-apply-colorscheme`. These are part of a normal Plasma install.
- `spectacle` (optional), for the screenshot button

Tested on Fedora with Plasma 6.8.

## Install

```bash
git clone https://github.com/tanvir-cpp/plasma-control-center.git
cd plasma-control-center
./install.sh
```

The widget is added to your panel automatically (at the end of the panel that holds the system tray). To install without touching your panel, run `./install.sh --no-panel` and add it yourself: right-click your panel, choose **Add or Manage Widgets…**, search **Control Center**, and drag it onto the panel.

To upgrade after pulling changes, run `./install.sh` again and restart Plasma:

```bash
systemctl --user restart plasma-plasmashell
```

## Uninstall

```bash
./uninstall.sh
```

This also removes the widget from your panel.

## Usage tips

- On the **Wi-Fi** and **Bluetooth** pills, click the round icon to toggle. Click anywhere else on the pill to open the list.
- For a secured Wi-Fi network you have never used, Plasma asks for the password. If no prompt appears, connect once through **Wi-Fi Settings…**.
- Click **Edit** in the footer to manage app shortcuts. Tap **+** to pick apps from a searchable list, and tap a tile's red badge to remove it. Click **Done** when finished.
- Press **Esc** to go back from a list, leave edit mode, or close the popup.

## How it works

The UI is plain QML (`package/contents/ui`). System actions go through a small shell helper, `package/contents/code/cc-toggle.sh`, which wraps `nmcli`, `bluetoothctl`, `kwriteconfig6` and friends:

- **Night Light** sets `kwinrc [NightColor] Active` and tells KWin to reload, so it follows your existing Night Light schedule.
- **Focus** sets `plasmanotifyrc [DoNotDisturb] NotificationsInhibitedUntil`.
- **Brightness** uses PowerDevil's D-Bus API.
- **Dark Mode** switches between Breeze Light and Breeze Dark.

## Known limitations

- No real blur behind the tiles, because Plasma does not let a widget popup request blur. The Liquid Glass look is built from tinted, mostly opaque tiles with specular edge highlights, soft shadows and glossy knobs instead.
- Dark Mode always switches between Breeze Light and Breeze Dark, not your custom color schemes.

## License

[MIT](LICENSE)
