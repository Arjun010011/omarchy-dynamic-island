import QtQuick
import qs.Commons
import "../IslandModel.js" as Model

// The flip face: split-flap cards for the hour and the minute, and a small
// one counting the seconds, each leaf falling as its number changes.
Item {
  id: face

  property var island: null
  property date now: new Date()
  property bool showSeconds: true
  property string numerals: ""

  readonly property bool ampm: island.clockFormat.indexOf("AP") !== -1
  readonly property var parts: Model.clockParts(now.getHours(), now.getMinutes(), now.getSeconds(), ampm)
  readonly property color paper: Qt.tint(island.surface, Util.alpha(island.fg, island.lightBody ? 0.1 : 0.13))
  readonly property real cardW: island.s(84)
  readonly property real cardH: island.s(84)
  readonly property real cardR: Math.min(island.innerRadius * 0.8, island.s(10))

  Row {
    id: cards
    x: island.s(16)
    anchors.verticalCenter: parent.verticalCenter
    spacing: island.s(8)

    FlipCard {
      width: face.cardW; height: face.cardH
      text: face.parts.hour
      note: face.parts.suffix
      noteColor: island.fgDim
      paper: face.paper; ink: island.fg
      radius: face.cardR
      fontFamily: face.numerals
      weight: Font.DemiBold
      pixelSize: island.f(60)
    }

    FlipCard {
      width: face.cardW; height: face.cardH
      text: face.parts.minute
      paper: face.paper; ink: island.fg
      radius: face.cardR
      fontFamily: face.numerals
      weight: Font.DemiBold
      pixelSize: island.f(60)
    }
  }

  Column {
    anchors.left: cards.right
    anchors.leftMargin: island.s(16)
    anchors.right: parent.right
    anchors.rightMargin: island.s(12)
    anchors.verticalCenter: parent.verticalCenter
    spacing: island.s(3)

    Text {
      text: Qt.locale().dayName(face.now.getDay(), Locale.LongFormat).toUpperCase()
      width: parent.width
      elide: Text.ElideRight
      textFormat: Text.PlainText
      font.family: island.textFamily
      font.pixelSize: island.f(10)
      font.weight: Font.DemiBold
      font.letterSpacing: island.s(1.4)
      color: island.accentColor
    }

    Text {
      text: Qt.locale().monthName(face.now.getMonth(), Locale.ShortFormat) + " " + face.now.getDate()
      textFormat: Text.PlainText
      font.family: island.textFamily
      font.pixelSize: island.f(15)
      color: island.fg
    }

    Item { width: 1; height: island.s(3); visible: face.showSeconds }

    FlipCard {
      visible: face.showSeconds
      width: island.s(42); height: island.s(34)
      text: face.parts.second
      paper: face.paper; ink: island.fgDim
      radius: Math.min(face.cardR, island.s(6))
      fontFamily: face.numerals
      weight: Font.DemiBold
      pixelSize: island.f(21)
    }
  }
}
