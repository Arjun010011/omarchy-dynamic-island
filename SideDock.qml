import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.Commons
import "views"
import "IslandModel.js" as Model

// The side panel: the island popped out and docked against the right edge
// of the screen, from under the bar to the bottom. It is a layer of its
// own, mapped while the panel is docked.
//
// Out, it takes its room from the windows the way the bar does ("sidePush")
// and only the panel itself takes input. Tucked away, all that is left is a
// sliver of light on the screen edge: resting the pointer on that edge (or
// clicking the sliver) brings the panel back out, with a wiggle as it
// arrives.
//
// In the notch style it hangs from the screen edge the way the notch hangs
// from the top, shoulders and all, and grows out of that edge; in the
// floating style it is a card that slides in beside it.
PanelWindow {
  id: dock

  property var island: null
  // False while the island's own window is being remapped after a monitor
  // change: this one goes and comes back with it.
  property bool ready: true
  // How far down into this window the island's body reaches while it is
  // over this side of the screen (0 when it is not): the panel starts
  // below it, so the two never overlap.
  property real islandReach: 0

  readonly property bool docked: island.sideOpen
  readonly property bool open: island.sideOut
  readonly property bool tucked: docked && !open
  // 0 away, 1 out.
  property real shown: open ? 1 : 0
  Behavior on shown {
    enabled: dock.island.configLoaded
    NumberAnimation {
      duration: Style.duration(dock.open ? 260 : 190)
      easing.type: Easing.Bezier
      easing.bezierCurve: Style.easeOut
    }
  }
  // Liquid: a sprung copy of `shown`. The body trails the slide by the
  // difference, swings past where it belongs and settles.
  property real lag: shown
  Behavior on lag {
    enabled: dock.island.liquid && dock.island.configLoaded
    SpringAnimation { spring: 5.2; damping: 0.13; mass: 1.0; epsilon: 0.0005 }
  }
  readonly property real wiggle: island.liquid ? Model.sideWiggle(lag, shown, reach, island.s(18)) : 0

  readonly property bool flush: island.notch
  readonly property real gap: island.s(8)
  readonly property real cardWidth: island.s(island.sideWidth)
  // What the panel takes from the screen, edge to its far side.
  readonly property real reach: cardWidth + (flush ? 0 : gap)

  visible: ready && (docked || shown > 0.002)
  anchors { top: true; right: true; bottom: true }
  implicitWidth: reach + island.s(44)
  color: "transparent"

  WlrLayershell.namespace: "dynamic-island-side"
  WlrLayershell.layer: island.setting("layer", "top") === "overlay" ? WlrLayer.Overlay : WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  // Under the bar and above the dock, wherever those are. Out, it is in the
  // way like any window: the others stop at it ("sidePush": false lets it
  // lie over them instead). Tucked away it takes nothing.
  exclusionMode: ExclusionMode.Normal
  exclusiveZone: island.sidePush && open ? Math.round(reach + (flush ? 0 : gap)) : 0

  mask: Region {
    item: card
    Region { item: edge; intersection: Intersection.Combine }
    Region { item: grip; intersection: Intersection.Combine }
  }

  // The pointer has to come to the edge after the panel was tucked away:
  // one that was already resting there when it went does not call it back.
  property bool armed: false
  onTuckedChanged: {
    armed = false
    if (tucked) arm.restart()
    else arm.stop()
  }
  Timer { id: arm; interval: 450; onTriggered: dock.armed = true }
  // Started tucked away (it is remembered): the edge is live from the start.
  Component.onCompleted: if (tucked) arm.restart()
  Timer {
    id: dwell
    interval: Model.sideEdgeDwell
    onTriggered: if (dock.tucked && edgeMouse.containsMouse) dock.island.sideDo("show")
  }

  Item {
    id: stage
    anchors.fill: parent

    readonly property real unit: dock.island.s(100) / 100
    readonly property var ear: dock.flush ? Model.shoulder(dock.island.flare, dock.cardWidth, unit) : ({ w: 0, h: 0 })
    readonly property real radius: dock.island.s(100 * Model.cornerRadius(28, 400, dock.island.roundness)) / 100
    // Clear of the island when it opens over this corner of the screen.
    property real topEdge: dock.gap + ear.w + Math.max(0, dock.islandReach)
    Behavior on topEdge {
      enabled: dock.island.configLoaded && dock.visible
      SpringAnimation { spring: 3.4; damping: 0.32; mass: 1.0; epsilon: 0.25 }
    }
    // Hanging from the edge, the body grows out of it; floating, it slides.
    readonly property real depth: dock.flush
      ? Math.max(0, dock.cardWidth * dock.shown + dock.wiggle) : dock.cardWidth

    // The panel's place: what takes input, and what the content sits in.
    Item {
      id: card
      x: dock.flush ? stage.width - stage.depth
                    : stage.width - dock.gap - dock.cardWidth
                      + (1 - dock.shown) * (dock.reach + dock.island.s(36)) - dock.wiggle
      y: dock.island.snap(stage.topEdge)
      width: stage.depth
      height: Math.max(0, stage.height - y - dock.gap - stage.ear.w)
    }

    // ---- tucked away -------------------------------------------------
    // The very edge of the screen: resting the pointer here calls the
    // panel back ("sideEdge").
    Item {
      id: edge
      readonly property bool live: dock.tucked && dock.island.sideEdge
      // Over the sliver's own patch: the very edge is the edge all the way down.
      z: 1
      x: stage.width - width
      y: card.y
      width: live ? Math.max(2, dock.island.s(2)) : 0
      height: live ? card.height : 0

      MouseArea {
        id: edgeMouse
        anchors.fill: parent
        hoverEnabled: true
        onContainsMouseChanged: {
          if (containsMouse && dock.armed) dwell.restart()
          else dwell.stop()
        }
        // Resting there when it was tucked away does not bring it straight
        // back; moving along the edge afterwards does.
        onPositionChanged: if (containsMouse && dock.armed && !dwell.running) dwell.restart()
        onClicked: dock.island.sideDo("show")
      }
    }

    // The sliver that says the panel is there, and a little room around it
    // to catch a click.
    Item {
      id: grip
      readonly property bool live: dock.tucked
      x: stage.width - width
      y: Math.round(card.y + (card.height - height) / 2)
      width: live ? dock.island.s(14) : 0
      height: live ? dock.island.s(92) : 0

      MouseArea {
        id: gripMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: dock.island.sideDo("show")
      }
    }

    Rectangle {
      id: sliver
      readonly property bool near: gripMouse.containsMouse || edgeMouse.containsMouse
      // Something is waiting in the list: it says so.
      readonly property bool waiting: dock.island.inbox.length > 0
      x: stage.width - width - dock.island.s(near ? 3 : 2)
      y: Math.round(card.y + (card.height - height) / 2)
      width: dock.island.s(near ? 5 : 3)
      height: dock.island.s(near ? 72 : 56)
      radius: width / 2
      color: waiting || near ? dock.island.accentColor : dock.island.fg
      opacity: dock.tucked ? (near ? 0.95 : (waiting ? 0.7 : 0.3)) * (1 - dock.shown) : 0
      visible: opacity > 0.01

      Behavior on width { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
      Behavior on height { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
      Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
      Behavior on color { ColorAnimation { duration: Style.duration(160) } }
    }

    // ---- the panel ----------------------------------------------------
    Rectangle {
      visible: dock.island.shadowEnabled && card.width > 8 && dock.shown > 0.002
      x: card.x + dock.island.s(4)
      y: card.y + dock.island.s(12)
      width: Math.max(0, card.width - dock.island.s(dock.flush ? 4 : 10))
      height: Math.max(0, card.height - dock.island.s(16))
      radius: stage.radius
      color: "#000000"
      opacity: (dock.island.translucent ? 0.26 : (dock.island.lightBody ? 0.2 : 0.4)) * dock.shown

      layer.enabled: visible
      layer.effect: MultiEffect {
        blurEnabled: true
        blur: 1.0
        blurMax: 48
        autoPaddingEnabled: true
      }
    }

    // Notch style: the island's own outline, turned to hang from the right
    // edge. In its own space x runs down the screen and y in from the edge.
    Shape {
      id: tab
      visible: dock.flush && stage.depth > 2
      x: stage.width
      width: stage.height
      height: stage.width
      transform: Rotation { angle: 90 }
      preferredRendererType: Shape.CurveRenderer

      readonly property var outline: Model.notchOutline({
        x0: card.y, x1: card.y + card.height, h: stage.depth,
        r: Math.min(stage.radius, stage.depth / 2), ear: stage.ear,
        dockLeft: 0, dockRight: 0, lean: 0
      })

      ShapePath {
        strokeColor: "transparent"
        fillGradient: LinearGradient {
          x1: card.y; y1: 0; x2: card.y + Math.max(1, card.height); y2: 0
          GradientStop { position: 0; color: dock.island.bodyTop }
          GradientStop { position: 1; color: dock.island.bodyBottom }
        }
        PathSvg { path: tab.outline.fill }
      }

      ShapePath {
        fillColor: "transparent"
        strokeColor: dock.island.rim
        strokeWidth: 1
        PathSvg { path: tab.outline.rim }
      }
    }

    // Floating style: a card of the same stuff as the island.
    Shape {
      id: slab
      visible: !dock.flush && dock.shown > 0.002
      anchors.fill: parent
      opacity: Math.min(1, dock.shown * 1.6)
      preferredRendererType: Shape.CurveRenderer

      readonly property var outline: Model.capsuleShape(
        card.x + 0.5, card.y + 0.5, Math.max(0, card.width - 1), Math.max(0, card.height - 1),
        Math.max(0, stage.radius - 0.5), {})

      ShapePath {
        strokeColor: "transparent"
        fillGradient: LinearGradient {
          x1: 0; y1: card.y; x2: 0; y2: card.y + Math.max(1, card.height)
          GradientStop { position: 0; color: dock.island.bodyTop }
          GradientStop { position: 1; color: dock.island.bodyBottom }
        }
        PathSvg { path: slab.outline.fill }
      }

      ShapePath {
        fillColor: "transparent"
        strokeColor: dock.island.rim
        strokeWidth: 1
        PathSvg { path: slab.outline.rim }
      }
    }

    // The content keeps its full width and is uncovered as the body grows.
    Item {
      x: card.x
      y: card.y
      width: card.width
      height: card.height
      clip: true
      visible: dock.shown > 0.002
      opacity: dock.flush ? Math.max(0, dock.shown * 2 - 1) : Math.min(1, dock.shown * 1.6)

      SidePanel {
        width: dock.cardWidth
        height: parent.height
        island: dock.island
        visible: dock.visible && dock.shown > 0.002
      }
    }
  }
}
