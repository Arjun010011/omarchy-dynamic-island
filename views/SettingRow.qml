import QtQuick
import qs.Commons

// One line of the settings panel: what it is on the left, its control(s) on
// the right.
Rectangle {
  id: row

  property var island: null
  property string label: ""
  // Greyed out and not clickable: a setting that does nothing right now.
  property bool available: true
  default property alias controls: slot.data

  width: parent ? parent.width : 0
  height: island.s(31)
  radius: island.innerRadius
  color: Util.alpha(island.fg, 0.05)
  opacity: available ? 1 : 0.4
  enabled: available

  Behavior on opacity { NumberAnimation { duration: Style.duration(160) } }

  Text {
    anchors.left: parent.left
    anchors.leftMargin: island.s(12)
    anchors.verticalCenter: parent.verticalCenter
    text: row.label
    textFormat: Text.PlainText
    renderType: Text.NativeRendering
    font.family: island.textFamily
    font.pixelSize: island.f(12)
    color: island.fg
  }

  Row {
    id: slot
    anchors.right: parent.right
    anchors.rightMargin: island.s(8)
    anchors.verticalCenter: parent.verticalCenter
    height: parent.height
    spacing: island.s(10)
  }
}
