#!/usr/bin/python3
"""Volume and brightness keys for the OSDs.

listen   take the keys, print a command per press or repeat, give them back on exit;
         relay the screen brightness ("level 0.25" and "label Name" out, "set 0.3" in)
restore  give everything back to KDE and remove the autostart entry and launcher
"""
import ctypes, os, signal, subprocess, sys
from pathlib import Path
from gi.repository import Gio, GLib, GLibUnix

VOL_DOWN, VOL_MUTE, VOL_UP, SHIFT = 0x01000070, 0x01000071, 0x01000072, 0x02000000
BRIGHT_UP, BRIGHT_DOWN = 0x010000b2, 0x010000b3

def kmix(action):
    return ["kmix", action, "Audio Volume", action]

def powerdevil(action):
    return ["org_kde_powerdevil", action, "Power Management", action]

# command, key, KDE's own action for that key
VOLUME = [
    ("up", VOL_UP, kmix("increase_volume")),
    ("down", VOL_DOWN, kmix("decrease_volume")),
    ("fineUp", SHIFT | VOL_UP, kmix("increase_volume_small")),
    ("fineDown", SHIFT | VOL_DOWN, kmix("decrease_volume_small")),
    ("mute", VOL_MUTE, kmix("mute")),
]
BRIGHTNESS = [
    ("brightUp", BRIGHT_UP, powerdevil("Increase Screen Brightness")),
    ("brightDown", BRIGHT_DOWN, powerdevil("Decrease Screen Brightness")),
    ("brightFineUp", SHIFT | BRIGHT_UP, powerdevil("Increase Screen Brightness Small")),
    ("brightFineDown", SHIFT | BRIGHT_DOWN, powerdevil("Decrease Screen Brightness Small")),
]
SCREEN = "org.kde.ScreenBrightness"
SCREEN_PATH = "/org/kde/ScreenBrightness"
CONTEXT = "volume-osd"    # tags our own brightness changes, so they are not echoed
COMPONENT = "volume-osd"
AUTOSTART = Path.home() / ".config/autostart/volume-osd.desktop"
LAUNCHER = Path.home() / ".local/share/applications/volume-osd.desktop"

bus = None

def connect():
    global bus
    bus = Gio.bus_get_sync(Gio.BusType.SESSION)

def call(name, path, interface, method, signature=None, *args):
    value = GLib.Variant(signature, args) if signature else None
    return bus.call_sync(name, path, interface, method, value, None, 0, -1, None)

def accel(method, signature, *args):
    return call("org.kde.kglobalaccel", "/kglobalaccel", "org.kde.KGlobalAccel",
                method, signature, *args)

def ours(command):
    return [COMPONENT, command, "Volume OSD", command]

def keys(key):
    return [([key, 0, 0, 0],)] if key else []

def take(bindings):
    for command, key, theirs in bindings:
        accel("setForeignShortcutKeys", "(asa(ai))", theirs, [])
        accel("doRegister", "(as)", ours(command))
        accel("setShortcutKeys", "(asa(ai)u)", ours(command), keys(key), 2 | 4)

def give_back():
    for command, key, theirs in VOLUME + BRIGHTNESS:
        accel("unregister", "(ss)", COMPONENT, command)
        accel("setForeignShortcutKeys", "(asa(ai))", theirs, keys(key))

def kde_popup(enabled):
    for entry in ("VolumeOsd", "MuteOsd"):
        value = ["--delete"] if enabled else ["false"]
        subprocess.run(["kwriteconfig6", "--file", "plasmaparc", "--group", "General",
                        "--key", entry, *value], check=True)
    for method in ("unloadModule", "loadModule"):    # reread the setting
        call("org.kde.kded6", "/kded", "org.kde.kded6", method, "(s)", "audioshortcutsservice")

