import QtQuick
import QtQuick.Effects
import qs.Commons

// Holds one island view at its own target size, centered in the island.
// Because the view never resizes with the spring, the morphing shape reveals
// it instead of squashing it; the view itself only fades, scales and
// un-blurs in, the way iOS content resolves as the island settles.
//
// A view can also travel: `shift` is how far to the side it rests while it
// is not showing, so it slides out that way and back in from there. The
// island uses it to push everything aside for the settings panel.
Item {
  id: slot

  property bool active: false
  property real shift: parent && parent.slideOut !== undefined ? parent.slideOut : 0
  readonly property bool sliding: shift !== 0
  property real offset: active ? 0 : shift

  // Centered, but on whole device pixels (the parent says how big one is),
  // so text and edges inside don't land between pixels.
  readonly property real dpr: parent && parent.dpr > 0 ? parent.dpr : 1
  x: parent ? Math.round(((parent.width - width) / 2 + offset) * dpr) / dpr : 0
  // A view that hangs keeps to the top of a shape still taller than it,
  // rather than riding down to its middle and back.
  property bool hang: false
  y: parent ? Math.round((hang && parent.height > height ? 0 : (parent.height - height) / 2) * dpr) / dpr : 0
  opacity: active ? 1 : 0
  scale: active || sliding ? 1 : 0.86
  visible: opacity > 0.01
  enabled: active

  Behavior on offset {
    NumberAnimation {
      duration: Style.duration(slot.active ? 280 : 200)
      easing.type: Easing.Bezier
      easing.bezierCurve: Style.easeOut
    }
  }

  Behavior on opacity {
    SequentialAnimation {
      PauseAnimation { duration: slot.active ? 40 : 0 }
      NumberAnimation { duration: slot.active ? 240 : (slot.sliding ? 150 : 80); easing.type: Easing.OutCubic }
    }
  }

  Behavior on scale {
    SequentialAnimation {
      PauseAnimation { duration: slot.active ? 40 : 0 }
      NumberAnimation { duration: slot.active ? 380 : 90; easing.type: slot.active ? Easing.OutBack : Easing.InCubic; easing.overshoot: 1.1 }
    }
  }

  layer.enabled: opacity > 0.01 && opacity < 0.99
  layer.effect: MultiEffect {
    blurEnabled: true
    blurMax: 32
    blur: 1 - slot.opacity
  }
}
