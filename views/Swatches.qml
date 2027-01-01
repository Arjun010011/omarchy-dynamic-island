import QtQuick
import qs.Commons

// A row of colors to pick from. "theme" follows the Omarchy theme (shown in
// the theme's own color, marked with a half-moon), "black" is black, and
// anything else is the color itself.
Row {
  id: swatches

  property var island: null
  // [{ name, value }]
  property var options: []
  property string value: "theme"
  property color themeColor: "#888888"

  signal picked(string value)

  spacing: island.s(6)

  Repeater {
    model: swatches.options

    Item {
      id: swatch
      required property var modelData
      readonly property bool selected: modelData.value === swatches.value
      readonly property bool themed: modelData.value === "theme"
      readonly property color fill: themed ? swatches.themeColor
        : (modelData.value === "black" ? "#000000" : modelData.value)
      readonly property bool lightFill: 0.2126 * fill.r + 0.7152 * fill.g + 0.0722 * fill.b > 0.6

      width: island.s(21)
      height: width
      scale: mouse.pressed ? 0.9 : (mouse.containsMouse && !selected ? 1.1 : 1)

      Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

      // Selection ring, a hair off the color.
      Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: "transparent"
        border.width: Math.max(1.5, island.s(2))
        border.color: island.fg
        opacity: swatch.selected ? 1 : 0

        Behavior on opacity { NumberAnimation { duration: Style.duration(140) } }
      }

      Rectangle {
        anchors.centerIn: parent
        width: parent.width - island.s(swatch.selected ? 7 : 3)
        height: width
        radius: width / 2
        color: swatch.fill
        border.width: 1
        border.color: Util.alpha(island.fg, 0.28)

        Behavior on width { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }

        Text {
          visible: swatch.themed
          anchors.centerIn: parent
          text: "󰔎"
          textFormat: Text.PlainText
          renderType: Text.NativeRendering
          font.family: island.fontFamily
          font.pixelSize: island.f(9)
          color: swatch.lightFill ? "#1d1d1f" : "#f5f5f7"
        }
      }

      MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: swatches.picked(swatch.modelData.value)
      }
    }
  }
}
