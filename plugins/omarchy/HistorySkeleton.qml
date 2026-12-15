import QtQuick
import QtQuick.Layouts
import qs.Commons

// Two-column skeleton shimmer shown during initial History load (before any items arrive).
Item {
  id: root

  property color fg: Color.menu.text
  property color accent: Color.accent
  property bool active: visible

  clip: true

  property real pulse: 0.0

  SequentialAnimation on pulse {
    running: root.active
    loops: Animation.Infinite
    NumberAnimation { from: 0.0; to: 1.0; duration: 850; easing.type: Easing.InOutSine }
    NumberAnimation { from: 1.0; to: 0.0; duration: 850; easing.type: Easing.InOutSine }
  }

  function shimmerColor(baseAlpha, deltaAlpha) {
    return Qt.rgba(root.fg.r, root.fg.g, root.fg.b, baseAlpha + deltaAlpha * root.pulse)
  }

  component ShimmerBar: Rectangle {
    property real baseAlpha: 0.08
    property real deltaAlpha: 0.08
    radius: Math.max(2, Style.cornerRadius)
    color: root.shimmerColor(baseAlpha, deltaAlpha)
  }

  RowLayout {
    id: splitRow
    anchors.fill: parent
    spacing: Style.space(12)

    readonly property real leftPaneWidth: Math.max(
      Style.space(240),
      Math.min(Style.space(380), Math.round(width * 0.38))
    )

    // Left column: search bar + list card placeholders
    ColumnLayout {
      Layout.fillWidth: false
      Layout.preferredWidth: splitRow.leftPaneWidth
      Layout.minimumWidth: splitRow.leftPaneWidth
      Layout.maximumWidth: splitRow.leftPaneWidth
      Layout.fillHeight: true
      spacing: Style.space(8)

      ShimmerBar {
        Layout.fillWidth: true
        Layout.preferredHeight: Style.space(32)
        baseAlpha: 0.05
        deltaAlpha: 0.05
        border.width: 1
        border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.1)
      }

      ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: Style.space(4)

        Repeater {
          model: 6

          Rectangle {
            required property int index
            Layout.fillWidth: true
            Layout.preferredHeight: Style.space(64)
            radius: Math.max(2, Style.cornerRadius)
            color: index === 0
              ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.06 + 0.04 * root.pulse)
              : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.03 + 0.02 * root.pulse)
            border.width: 1
            border.color: index === 0
              ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.25)
              : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.08)

            ColumnLayout {
              anchors.fill: parent
              anchors.margins: Style.space(8)
              spacing: Style.space(6)

              RowLayout {
                Layout.fillWidth: true
                ShimmerBar {
                  Layout.preferredWidth: Style.space(56)
                  Layout.preferredHeight: Style.space(14)
                  baseAlpha: 0.1
                  deltaAlpha: 0.08
                }
                Item { Layout.fillWidth: true }
                ShimmerBar {
                  Layout.preferredWidth: Style.space(48)
                  Layout.preferredHeight: Style.space(10)
                  baseAlpha: 0.06
                  deltaAlpha: 0.05
                }
              }

              ShimmerBar {
                Layout.fillWidth: true
                Layout.preferredHeight: Style.space(10)
              }

              ShimmerBar {
                Layout.preferredWidth: parent.width * (0.55 + (index % 3) * 0.12)
                Layout.preferredHeight: Style.space(10)
                baseAlpha: 0.06
                deltaAlpha: 0.06
              }
            }
          }
        }

        Item { Layout.fillHeight: true }
      }
    }

    // Vertical divider
    Rectangle {
      Layout.fillWidth: false
      Layout.preferredWidth: 1
      Layout.minimumWidth: 1
      Layout.maximumWidth: 1
      Layout.fillHeight: true
      color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.14)
    }

    // Right column: meta bar + Original ↓ Polished skeleton blocks
    ColumnLayout {
      Layout.fillWidth: true
      Layout.fillHeight: true
      spacing: Style.space(10)

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.space(8)

        ShimmerBar {
          Layout.preferredWidth: Style.space(64)
          Layout.preferredHeight: Style.space(20)
          baseAlpha: 0.1
          deltaAlpha: 0.08
        }
        ShimmerBar {
          Layout.preferredWidth: Style.space(120)
          Layout.preferredHeight: Style.space(14)
          baseAlpha: 0.06
          deltaAlpha: 0.05
        }
        Item { Layout.fillWidth: true }
      }

      // Original block placeholder
      Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: Math.max(2, Style.cornerRadius)
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.04)
        border.width: 1
        border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.12)

        ColumnLayout {
          anchors.fill: parent
          anchors.margins: Style.space(8)
          spacing: Style.space(8)

          RowLayout {
            Layout.fillWidth: true
            ShimmerBar {
              Layout.preferredWidth: Style.space(64)
              Layout.preferredHeight: Style.space(12)
            }
            Item { Layout.fillWidth: true }
            ShimmerBar {
              Layout.preferredWidth: Style.space(44)
              Layout.preferredHeight: Style.space(20)
              baseAlpha: 0.06
              deltaAlpha: 0.05
            }
          }

          ShimmerBar { Layout.fillWidth: true; Layout.preferredHeight: Style.space(12) }
          ShimmerBar { Layout.preferredWidth: parent.width * 0.85; Layout.preferredHeight: Style.space(12) }
          ShimmerBar { Layout.preferredWidth: parent.width * 0.62; Layout.preferredHeight: Style.space(12) }
          Item { Layout.fillHeight: true }
        }
      }

      // Direction arrow placeholder
      Text {
        Layout.alignment: Qt.AlignHCenter
        text: "↓"
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.25 + 0.2 * root.pulse)
        font.pixelSize: Style.font.body + 1
        font.bold: true
      }

      // Polished block placeholder
      Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: Math.max(2, Style.cornerRadius)
        color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.05 + 0.03 * root.pulse)
        border.width: 1
        border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.2)

        ColumnLayout {
          anchors.fill: parent
          anchors.margins: Style.space(8)
          spacing: Style.space(8)

          RowLayout {
            Layout.fillWidth: true
            ShimmerBar {
              Layout.preferredWidth: Style.space(64)
              Layout.preferredHeight: Style.space(12)
              baseAlpha: 0.1
              deltaAlpha: 0.08
            }
            Item { Layout.fillWidth: true }
            ShimmerBar {
              Layout.preferredWidth: Style.space(44)
              Layout.preferredHeight: Style.space(20)
              baseAlpha: 0.06
              deltaAlpha: 0.05
            }
          }

          ShimmerBar { Layout.fillWidth: true; Layout.preferredHeight: Style.space(12) }
          ShimmerBar { Layout.preferredWidth: parent.width * 0.92; Layout.preferredHeight: Style.space(12) }
          ShimmerBar { Layout.preferredWidth: parent.width * 0.74; Layout.preferredHeight: Style.space(12) }
          Item { Layout.fillHeight: true }
        }
      }
    }
  }
}
