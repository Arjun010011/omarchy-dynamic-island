import QtQuick
import qs.Commons

// One choice out of a few, side by side; the highlight slides to the pick.
Item {
  id: seg

  property var island: null
  // [{ label, value }]
  property var options: []
  property var value
  property real cellPad: island.s(10)
  // Share out the width it is given instead of hugging the labels.
  property bool fill: false

  signal picked(var value)
  // The choice under the pointer (-1: none), for whoever explains them.
  property int hoverIndex: -1

  readonly property int index: {
    for (var i = 0; i < options.length; i++) if (options[i].value === value) return i
    return -1
  }
  // Where the highlight goes: the picked cell's place. Asked again whenever
  // the pick changes and whenever a cell is made, moves or resizes, so it
  // does not matter in what order the cells and the value arrive.
  property Item target: null
  function place() {
    var item = index >= 0 && index < cells.count ? cells.itemAt(index) : null
    if (item !== target) target = item
  }
  onIndexChanged: place()
  readonly property real gap: island.s(2)

  implicitHeight: island.s(23)
  implicitWidth: row.implicitWidth + gap * 2
  width: implicitWidth
  height: implicitHeight

  Rectangle {
    anchors.fill: parent
    radius: height / 2
    color: Util.alpha(island.fg, 0.08)
  }

  Rectangle {
    visible: seg.target !== null
    x: seg.target ? row.x + seg.target.x : 0
    y: seg.gap
    width: seg.target ? seg.target.width : 0
    height: parent.height - seg.gap * 2
    radius: height / 2
    color: Util.alpha(island.fg, 0.17)

    Behavior on x { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
    Behavior on width { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
  }

  Row {
    id: row
    x: seg.gap
    y: seg.gap

    Repeater {
      id: cells
      model: seg.options
      onItemAdded: seg.place()
      onItemRemoved: seg.place()

      Item {
        id: cell
        required property var modelData
        required property int index
        width: seg.fill ? Math.floor((seg.width - seg.gap * 2) / Math.max(1, seg.options.length))
                        : label.implicitWidth + seg.cellPad * 2
        height: seg.height - seg.gap * 2

        Text {
          id: label
          anchors.centerIn: parent
          text: cell.modelData.label
          textFormat: Text.PlainText
          renderType: Text.NativeRendering
          font.family: island.textFamily
          font.pixelSize: island.f(11)
          font.weight: cell.index === seg.index ? Font.DemiBold : Font.Normal
          color: cell.index === seg.index || cellMouse.containsMouse ? island.fg : island.fgDim

          Behavior on color { ColorAnimation { duration: Style.duration(120) } }
        }

        MouseArea {
          id: cellMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: if (cell.index !== seg.index) seg.picked(cell.modelData.value)
          onContainsMouseChanged: {
            if (containsMouse) seg.hoverIndex = cell.index
            else if (seg.hoverIndex === cell.index) seg.hoverIndex = -1
          }
        }
      }
    }
  }
}
