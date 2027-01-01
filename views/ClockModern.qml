import QtQuick
import qs.Commons
import "../IslandModel.js" as Model

// The modern face: the time set large and light, the day beside it, and a
// hairline that fills as the minute goes by.
Item {
  id: face

  property var island: null
  property date now: new Date()
  property bool showSeconds: true
  property string numerals: ""

  readonly property bool ampm: island.clockFormat.indexOf("AP") !== -1
  readonly property var parts: Model.clockParts(now.getHours(), now.getMinutes(), now.getSeconds(), ampm)
  readonly property int second: now.getSeconds()
  readonly property int pad: island.s(18)

  component Numeral: Text {
    textFormat: Text.PlainText
    font.family: face.numerals
    font.pixelSize: face.island.f(52)
    font.weight: Font.ExtraLight
    font.features: { "tnum": 1 }
    color: face.island.fg
  }

  Row {
    id: time
    x: face.pad
    y: Math.round((parent.height - island.s(showSeconds ? 12 : 0) - height) / 2)
    spacing: 0

    Numeral { id: hourText; text: face.parts.hour }
    Numeral {
      text: ":"
      // Set close, and lifted to sit between the numerals.
      width: Math.round(implicitWidth * 0.62)
      horizontalAlignment: Text.AlignHCenter
      bottomPadding: island.s(6)
      color: island.accentColor
      // Breathes with the seconds.
      opacity: face.showSeconds && face.second % 2 === 1 ? 0.35 : 1
      Behavior on opacity { NumberAnimation { duration: Style.duration(420); easing.type: Easing.InOutSine } }
    }
    Numeral { text: face.parts.minute }

    Text {
      visible: face.parts.suffix !== ""
      anchors.baseline: hourText.baseline
      leftPadding: island.s(6)
      text: face.parts.suffix
      textFormat: Text.PlainText
      font.family: island.textFamily
      font.pixelSize: island.f(12)
      font.weight: Font.DemiBold
      font.letterSpacing: island.s(1)
      color: island.fgDim
    }
  }

  Column {
    anchors.right: parent.right
    anchors.rightMargin: face.pad
    anchors.verticalCenter: time.verticalCenter
    spacing: island.s(3)

    Text {
      anchors.right: parent.right
      text: Qt.locale().dayName(face.now.getDay(), Locale.LongFormat).toUpperCase()
      textFormat: Text.PlainText
      font.family: island.textFamily
      font.pixelSize: island.f(10)
      font.weight: Font.DemiBold
      font.letterSpacing: island.s(1.6)
      color: island.accentColor
    }

    Text {
      anchors.right: parent.right
      text: Qt.locale().standaloneMonthName(face.now.getMonth(), Locale.LongFormat) + " " + face.now.getDate()
      textFormat: Text.PlainText
      font.family: island.textFamily
      font.pixelSize: island.f(15)
      color: island.fg
    }

    Text {
      anchors.right: parent.right
      text: face.now.getFullYear()
      textFormat: Text.PlainText
      font.family: island.fontFamily
      font.pixelSize: island.f(10)
      font.features: { "tnum": 1 }
      color: island.fgDim
    }
  }

  // The minute, filling.
  Rectangle {
    visible: face.showSeconds
    x: face.pad
    y: parent.height - island.s(15)
    width: parent.width - face.pad * 2
    height: Math.max(1, island.s(2))
    radius: height / 2
    color: Util.alpha(island.fg, 0.1)

    Rectangle {
      height: parent.height
      radius: height / 2
      color: island.accentColor
      width: Math.round(parent.width * (face.second + 1) / 60)
      // Each second is a small step forward (not a constant crawl, which
      // would keep the panel redrawing all day); a new minute starts from
      // nothing.
      Behavior on width {
        enabled: face.second > 0 && face.visible
        NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutCubic }
      }
    }
  }
}