def write_entries():
    here = Path(__file__).resolve().parent
    entry = "[Desktop Entry]\nType=Application\nName=OSD\n"
    # The pause lets the old listener hand the keys back before the new one takes them
    restart = f"qs kill -p {here}; sleep 1; exec qs -p {here} -d"
    for path, text in (
        (AUTOSTART, f"Exec=qs -p {here} -d\nNoDisplay=true\n"),
        (LAUNCHER, "Comment=Start or restart the volume and brightness OSD\n"
                   f'Exec=sh -c "{restart}"\nIcon=audio-volume-high\n'
                   "StartupNotify=false\nCategories=Utility;\n"),
    ):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(entry + text)

def find_screen():
    """Object path and properties of the built-in display, else the first one."""
    try:
        names = call(SCREEN, SCREEN_PATH, "org.freedesktop.DBus.Properties", "Get",
                     "(ss)", SCREEN, "DisplaysDBusNames").unpack()[0]
        found = []
        for name in names:
            path = f"{SCREEN_PATH}/{name}"
            props = call(SCREEN, path, "org.freedesktop.DBus.Properties", "GetAll",
                         "(s)", SCREEN + ".Display").unpack()[0]
            found.append((path, props))
    except GLib.Error as error:
        print("no screen brightness:", error.message, file=sys.stderr)
        return None
    return max(found, key=lambda s: s[1]["IsInternal"], default=None)

def listen():
    # The OSD SIGKILLs its children, which would skip the handover. So the
    # process it started only waits, and a child that outlives it does the work.
    child = os.fork()
    if child:
        sys.exit(os.waitpid(child, 0)[1] != 0)
    ctypes.CDLL(None).prctl(1, signal.SIGTERM)       # told when the parent dies
    connect()
    loop = GLib.MainLoop()
    for sig in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        GLibUnix.signal_add(GLib.PRIORITY_HIGH, sig, loop.quit)

    def say(line):
        try:
            print(line, flush=True)
        except BrokenPipeError:
            loop.quit()

    def on_key(*event):
        _, _, _, _, name, params = event
        command = params.unpack()[1]
        if command == "mute" and name == "globalShortcutRepeated":
            return
        say(command)

    screen = find_screen()

    def on_brightness(*event):
        name, value, _, context = event[5].unpack()
        if screen[0].endswith("/" + name) and context != CONTEXT:
            say(f"level {value / screen[1]['MaxBrightness']}")

    pending = b""

    def on_input(fd, condition):
        nonlocal pending
        data = os.read(fd, 4096)
        *lines, pending = (pending + data).split(b"\n")
        if lines and screen:          # only the latest request matters
            value = round(float(lines[-1].split()[1]) * screen[1]["MaxBrightness"])
            # flag 1: no Plasma popup
            call(SCREEN, screen[0], SCREEN + ".Display", "SetBrightnessWithContext",
                 "(ius)", value, 1, CONTEXT)
        return bool(data)

    write_entries()
    kde_popup(False)
    take(VOLUME)
    if screen:
        take(BRIGHTNESS)
        say(f"label {screen[1]['Label']}")
        say(f"level {screen[1]['Brightness'] / screen[1]['MaxBrightness']}")
        bus.signal_subscribe(SCREEN, SCREEN, "BrightnessChanged", SCREEN_PATH,
                             None, 0, on_brightness)
        GLib.io_add_watch(0, GLib.PRIORITY_DEFAULT,
                          GLib.IOCondition.IN | GLib.IOCondition.HUP, on_input)
    path = "/component/" + COMPONENT.replace("-", "_")
    for name in ("globalShortcutPressed", "globalShortcutRepeated"):
        bus.signal_subscribe("org.kde.kglobalaccel", "org.kde.kglobalaccel.Component",
                             name, path, None, 0, on_key)
    try:
        loop.run()
    finally:
        give_back()

def restore():
    connect()
    give_back()
    kde_popup(True)
    AUTOSTART.unlink(missing_ok=True)
    LAUNCHER.unlink(missing_ok=True)

{"listen": listen, "restore": restore}[sys.argv[1]]()
