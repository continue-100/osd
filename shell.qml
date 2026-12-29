//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import "volume.js" as Volume

ShellRoot {
    id: root

    // The default output, on PipeWire's cubic scale. Capped at 100 on the dial.
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: sink?.audio ?? null
    readonly property real volume: Math.min(1, audio?.volume ?? 0)
    readonly property bool muted: audio?.muted ?? false
    property bool settled: false        // ignore the values arriving on startup
    property real wanted: -1            // last volume we asked for
    // Media player currently playing, if any (apps that speak MPRIS)
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? null

    function apply(v) {
        if (!audio) return
        wanted = v
        audio.muted = false
        audio.volume = v
        volumeOsd.show()
    }
    function step(dir, small) { volumeOsd.fine = small; apply(Volume.step(volume, dir, small)) }
    function toggleMute() {
        if (!audio) return
        audio.muted = !audio.muted
        volumeOsd.show()
    }

    // Screen brightness, 0..1, as keys.py reports it. Never below 1%: 0 can
    // leave the screen dark.
    property real brightness: 0
    property string screenName: ""
    readonly property real dimmest: 0.01
    function applyBrightness(v) {
        if (!screenName) return
        brightness = Math.max(dimmest, v)
        listener.write("set " + brightness + "\n")
        brightnessOsd.show()
    }
    function stepBrightness(dir, small) {
        brightnessOsd.fine = small
        applyBrightness(Volume.step(brightness, dir, small))
    }

    // Owns the volume and brightness keys while the OSD runs; reports presses and
    // repeats, and carries the brightness both ways
    Process {
        id: listener
        command: ["/usr/bin/python3", Quickshell.shellPath("keys.py"), "listen"]
        running: true
        stdinEnabled: true
        property bool known: false      // the first level is not a change
        stdout: SplitParser {
            onRead: line => {
                const space = line.indexOf(" ")
                const word = space < 0 ? line : line.slice(0, space)
                const rest = line.slice(space + 1)
                if (word === "label") root.screenName = rest
                else if (word === "level") {
                    root.brightness = Number(rest)
                    if (listener.known) { brightnessOsd.fine = false; brightnessOsd.show() }
                    listener.known = true
                }
                else if (word === "mute") root.toggleMute()
                else if (word.startsWith("bright"))
                    root.stepBrightness(word.endsWith("Up") ? 1 : -1, word.includes("Fine"))
                else root.step(word.endsWith("Up") || word === "up" ? 1 : -1, word.startsWith("fine"))
            }
        }
    }

    // Without this the sink's properties are not populated
    PwObjectTracker { objects: [root.sink] }

    // Show the dial for changes made elsewhere too
    onVolumeChanged: {
        if (!settled) return
        if (Math.abs(volume - wanted) > 0.005) volumeOsd.fine = false
        volumeOsd.show()
    }
    onMutedChanged: if (settled) volumeOsd.show()
    onSinkChanged: { settled = false; settle.restart() }
    Timer { id: settle; interval: 500; running: true; onTriggered: root.settled = true }
    // qs -p ~/osd ipc call osd up
    IpcHandler {
        target: "osd"
        function up(): void { root.step(1, false) }
        function fineUp(): void { root.step(1, true) }
        function down(): void { root.step(-1, false) }
        function fineDown(): void { root.step(-1, true) }
        function set(percent: int): void { volumeOsd.fine = false; root.apply(Volume.clamp(percent / 100)) }
        function mute(): void { root.toggleMute() }
        function pin(): bool { return volumeOsd.togglePin() }
        function grab(path: string): void { volumeOsd.grab(path) }
    }

    IpcHandler {
        target: "brightness"
        function up(): void { root.stepBrightness(1, false) }
        function fineUp(): void { root.stepBrightness(1, true) }
        function down(): void { root.stepBrightness(-1, false) }
        function fineDown(): void { root.stepBrightness(-1, true) }
        function set(percent: int): void { brightnessOsd.fine = false; root.applyBrightness(Volume.clamp(percent / 100)) }
        function pin(): bool { return brightnessOsd.togglePin() }
        function grab(path: string): void { brightnessOsd.grab(path) }
    }

    Osd {
        id: volumeOsd
        value: root.volume
        muted: root.muted
        onStepped: (dir, small) => root.step(dir, small)

        // Track, artist and app of whatever is playing
        Marquee {
            width: parent.width
            active: volumeOsd.shown
            text: root.player?.trackTitle ?? ""
            color: "#f4f4f6"
            font.pixelSize: 18
        }
        Marquee {
            width: parent.width
            active: volumeOsd.shown
            text: root.player?.trackArtist ?? ""
            color: "#d0d0d6"
            font.pixelSize: 15
        }
        Marquee {
            width: parent.width
            active: volumeOsd.shown
            text: root.player?.identity ?? ""
            color: "#a8a8b0"
            font.pixelSize: 13
        }
    }

    Osd {
        id: brightnessOsd
        mirrored: true
        value: root.brightness
        stops: Volume.stops.filter(p => p >= root.dimmest * 100)
        fineStops: Volume.fineStops.filter(p => p >= root.dimmest * 100)
        onStepped: (dir, small) => root.stepBrightness(dir, small)

        Marquee {
            width: parent.width
            active: brightnessOsd.shown
            text: root.screenName
            color: "#a8a8b0"
            font.pixelSize: 13
        }
    }
}
