# osd

A volume and brightness OSD for KDE Plasma on Wayland: a large dial on the left fifth of the screen that turns clockwise as the volume rises, with the current level and track beside a fixed marker. Screen brightness gets a mirrored dial on the right.

Built with [Quickshell](https://quickshell.org) (QML).

| Normal | Fine (Shift) | Muted |
|:---:|:---:|:---:|
| <img src="docs/normal.png" width="240" alt="Dial at 40 with track details"> | <img src="docs/fine.png" width="240" alt="Dial zoomed to 20 through 30 around 25"> | <img src="docs/muted.png" width="240" alt="Muted dial with the level dimmed"> |

<sub>Captured over a test backdrop with placeholder track details.</sub>

## Features

- Controls the default PipeWire output and appears on any volume or mute change.
- Takes over the volume keys, with held-key repeat.
- Fine mode (Shift + volume keys) zooms the dial to 5 either side of the current level.
- Only marks values the keys can actually reach.
- Shows the playing track, artist and app (players that support MPRIS), scrolling long lines.
- Uses KWin's background blur and your KDE accent colour.
- Brightness works the same way on the right, with the display's name under the level. It controls the built-in screen (else the first display) and stops at 1% so the screen never goes dark.

## Requirements

- KDE Plasma 6 on Wayland (developed on KWin 6.8)
- PipeWire
- Quickshell 0.3 or newer
- Python 3 with PyGObject, at `/usr/bin/python3`

On Aurora and other Fedora Atomic systems, Quickshell has to be layered. This setup uses the `errornointernet/quickshell` COPR: enable it, run `rpm-ostree install quickshell`, then reboot.

## Run

```sh
git clone <this repo> ~/osd
qs -p ~/osd -d      # start
qs kill -p ~/osd    # stop
```

The first start also adds `~/.config/autostart/volume-osd.desktop`, so the OSD starts at login, and a **OSD** entry in the application launcher. Open that entry to bring the OSD back if it was killed, or to restart it if it is stuck.

## Controls

| Input | Effect |
|---|---|
| Volume Up / Down | Step by 5, or by 1 below 10 |
| Shift + Volume Up / Down | Step by 1, or by 0.5 below 10 |
| Mute | Toggle mute |
| Brightness Up / Down (with or without Shift) | Same steps, for the screen |
| Scroll on the dial | Same as the volume keys (Shift for fine steps) |

Each dial hides 2 seconds after the last change, or stays while the pointer is over it. It covers clicks on the area it occupies while visible.

## What it changes on your system

While running:

- The five volume and mute shortcuts and the four screen brightness shortcuts move from KDE to the OSD. They return to KDE when it stops.

Persistently:

- Plasma's volume and mute popups are turned off (`VolumeOsd` and `MuteOsd` in `plasmaparc`).
- The autostart and application launcher entries above are created.

To undo everything:

```sh
qs kill -p ~/osd
~/osd/keys.py restore
```

`restore` gives the keys their default bindings (Volume Up and Down, Monitor Brightness Up and Down, Shift + those, Volume Mute). Custom bindings you had on those actions are not remembered.

## Scripting

```sh
qs ipc -p ~/osd call osd up        # also: down, fineUp, fineDown, mute
qs ipc -p ~/osd call osd set 40    # whole percent
qs ipc -p ~/osd call osd pin       # keep on screen; run again to release
qs ipc -p ~/osd call brightness up # same functions, except mute
```

## Tweaks

| What | Where |
|---|---|
| Width | `implicitWidth` in `Osd.qml` |
| Tint over the blur | `fillColor` in `Dial.qml` |
| Step sizes | `stops` and `fineStops` in `Volume.qml` |
| Hide delay | `hideTimer` in `Osd.qml` |
| Lowest brightness | `dimmest` in `shell.qml` |
| Scroll speed for long titles | `speed` in `Marquee.qml` |

Blur strength is a KWin-wide setting: System Settings → Desktop Effects → Blur. A low value (around 4) keeps shapes behind the dial visible.

Volume is capped at 100. The percentages use PipeWire's cubic scale, the same one KDE shows, so equal steps already follow a perceptual curve.

## License

[GPLv3](LICENSE)
