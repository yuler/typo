import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Window {
    id: win
    width: Math.max(220, content.implicitWidth + 28)
    height: 56
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool
    color: "transparent"
    visible: false
    title: "Typo"

    Material.theme: theme.darkMode ? Material.Dark : Material.Light
    Material.accent: Material.Blue

    Rectangle {
        id: chrome
        anchors.fill: parent
        radius: height / 2
        color: theme.darkMode ? Qt.rgba(0.12, 0.12, 0.14, 0.94) : Qt.rgba(0.98, 0.98, 0.99, 0.96)
        border.color: theme.darkMode ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)
        border.width: 1

        RowLayout {
            id: content
            anchors.fill: parent
            anchors.margins: 10
            spacing: 10

            Rectangle {
                width: 10
                height: 10
                radius: 5
                color: {
                    if (app.indicatorState === "processing") return Material.accent
                    if (app.indicatorState === "error") return "#e35d6a"
                    if (app.indicatorState === "result") return "#3d9a6a"
                    return theme.darkMode ? "#888" : "#666"
                }

                SequentialAnimation on opacity {
                    running: app.indicatorState === "processing"
                    loops: Animation.Infinite
                    NumberAnimation { from: 0.35; to: 1; duration: 500 }
                    NumberAnimation { from: 1; to: 0.35; duration: 500 }
                }
            }

            Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: {
                    if (app.indicatorState === "processing")
                        return (app.indicatorCommand ? app.indicatorCommand + " · " : "") + qsTr("Processing…")
                    if (app.indicatorState === "result")
                        return qsTr("Done")
                    if (app.indicatorState === "error")
                        return app.indicatorError || qsTr("Something went wrong")
                    return qsTr("Ready")
                }
                color: theme.darkMode ? "#f2f2f2" : "#1c1c1c"
                font.pixelSize: 13 * theme.textScale
            }
        }
    }

    onVisibleChanged: if (visible) raise()
}
