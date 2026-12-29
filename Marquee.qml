import QtQuick

// One line of text: centred if it fits, otherwise scrolling in a loop.
Item {
    id: marquee

    property alias text: first.text
    property alias color: first.color
    property alias font: first.font
    property bool active: true          // scroll only while this is true
    property real speed: 45             // px per second

    readonly property bool overflow: first.implicitWidth > width
    readonly property real distance: first.implicitWidth + 40   // text plus gap
    property real offset: 0

    implicitHeight: first.implicitHeight
    visible: text !== ""
    clip: true

    function restart() {
        scroll.stop()
        offset = 0
        if (active && overflow)
            scroll.start()
    }
    onActiveChanged: restart()
    onDistanceChanged: restart()
    onWidthChanged: restart()
    Component.onCompleted: restart()

    Text {
        id: first
        x: marquee.overflow ? marquee.offset : (marquee.width - implicitWidth) / 2
        textFormat: Text.PlainText     // titles come from web pages
    }
    Text {   // second copy, so the loop has no blank stretch
        x: first.x + marquee.distance
        visible: marquee.overflow
        text: first.text
        color: first.color
        font: first.font
        textFormat: Text.PlainText
    }

    SequentialAnimation {
        id: scroll
        loops: Animation.Infinite
        PauseAnimation { duration: 600 }
        NumberAnimation {
            target: marquee; property: "offset"
            from: 0; to: -marquee.distance
            duration: marquee.distance / marquee.speed * 1000
        }
    }
}
