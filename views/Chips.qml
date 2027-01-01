import QtQuick
import qs.Commons

// Several choices, any number of them on: a row of chips.
Row {
  id: chips

  property var island: null
  // [{ label, value }]
  property var options: []
  // The values that are on.
  property var values: []
  signal toggled(var value, bool on)

  spacing: island.s(4)

  Repeater {
    model: chips.options

    Rectangle {
      id: chip
      required property var modelData
      readonly property bool on: chips.values.indexOf(modelData.value) !== -1
      anchors.verticalCenter: parent.verticalCenter
      height: island.s(23)
      width: label.implicitWidth + island.s(16)
      radius: height / 2
      color: on ? Util.alpha(island.accentColor, mouse.containsMouse ? 0.36 : 0.27)
                : Util.alpha(island.fg, mouse.containsMouse ? 0.14 : 0.07)

      Behavior on color { ColorAnimation { duration: Style.duration(120) } }

      Text {
        id: label
        anchors.centerIn: parent
        text: chip.modelData.label
        textFormat: Text.PlainText
        renderType: Text.NativeRendering
        font.family: island.textFamily
        font.pixelSize: island.f(11)
        font.weight: chip.on ? Font.DemiBold : Font.Normal
        color: chip.on ? island.fg : island.fgDim
      }

      MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: chips.toggled(chip.modelData.value, !chip.on)
      }
    }
  }
}
