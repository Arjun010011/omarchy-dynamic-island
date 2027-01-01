import QtQuick
import qs.Commons
import "../IslandModel.js" as Model

// What is playing, in the side panel: the cover, the track, and the three
// buttons, with a hairline for how far through it is. Only there while
// something is playing or paused.
Rectangle {
  id: strip

  property var island: null
  readonly property real progress: island.mediaLength > 0
    ? Math.max(0, Math.min(1, island.mediaPosition / island.mediaLength)) : 0

  height: island.s(Model.sideMedia)
  radius: island.innerRadius
  color: Util.alpha(island.fg, 0.055)
  clip: true

  AlbumArt {
    id: cover
    x: island.s(10)
    anchors.verticalCenter: parent.verticalCenter
    width: island.s(44)
    height: width
    radius: Math.min(island.s(10), island.innerRadius)
    source: island.mediaArt
    tint: island.mediaTint
    fontFamily: island.fontFamily
  }

  Column {
    anchors.left: cover.right
    anchors.leftMargin: island.s(10)
    anchors.right: buttons.left
    anchors.rightMargin: island.s(8)
    anchors.verticalCenter: parent.verticalCenter
    spacing: island.s(2)

    Text {
      width: parent.width
      text: island.mediaTitle || "Not playing"
      textFormat: Text.PlainText
      renderType: Text.NativeRendering
      elide: Text.ElideRight
      font.family: island.textFamily
      font.pixelSize: island.f(12)
      font.weight: Font.DemiBold
      color: island.fg
    }

    Text {
      width: parent.width
      visible: text !== ""
      text: island.mediaArtist
      textFormat: Text.PlainText
      renderType: Text.NativeRendering
      elide: Text.ElideRight
      font.family: island.textFamily
      font.pixelSize: island.f(11)
      color: island.fgDim
    }
  }

  Row {
    id: buttons
    anchors.right: parent.right
    anchors.rightMargin: island.s(8)
    anchors.verticalCenter: parent.verticalCenter
    spacing: island.s(2)

    IconButton {
      anchors.verticalCenter: parent.verticalCenter
      implicitWidth: island.s(28)
      glyph: "󰒮"
      glyphSize: island.f(15)
      color: island.fg
      fontFamily: island.fontFamily
      available: island.mediaCanPrevious
      onClicked: island.mediaPrevious()
    }

    IconButton {
      anchors.verticalCenter: parent.verticalCenter
      implicitWidth: island.s(34)
      glyph: island.mediaPlaying ? "󰏤" : "󰐊"
      glyphSize: island.f(18)
      color: island.fg
      fontFamily: island.fontFamily
      held: true
      onClicked: island.mediaToggle()
    }

    IconButton {
      anchors.verticalCenter: parent.verticalCenter
      implicitWidth: island.s(28)
      glyph: "󰒭"
      glyphSize: island.f(15)
      color: island.fg
      fontFamily: island.fontFamily
      available: island.mediaCanNext
      onClicked: island.mediaNext()
    }
  }

  // How far through the track.
  Rectangle {
    visible: island.mediaLength > 0
    anchors.bottom: parent.bottom
    width: parent.width
    height: island.s(2)
    color: Util.alpha(island.fg, 0.08)

    Rectangle {
      width: Math.round(parent.width * strip.progress)
      height: parent.height
      color: island.mediaTint
      opacity: island.mediaPlaying ? 0.9 : 0.45

      Behavior on width { NumberAnimation { duration: Style.duration(480) } }
    }
  }
}
