import QtQuick

// Small indeterminate spinner (an accent arc on a faint ring).
Item {
    id: root

    property int size: Math.round(theme.fontMd * 1.1)
    property bool running: visible

    implicitWidth: size
    implicitHeight: size

    Canvas {
        id: canvas
        anchors.fill: parent
        property color ring: theme.border
        property color arc: theme.accent
        onRingChanged: requestPaint()
        onArcChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            var r = width / 2 - 1.5
            ctx.reset()
            ctx.lineWidth = 2
            ctx.lineCap = "round"
            ctx.strokeStyle = ring
            ctx.beginPath()
            ctx.arc(width / 2, height / 2, r, 0, Math.PI * 2)
            ctx.stroke()
            ctx.strokeStyle = arc
            ctx.beginPath()
            ctx.arc(width / 2, height / 2, r, -Math.PI / 2, Math.PI * 0.25)
            ctx.stroke()
        }

        RotationAnimator on rotation {
            from: 0
            to: 360
            duration: 900
            loops: Animation.Infinite
            running: root.running
        }
    }
}
