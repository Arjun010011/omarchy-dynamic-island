import QtQuick
import qs.Commons

// One card of a flip clock: two leaves on a hinge. When the value changes
// the top leaf falls forward, showing the new value behind it, and its
// other side lands as the new bottom half.
Item {
  id: card

  property string text: ""
  property color paper: "#222222"
  property color ink: "white"
  property string fontFamily: ""
  property int pixelSize: 40
  property int weight: Font.Bold
  property real radius: 6
  // A small note in the corner of the card ("PM").
  property string note: ""
  property color noteColor: ink

  // The value at rest, the one being turned away from, and the last one
  // asked for (a value can change again while a leaf is still falling).
  property string settled: ""
  property string before: ""
  property string last: ""
  property real fall: 0     // the top leaf: 0 upright, 90 edge-on
  property real land: 90    // the new bottom leaf: 90 edge-on, 0 flat
  readonly property bool flipping: turn.running
  readonly property real half: Math.floor(height / 2)

  onTextChanged: {
    if (text === last) return
    var from = turn.running ? last : settled
    last = text
    if (Style.duration(100) <= 0 || !visible || from === "") {
      turn.stop()
      settled = text
      before = text
      return
    }
    before = from
    turn.restart()
  }

  // One half of a card showing `value`: `lower` picks which half.
  component Leaf: Item {
    id: leaf
    property string value: ""
    property bool lower: false
    property real shade: 0
    width: card.width
    height: lower ? card.height - card.half : card.half
    clip: true

    Rectangle {
      y: leaf.lower ? -card.half : 0
      width: card.width
      height: card.height
      radius: card.radius
      color: leaf.lower ? card.paper : Qt.lighter(card.paper, 1.14)
      border.width: 1
      border.color: Util.alpha(card.ink, 0.1)

      Text {
        anchors.centerIn: parent
        text: leaf.value
        textFormat: Text.PlainText
        font.family: card.fontFamily
        font.pixelSize: card.pixelSize
        font.weight: card.weight
        font.features: { "tnum": 1 }
        color: card.ink
      }

      Text {
        visible: card.note !== ""
        x: Math.round(card.radius * 0.5 + card.width * 0.07)
        y: parent.height - implicitHeight - Math.round(card.height * 0.07)
        text: card.note
        textFormat: Text.PlainText
        font.family: card.fontFamily
        font.pixelSize: Math.max(7, Math.round(card.pixelSize * 0.19))
        font.weight: Font.DemiBold
        color: card.noteColor
      }
    }

    // A leaf turning away from the light darkens.
    Rectangle {
      anchors.fill: parent
      color: "#000000"
      opacity: leaf.shade
      visible: opacity > 0.005
    }
  }

  // At rest, and behind the turning leaves: the new top, the old bottom.
  Leaf { value: card.text }
  Leaf { y: card.half; lower: true; value: card.flipping ? card.before : card.text }

  // The old top, falling forward about the hinge.
  Leaf {
    visible: card.flipping && card.fall < 89.5
    value: card.before
    shade: card.fall / 90 * 0.45
    transform: Rotation {
      origin.x: card.width / 2
      origin.y: card.half
      axis { x: 1; y: 0; z: 0 }
      angle: -card.fall
    }
  }

  // Its other side, coming down as the new bottom.
  Leaf {
    y: card.half
    lower: true
    visible: card.flipping && card.land < 89.5
    value: card.text
    shade: card.land / 90 * 0.35
    transform: Rotation {
      origin.x: card.width / 2
      origin.y: 0
      axis { x: 1; y: 0; z: 0 }
      angle: card.land
    }
  }

  // The hinge.
  Rectangle {
    y: card.half - 1
    width: parent.width
    height: 2
    color: Util.alpha("#000000", 0.5)
  }

  SequentialAnimation {
    id: turn
    PropertyAction { target: card; property: "fall"; value: 0 }
    PropertyAction { target: card; property: "land"; value: 90 }
    NumberAnimation { target: card; property: "fall"; to: 90; duration: Style.duration(170); easing.type: Easing.InQuad }
    NumberAnimation { target: card; property: "land"; to: 0; duration: Style.duration(230); easing.type: Easing.OutCubic }
    ScriptAction { script: { card.settled = card.text; card.before = card.text } }
  }
}
