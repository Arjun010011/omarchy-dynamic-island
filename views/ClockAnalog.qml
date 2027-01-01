import QtQuick
import qs.Commons
import "../IslandModel.js" as Model

// The analog face: a dial with a sweeping second hand, and the day beside it.
Item {
  id: face

  property var island: null
  property date now: new Date()
  property bool showSeconds: true
  property string numerals: ""

  readonly property var hands: Model.clockHands(now.getHours(), now.getMinutes(), showSeconds ? now.getSeconds() : 0)
  readonly property bool ampm: island.clockFormat.indexOf("AP") !== -1
  readonly property real d: Math.min(height - island.s(20), island.s(128))

  Item {
    id: dial
    x: island.s(16)
    anchors.verticalCenter: parent.verticalCenter
    width: face.d
    height: face.d

    Rectangle {
      anchors.fill: parent
      radius: width / 2
      gradient: Gradient {
        GradientStop { position: 0; color: Util.alpha(island.fg, 0.1) }
        GradientStop { position: 1; color: Util.alpha(island.fg, 0.025) }
      }
      border.width: 1
      border.color: Util.alpha(island.fg, 0.18)
    }

    // Minute marks, the hours longer, twelve in the accent.
    Repeater {
      model: 60

      Item {
        id: mark
        required property int index
        readonly property bool hour: index % 5 === 0
        anchors.fill: parent
        rotation: index * 6

        Rectangle {
          x: Math.round((parent.width - width) / 2)
          y: island.s(5)
          width: Math.max(1, island.s(mark.hour ? 2 : 1))
          height: island.s(mark.hour ? (mark.index % 15 === 0 ? 9 : 6) : 2.5)
          radius: width / 2
          antialiasing: true
          color: mark.index === 0 ? island.accentColor : Util.alpha(island.fg, mark.hour ? 0.75 : 0.28)
        }
      }
    }

    // A hand: `reach` out from the middle, `tail` back past it.
    component Hand: Item {
      id: hand
      property real reach: 0.5
      property real tail: 0.08
      property real thick: 3
      property color color: "white"
      anchors.fill: parent

      Rectangle {
        x: (parent.width - width) / 2
        y: parent.height / 2 - height + hand.tail * face.d / 2
        width: hand.thick
        height: (hand.reach + hand.tail) * face.d / 2
        radius: width / 2
        antialiasing: true
        color: hand.color
      }
    }

    // What the hands cast on the dial.
    Item {
      anchors.fill: parent
      anchors.topMargin: island.s(2)
      anchors.bottomMargin: -island.s(2)
      opacity: 0.3
      Hand { reach: 0.5; thick: island.s(4.5); color: "#000000"; rotation: face.hands.hour }
      Hand { reach: 0.78; thick: island.s(3); color: "#000000"; rotation: face.hands.minute }
    }

    Hand { reach: 0.5; thick: island.s(4.5); color: island.fg; rotation: face.hands.hour }
    Hand { reach: 0.78; thick: island.s(3); color: island.fg; rotation: face.hands.minute }

    Hand {
      visible: face.showSeconds
      reach: 0.86
      tail: 0.2
      thick: Math.max(1, island.s(1.3))
      color: island.accentColor
      rotation: face.hands.second
      // Each second lands with the little kick of a real movement.
      Behavior on rotation {
        enabled: face.visible && Style.duration(100) > 0
        SpringAnimation { spring: 7; damping: 0.32; modulus: 360; epsilon: 0.05 }
      }
    }

    Rectangle {
      anchors.centerIn: parent
      width: island.s(9)
      height: width
      radius: width / 2
      color: face.showSeconds ? island.accentColor : island.fg
      antialiasing: true

      Rectangle {
        anchors.centerIn: parent
        width: island.s(3)
        height: width
        radius: width / 2
        color: island.surface
        antialiasing: true
      }
    }
  }

  Column {
    anchors.left: dial.right
    anchors.leftMargin: island.s(24)
    anchors.verticalCenter: parent.verticalCenter
    spacing: island.s(1)

    Text {
      text: Qt.locale().dayName(face.now.getDay(), Locale.LongFormat).toUpperCase()
      textFormat: Text.PlainText
      font.family: island.textFamily
      font.pixelSize: island.f(10)
      font.weight: Font.DemiBold
      font.letterSpacing: island.s(1.6)
      color: island.accentColor
    }

    Text {
      text: face.now.getDate()
      textFormat: Text.PlainText
      font.family: face.numerals
      font.pixelSize: island.f(46)
      font.weight: Font.ExtraLight
      font.features: { "tnum": 1 }
      color: island.fg
    }

    Text {
      text: Qt.locale().standaloneMonthName(face.now.getMonth(), Locale.LongFormat) + " " + face.now.getFullYear()
      textFormat: Text.PlainText
      font.family: island.textFamily
      font.pixelSize: island.f(12)
      color: island.fgDim
    }
  }
}
