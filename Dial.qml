import QtQuick
import QtQuick.Shapes
import "volume.js" as Volume

// A scale that turns under a fixed marker at 3 o'clock. The circle passes
// through the item's two left corners and reaches its right edge. Mirrored, it
// does the same from the right, with the marker at 9 o'clock.
Item {
    id: dial

    property real value: 0              // 0..1, drives the scale rotation
    property bool mirrored: false
    property var stops: Volume.stops            // values a normal step lands on
    property var fineStops: Volume.fineStops    // and a fine one
    readonly property real inset: (width * width - height * height / 4) / (2 * width)
    readonly property real cx: mirrored ? width - inset : inset
    readonly property real cy: height / 2
    readonly property real radius: width - inset
    property real zoom: 0               // 0 = whole scale, 1 = value +/- 5

    // Angle at which the zoomed +/-5 marks sit, 30 px in from the corners
    readonly property real cornerDeg: Math.asin(Math.min(1, (cy - 30) / (radius - 14))) * 180 / Math.PI
    // Degrees per whole scale: 2.4 per percent, opening up when zoomed
    readonly property real degPerUnit: 240 + (cornerDeg / 0.05 - 240) * zoom

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillColor: "#800c0c0e"        // 0.5 opacity over KWin's blur
            PathAngleArc {
                centerX: dial.cx; centerY: dial.cy
                radiusX: dial.radius; radiusY: dial.radius
                startAngle: 0; sweepAngle: 360
            }
        }
    }

    // Graduations travel along the rim but stay horizontal. Values only
    // reachable in fine mode fade in with the zoom.
    Repeater {
        model: dial.fineStops
        Item {
            id: mark
            required property real modelData
            readonly property bool stop: dial.stops.indexOf(modelData) >= 0
            readonly property bool major: modelData % 10 === 0
            readonly property real a: (dial.value - modelData / 100) * dial.degPerUnit * Math.PI / 180
            visible: Math.abs(a) < Math.PI / 2 && opacity > 0
            opacity: stop ? 1 : dial.zoom
            // Outer end of the tick; zoomed marks stay on screen at the corners
            readonly property real reach: Math.max(dial.inset + (dial.radius - 14) * Math.cos(a), 80 * dial.zoom)
            x: dial.mirrored ? dial.width - reach : reach
            y: dial.cy + (dial.radius - 14) * Math.sin(a)

            Rectangle {
                x: dial.mirrored ? 0 : -width
                y: -height / 2
                width: mark.major ? 28 : 16
                height: 2
                color: mark.major ? "#f4f4f6" : "#a0a0a8"
            }
            Text {
                x: dial.mirrored ? 36 : -36 - width
                y: -height / 2
                text: mark.modelData
                opacity: (mark.major || (mark.stop && mark.modelData < 10) ? 1 : dial.zoom)
                         * Math.max(0, Math.min(1, (Math.abs(mark.a) * 180 / Math.PI - 1) / 4))
                color: "#c4c4cc"
                font.pixelSize: mark.major ? 18 : 14
            }
        }
    }

    SystemPalette { id: system }

    // Fixed marker
    Rectangle {
        x: dial.mirrored ? 0 : dial.width - width
        y: dial.cy - height / 2
        width: 56
        height: 2
        color: system.accent         // follows the KDE accent colour
    }
}
