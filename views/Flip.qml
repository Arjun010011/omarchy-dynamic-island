import QtQuick

// Text that flips to its next value like a split-flap board: the old value
// slides up out of the island while the new one rises in from below, a beat
// later, so the two never smear over each other. Size it to the island (it
// clips to itself) so values travel the full height. A value can have a
// second part in its own color (`tail`): "3 waiting", then "1 urgent".
Item {
  id: flip

  property string text: ""
  property color color: "white"
  property string tail: ""
  property color tailColor: color
  property string fontFamily: ""
  property int pixelSize: 12
  property bool bold: true

  readonly property real restY: Math.round((height - current.implicitHeight) / 2)
  // What is showing, as one value: a change to any part of it is one flip.
  readonly property string face: text + "\u0000" + tail

  clip: true
  implicitWidth: Math.max(current.implicitWidth, incoming.implicitWidth)
  implicitHeight: current.implicitHeight

  component Face: Row {
    property alias text: head.text
    property alias color: head.color
    property alias tail: rest.text
    property alias tailColor: rest.color
    anchors.horizontalCenter: parent.horizontalCenter
    spacing: rest.text === "" ? 0 : Math.round(flip.pixelSize * 0.7)

    Text {
      id: head
      textFormat: Text.PlainText
      renderType: Text.NativeRendering
      font.family: flip.fontFamily
      font.pixelSize: flip.pixelSize
      font.bold: flip.bold
      font.features: { "tnum": 1 }
    }

    Text {
      id: rest
      visible: text !== ""
      textFormat: Text.PlainText
      renderType: Text.NativeRendering
      font: head.font
    }
  }

  onFaceChanged: {
    if (current.text === "" && current.tail === "") {
      current.text = text; current.tail = tail
      current.color = color; current.tailColor = tailColor
      return
    }
    incoming.text = text; incoming.tail = tail
    incoming.color = color; incoming.tailColor = tailColor
    turn.restart()
  }
  // A value and its color arrive one after the other: a color that changes
  // mid-flip belongs to the value coming in.
  onColorChanged: {
    if (turn.running) incoming.color = color
    else current.color = color
  }
  onTailColorChanged: {
    if (turn.running) incoming.tailColor = tailColor
    else current.tailColor = tailColor
  }

  Face {
    id: current
    y: flip.restY
    color: flip.color
    tailColor: flip.tailColor
  }

  Face {
    id: incoming
    y: flip.height
    opacity: 0
  }

  SequentialAnimation {
    id: turn
    ParallelAnimation {
      NumberAnimation { target: current; property: "y"; to: -current.implicitHeight; duration: 240; easing.type: Easing.InCubic }
      NumberAnimation { target: current; property: "opacity"; to: 0; duration: 200 }
      SequentialAnimation {
        PauseAnimation { duration: 120 }
        ParallelAnimation {
          NumberAnimation { target: incoming; property: "y"; from: flip.height; to: flip.restY; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.3 }
          NumberAnimation { target: incoming; property: "opacity"; from: 0; to: 1; duration: 260 }
        }
      }
    }
    ScriptAction {
      script: {
        current.text = incoming.text
        current.tail = incoming.tail
        current.color = incoming.color
        current.tailColor = incoming.tailColor
        current.y = Qt.binding(function() { return flip.restY })
        current.opacity = 1
        incoming.opacity = 0
      }
    }
  }
}
