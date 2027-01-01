import QtQuick
import qs.Commons
import "../IslandModel.js" as Model

// A cleared notification turning to dust. It is handed a picture of the row
// as it was and takes the row's place: a front crosses it from the × to its
// far end, and behind the front the row comes apart into grains that glow
// for a moment, then drift off on the air and thin out to nothing.
//
// One of these is made per row cleared and thrown away when it is done.
Canvas {
  id: fx

  property var island: null
  // The row as it was (the address grabToImage gave its picture), and
  // where it was. The picture is taken into this canvas's own keeping at
  // once: the grab itself does not outlive the call that delivers it.
  property string shot: ""
  property real sx: 0
  property real sy: 0
  property real sw: 0
  property real sh: 0
  // Before it starts: when a whole list goes, row after row.
  property int wait: 0

  // The side of a grain, and the room the dust has to fly in.
  readonly property int grain: Math.max(2, Math.round(island.s(4)))
  readonly property int fly: Math.round(island.s(96))
  readonly property int rise: Math.round(island.s(52))
  readonly property int sink: Math.round(island.s(14))

  property real t: 0
  property int cols: 0
  property int rows: 0
  property var grains: []
  property bool freed: false
  readonly property string ink: String(island.fg)
  readonly property string glow: String(island.accentColor)

  // It has taken the row's place; the list may close up under it now; and
  // it is over.
  signal began()
  signal released()
  signal finished()

  x: sx - sink
  y: sy - rise
  width: sw + sink + fly
  height: sh + rise + sink
  z: 50

  Component.onCompleted: {
    cols = Math.max(1, Math.ceil(sw / grain))
    rows = Math.max(1, Math.ceil(sh / grain))
    grains = Model.dustGrains(cols, rows)
    loadImage(shot)
    if (isImageLoaded(shot)) ready()
  }
  onImageLoaded: if (isImageLoaded(shot)) ready()

  property bool up: false
  function ready() {
    if (up) return
    up = true
    requestPaint()
    began()
    if (wait > 0) hold.start()
    else run.start()
  }
  Timer { id: hold; interval: fx.wait; onTriggered: run.start() }

  // Never left hanging if the picture does not arrive.
  Timer {
    interval: 1700 + fx.wait
    running: true
    onTriggered: {
      if (!fx.up) { fx.up = true; fx.began() }
      if (!fx.freed) { fx.freed = true; fx.released() }
      fx.finished()
    }
  }

  NumberAnimation {
    id: run
    target: fx
    property: "t"
    from: 0; to: 1
    duration: 880
    onFinished: fx.finished()
  }

  onTChanged: {
    // The front has crossed: nothing of the row is left standing.
    if (!freed && t >= Model.dustSweep + 0.06) { freed = true; released() }
    requestPaint()
  }

  onPaint: {
    var ctx = getContext("2d")
    ctx.clearRect(0, 0, width, height)
    if (!up || t >= 1) return
    var url = shot
    var g = grain, ox = sink, oy = rise
    var at = { age: 0, dx: 0, dy: 0 }

    // What the front has not reached yet, in one piece.
    var solid = Math.max(0, Math.min(cols, Math.floor((cols - 1) * (1 - t / Model.dustSweep))))
    ctx.globalAlpha = 1
    if (solid > 0) {
      var w = Math.min(solid * g, sw)
      ctx.drawImage(url, 0, 0, w, sh, ox, oy, w, sh)
    }

    for (var y = 0; y < rows; y++) {
      var gy = y * g, gh = Math.min(g, sh - gy)
      if (gh <= 0) continue
      for (var x = solid; x < cols; x++) {
        var gx = x * g, gw = Math.min(g, sw - gx)
        if (gw <= 0) continue
        var grainOf = grains[y * cols + x]
        if (t <= grainOf.start) {
          // Not let go yet.
          ctx.globalAlpha = 1
          ctx.drawImage(url, gx, gy, gw, gh, ox + gx, oy + gy, gw, gh)
          continue
        }
        if (!Model.dustAt(grainOf, t, at)) continue
        var fade = 1 - at.age
        var size = g * (1 - 0.62 * at.age)
        var px = ox + gx + at.dx * g, py = oy + gy + at.dy * g
        ctx.globalAlpha = fade * fade
        ctx.drawImage(url, gx, gy, gw, gh, px, py, size, size)
        // The row's own stuff is faint: some grains are given body.
        if (grainOf.speck) {
          ctx.globalAlpha = 0.2 * fade
          ctx.fillStyle = ink
          ctx.fillRect(px, py, size, size)
        }
        // Freshly let go, they glow; a few go on glowing.
        if (grainOf.spark || at.age < 0.22) {
          ctx.globalAlpha = (grainOf.spark ? 0.85 : 0.5 * (1 - at.age / 0.22)) * fade
          ctx.fillStyle = glow
          ctx.fillRect(px, py, size, size)
        }
      }
    }
    ctx.globalAlpha = 1
  }
}
