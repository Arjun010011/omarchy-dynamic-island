import QtQuick
import qs.Commons

// A value on a track, with its reading beside it. Dragging reports every
// step through `moved`; the island applies it at once.
Item {
  id: slider

  property var island: null
  property real from: 0
  property real to: 100
  property real step: 1
  property real value: 0
  property string suffix: "%"
  property string reading: Math.round(value) + suffix
  property real readingWidth: island.s(38)

  signal moved(real value)

  readonly property real fraction: to > from ? Math.max(0, Math.min(1, (value - from) / (to - from))) : 0

  implicitWidth: island.s(196)
  implicitHeight: island.s(22)
  width: implicitWidth
  height: implicitHeight

  Text {
    id: read
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    width: slider.readingWidth
    horizontalAlignment: Text.AlignRight
    text: slider.reading
    textFormat: Text.PlainText
    renderType: Text.NativeRendering
    font.family: island.fontFamily
    font.pixelSize: island.f(11)
    font.features: { "tnum": 1 }
    color: island.fgDim
  }

  Item {
    id: track
    anchors.left: parent.left
    anchors.right: read.left
    anchors.rightMargin: island.s(6)
    height: parent.height

    readonly property real line: Math.max(3, island.s(4))

    Rectangle {
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width
      height: track.line
      radius: height / 2
      color: Util.alpha(island.fg, 0.14)
    }

    Rectangle {
      anchors.verticalCenter: parent.verticalCenter
      width: knob.x + knob.width / 2
      height: track.line
      radius: height / 2
      color: island.accentColor
    }

    Rectangle {
      id: knob
      anchors.verticalCenter: parent.verticalCenter
      width: island.s(14)
      height: width
      radius: width / 2
      x: slider.fraction * (track.width - width)
      color: "#ffffff"
      border.width: 1
      border.color: Qt.rgba(0, 0, 0, 0.18)
      scale: area.pressed ? 1.18 : (area.containsMouse ? 1.08 : 1)

      Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
    }

    MouseArea {
      id: area
      readonly property real reach: island.s(6)
      anchors.fill: parent
      anchors.margins: -reach
      hoverEnabled: true
      preventStealing: true
      cursorShape: Qt.PointingHandCursor

      function pick(mouseX) {
        var span = track.width - knob.width
        if (!(span > 0)) return
        var f = Math.max(0, Math.min(1, (mouseX - reach - knob.width / 2) / span))
        var v = slider.from + f * (slider.to - slider.from)
        v = Math.round(v / slider.step) * slider.step
        v = Math.max(slider.from, Math.min(slider.to, v))
        if (v !== slider.value) slider.moved(v)
      }

      onPressed: function(mouse) { island.adjusting = true; pick(mouse.x) }
      onPositionChanged: function(mouse) { if (pressed) pick(mouse.x) }
      onReleased: island.adjusting = false
      onCanceled: island.adjusting = false
    }
  }
}
