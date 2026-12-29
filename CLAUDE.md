# CLAUDE.md

Volume and brightness OSD for KDE Plasma 6 / Wayland, written in Quickshell QML. See README.md for behaviour and usage.

## Files

- `shell.qml`: PipeWire, MPRIS and brightness wiring, IPC, the two `Osd` instances
- `Osd.qml`: one side's window, input, hiding, readout; `mirrored` puts it on the right
- `Dial.qml`: disc, graduations, marker, zoom geometry
- `Marquee.qml`: scrolling text line
- `Volume.qml`: step lists and stepping
- `keys.py`: owns the volume and brightness keys over KDE's global shortcut D-Bus service; relays `org.kde.ScreenBrightness`

## Design decisions (from the user; keep unless asked)

- Minimal styling: flat tinted disc, thin lines, no chrome, gradients or warning colours.
- Brightness mirrors volume on the right: same look and steps, higher values still on top.
- The circle passes through the screen's top-left and bottom-left corners and spans the left fifth.
- Graduations stay horizontal, and exist only for values a step can land on.
- Normal steps: 1 up to 10, then 5. Fine steps: 0.5 up to 10, then 1.
- Fine mode puts current ±5 at the top and bottom corners.
- Plain KWin blur, tint at 0.5 opacity. A blur falloff was considered and dropped.
- Shift works as in KDE (a separate global shortcut). The OSD never takes keyboard focus.

## Running and checking

```sh
qs -p . -d                       # start
qs kill -p .                     # stop
qs -p . log                      # warnings and errors
qs -p . ipc call osd pin         # hold on screen (toggle)
qs -p . ipc call osd grab /path/to/shot.png
```

There are no automated tests. Check changes by reading the log and looking at a grab.

- Brightness is tested with `ipc call brightness ...`; note it first (`Brightness` on `org.kde.ScreenBrightness` display0) and put it back.
- The OSD drives the real default sink and the real volume keys. Note the volume (`wpctl get-volume @DEFAULT_AUDIO_SINK@`) before testing and put it back.
- To fire a key without the keyboard: `gdbus call --session --dest org.kde.kglobalaccel --object-path /component/volume_osd --method org.kde.kglobalaccel.Component.invokeShortcut up`. This cannot simulate a held key.
- `grab` renders only the OSD's own content, so it never shows blur. Checking blur needs a screenshot; it captures the user's screen, so put a test pattern behind the dial, crop to that strip before viewing, and delete the full image.

## Pitfalls

- Hot reload keeps the old window size. Restart after changing window geometry.
- PipeWire volume in Quickshell is already cubic. Do not add another loudness curve.
- Devices store volume imprecisely, so stop comparisons in `Volume.qml` need their 0.1 slack.
- Set brightness with flag 1, or Plasma shows its own popup too. Our changes carry a context string so they are not echoed back.
- A newly added QML file can fail the hot reload ("is not a type"); touch `shell.qml` again.
- Sink properties are only valid while bound by `PwObjectTracker`.
- KDE "command" shortcuts fire once and do not repeat, hence the listener in `keys.py`.
- `qs kill` SIGKILLs child processes. `keys.py listen` forks so that a surviving child can hand the keys back.
- Track titles come from web pages: keep them `Text.PlainText`.
