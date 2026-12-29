import QtQuick
import Quickshell
import Quickshell.Wayland

// One side of the screen: the window, the dial, its readout and hiding.
PanelWindow {
    id: win

    property bool mirrored: false       // on the right edge instead of the left
    property real value: 0              // 0..1
    property bool muted: false
    property alias stops: dial.stops
    property alias fineStops: dial.fineStops
    default property alias details: column.data
    property bool shown: false
    property bool fine: false           // last step was fine: zoomed dial, smaller steps
    property bool pinned: false
    readonly property real away: (mirrored ? 1 : -1) * implicitWidth    // content.x when hidden
    signal stepped(int dir, bool small)

    function show() { shown = true; hideTimer.restart() }
    function togglePin(): bool { pinned = !pinned; show(); return pinned }
    function grab(path: string) { content.grabToImage(r => r.saveToFile(path)) }

    Timer {
        id: hideTimer
        interval: 2000
        onTriggered: if (!win.pinned && !hover.hovered) win.shown = false
    }

    anchors { left: !mirrored; right: mirrored; top: true; bottom: true }
    implicitWidth: screen ? Math.round(screen.width / 5) : 300
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: win.shown || Math.abs(content.x) < win.implicitWidth
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "volume-osd"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Only the dial takes input; the transparent corners click through.
    mask: Region {
        x: dial.cx - dial.radius
        y: dial.cy - dial.radius
        width: 2 * dial.radius
        height: width
        shape: RegionShape.Ellipse
    }

    BackgroundEffect.blurRegion: Region {
        x: content.x + dial.cx - dial.radius
        y: dial.cy - dial.radius
        width: win.shown || Math.abs(content.x) < win.implicitWidth ? 2 * dial.radius : 0
        height: width
        shape: RegionShape.Ellipse
    }

    Item {
        id: content
        width: win.width
        height: win.height
        x: win.shown ? 0 : win.away
        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        Dial {
            id: dial
            anchors.fill: parent
            mirrored: win.mirrored
            value: win.value
            zoom: win.fine ? 1 : 0
            Behavior on zoom { NumberAnimation { duration: 220; easing.type: Easing.InOutCubic } }
            Behavior on value { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }

        // Readout, level with the marker
        Text {
            id: readout
            x: win.mirrored ? 80 : dial.width - 80 - width
            anchors.verticalCenter: parent.verticalCenter
            text: Math.round(win.value * 1000) / 10
            color: "#f4f4f6"
            opacity: win.muted ? 0.35 : 1
            renderType: Text.CurveRendering
            font { pixelSize: 112; weight: Font.Light }
        }
        Text {
            anchors { bottom: readout.top; horizontalCenter: readout.horizontalCenter }
            visible: win.muted
            text: "muted"
            color: "#d0d0d6"
            font.pixelSize: 18
        }

        // Extra lines under the level
        Column {
            id: column
            anchors { top: readout.bottom; horizontalCenter: readout.horizontalCenter }
            width: 220
            spacing: 2
        }

        HoverHandler {
            id: hover
            onHoveredChanged: if (!hovered) hideTimer.restart()
        }
        WheelHandler {
            property real acc: 0
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                acc += event.angleDelta.y || event.angleDelta.x
                while (Math.abs(acc) >= 120) {
                    const dir = Math.sign(acc)
                    acc -= dir * 120
                    win.stepped(dir, !!(event.modifiers & Qt.ShiftModifier))
                }
            }
        }
    }
}
