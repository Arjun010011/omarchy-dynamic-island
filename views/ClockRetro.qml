import QtQuick
import QtQuick.Effects
import qs.Commons
import "../IslandModel.js" as Model

// The retro face: a bedside LED clock. Lit segments glow in the accent over
// the ghosts of the ones that are off; the colon blinks; the day of the
// week lights up along the bottom.
Item {
  id: face

  property var island: null
  property date now: new Date()
  property bool showSeconds: true
  property string numerals: ""

  readonly property bool ampm: island.clockFormat.indexOf("AP") !== -1
  readonly property var parts: Model.clockParts(now.getHours(), now.getMinutes(), now.getSeconds(), ampm)
  readonly property color lit: island.accentColor
  readonly property color off: Util.alpha(island.accentColor, 0.09)
  readonly property bool tick: !showSeconds || now.getSeconds() % 2 === 0

  readonly property real digitH: island.s(50)
  readonly property real digitW: island.s(28)
  readonly property real smallH: island.s(22)
  readonly property real smallW: island.s(13)

  // The glass.
  Rectangle {
    id: glass
    anchors.fill: parent
    anchors.margins: island.s(8)
    radius: island.innerRadius * 0.7
    color: Util.alpha("#000000", island.lightBody ? 0.82 : 0.42)
    border.width: 1
    border.color: Util.alpha(island.fg, 0.07)
  }

  // Everything that is lit, drawn twice: once blurred, as the glow.
  component Display: Item {
    id: display
    property bool ghosts: true
    width: row.width
    height: face.digitH

    Row {
      id: row
      spacing: island.s(7)

      // AM / PM lamps.
      Column {
        visible: face.ampm
        anchors.verticalCenter: parent.verticalCenter
        spacing: island.s(8)
        rightPadding: island.s(3)

        Repeater {
          model: ["AM", "PM"]
          Text {
            required property string modelData
            readonly property bool on: face.parts.suffix === modelData
            // Small print does not glow, it smudges: these keep their place
            // in the blurred copy but are not drawn there.
            opacity: display.ghosts ? 1 : 0
            text: modelData
            textFormat: Text.PlainText
            font.family: island.fontFamily
            font.pixelSize: island.f(9)
            font.bold: true
            color: on ? face.lit : face.off
          }
        }
      }

      SevenSegment {
        width: face.digitW; height: face.digitH
        value: face.parts.hour2.charAt(0)
        color: face.lit; ghost: display.ghosts ? face.off : "transparent"
      }
      SevenSegment {
        width: face.digitW; height: face.digitH
        value: face.parts.hour2.charAt(1)
        color: face.lit; ghost: display.ghosts ? face.off : "transparent"
      }

      // The colon, leaning with the digits.
      Item {
        width: island.s(8)
        height: face.digitH
        Repeater {
          model: 2
          Rectangle {
            required property int index
            readonly property real at: face.digitH * (index === 0 ? 0.3 : 0.7)
            x: parent.width / 2 - width / 2 + (face.digitH / 2 - at) * 0.09
            y: at - height / 2
            width: island.s(5)
            height: width
            radius: island.s(1)
            color: face.tick ? face.lit : (display.ghosts ? face.off : "transparent")
          }
        }
      }

      SevenSegment {
        width: face.digitW; height: face.digitH
        value: face.parts.minute.charAt(0)
        color: face.lit; ghost: display.ghosts ? face.off : "transparent"
      }
      SevenSegment {
        width: face.digitW; height: face.digitH
        value: face.parts.minute.charAt(1)
        color: face.lit; ghost: display.ghosts ? face.off : "transparent"
      }

      // Seconds, small, sitting on the baseline.
      Row {
        visible: face.showSeconds
        anchors.bottom: parent.bottom
        leftPadding: island.s(3)
        spacing: island.s(4)
        SevenSegment {
          width: face.smallW; height: face.smallH
          value: face.parts.second.charAt(0)
          color: face.lit; ghost: display.ghosts ? face.off : "transparent"
        }
        SevenSegment {
          width: face.smallW; height: face.smallH
          value: face.parts.second.charAt(1)
          color: face.lit; ghost: display.ghosts ? face.off : "transparent"
        }
      }
    }
  }

  Display {
    id: glow
    anchors.horizontalCenter: glass.horizontalCenter
    y: glass.y + island.s(13)
    ghosts: false
    opacity: 0.75
    layer.enabled: true
    layer.effect: MultiEffect {
      blurEnabled: true
      blur: 1.0
      blurMax: 28
      autoPaddingEnabled: true
    }
  }

  Display {
    anchors.horizontalCenter: glass.horizontalCenter
    y: glow.y
  }

  // The days of the week, today lit; the date at the end.
  Row {
    id: days
    anchors.horizontalCenter: glass.horizontalCenter
    y: glass.y + glass.height - height - island.s(9)
    spacing: island.s(9)

    Repeater {
      model: 7
      Text {
        required property int index
        readonly property int day: (Qt.locale().firstDayOfWeek + index) % 7
        text: Qt.locale().dayName(day, Locale.ShortFormat).toUpperCase().substring(0, 3)
        textFormat: Text.PlainText
        font.family: island.fontFamily
        font.pixelSize: island.f(9)
        font.bold: true
        color: day === face.now.getDay() ? face.lit : Util.alpha(island.accentColor, 0.22)
      }
    }

    Text {
      leftPadding: island.s(6)
      text: Qt.locale().monthName(face.now.getMonth(), Locale.ShortFormat).toUpperCase().substring(0, 3)
        + " " + face.now.getDate()
      textFormat: Text.PlainText
      font.family: island.fontFamily
      font.pixelSize: island.f(9)
      font.bold: true
      color: face.lit
    }
  }
}
