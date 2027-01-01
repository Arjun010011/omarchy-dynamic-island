import QtQuick
import qs.Commons
import "../IslandModel.js" as Model

// What a mode means, while the pointer is on its name: a card under the
// mode switch, over whatever is below. It takes no clicks.
Rectangle {
  id: tip

  property var island: null
  // Which choice the pointer is on: 0 is Off, then the modes; -1 none.
  property int over: -1
  // Kept while it fades out.
  property int shown: 0
  onOverChanged: if (over >= 0) shown = over
  readonly property var info: shown > 0 && shown <= Model.modes.length ? Model.modes[shown - 1] : null

  height: body.implicitHeight + island.s(20)
  radius: island.innerRadius
  color: Qt.tint(island.surface, Util.alpha(island.fg, 0.1))
  border.width: 1
  border.color: Util.alpha(island.fg, 0.14)
  opacity: over >= 0 ? 1 : 0
  visible: opacity > 0.01

  Behavior on opacity { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }

  Column {
    id: body
    x: island.s(12)
    y: island.s(10)
    width: parent.width - island.s(24)
    spacing: island.s(4)

    Text {
      text: tip.info ? tip.info.glyph + "  " + tip.info.label : "Off"
      textFormat: Text.PlainText
      renderType: Text.NativeRendering
      font.family: island.fontFamily
      font.pixelSize: island.f(12)
      font.weight: Font.DemiBold
      color: tip.info ? tip.info.color : island.fg
    }

    Text {
      width: parent.width
      wrapMode: Text.WordWrap
      text: tip.info ? tip.info.about : Model.noModeAbout
      textFormat: Text.PlainText
      renderType: Text.NativeRendering
      font.family: island.textFamily
      font.pixelSize: island.f(11)
      lineHeight: 1.15
      color: island.fg
    }

    Text {
      visible: tip.info !== null
      width: parent.width
      wrapMode: Text.WordWrap
      text: tip.info ? Model.modeQuietLine(tip.island.modeMuted, tip.info.value) : ""
      textFormat: Text.PlainText
      renderType: Text.NativeRendering
      font.family: island.textFamily
      font.pixelSize: island.f(11)
      lineHeight: 1.15
      color: island.fgDim
    }
  }
}
