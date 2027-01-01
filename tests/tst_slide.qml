import QtQuick
import QtTest
import ".."
import "../IslandModel.js" as Model

// A stand-in for the island's stage: a strip with the island on it, the
// press area that makes it clickable, and a button inside it, wired to the
// SlideHandler the way Island.qml wires it.
Item {
  id: stage
  width: 1000
  height: 100

  readonly property real margin: 10
  readonly property real reach: 16
  property real position: 0.5
  property int clicks: 0
  property int buttonClicks: 0
  property int drops: 0

  Rectangle {
    id: island
    width: 200
    height: 40
    x: Model.islandLeft(stage.width, width, stage.position, stage.margin)
    scale: press.pressed || slide.active ? 0.965 : 1
    transformOrigin: Item.Top

    MouseArea {
      id: press
      anchors.fill: parent
      onClicked: stage.clicks++
    }

    MouseArea {
      id: button
      x: 150
      width: 40
      height: 40
      onClicked: stage.buttonClicks++
    }

    SlideHandler {
      id: slide
      center: island.x + island.width / 2
      onMoved: function(center) {
        stage.position = Model.slidePosition(center, stage.width, island.width, stage.margin, stage.reach)
      }
      onDropped: stage.drops++
    }
  }

  TestCase {
    name: "Slide"
    when: windowShown

    function init() {
      stage.position = 0.5
      stage.clicks = 0
      stage.buttonClicks = 0
      stage.drops = 0
    }

    // Press at `from`, travel to `to` in steps, let go. Stage coordinates,
    // since the island moves under the pointer.
    function drag(from, to) {
      var step = to > from ? 5 : -5
      mousePress(stage, from, 20)
      for (var x = from + step; step > 0 ? x <= to : x >= to; x += step) mouseMove(stage, x, 20)
      mouseRelease(stage, to, 20)
    }

    function test_click_still_clicks() {
      mouseClick(stage, 500, 20)
      compare(stage.clicks, 1)
      compare(stage.position, 0.5)
      compare(stage.drops, 0)
    }

    function test_small_wobble_is_a_click() {
      mousePress(stage, 500, 20)
      mouseMove(stage, 504, 20)
      mouseRelease(stage, 504, 20)
      compare(stage.clicks, 1)
      compare(stage.position, 0.5)
    }

    function test_drag_moves_island_and_cancels_click() {
      drag(500, 700)
      verify(stage.position > 0.65, "position " + stage.position)
      verify(stage.position < 0.72, "position " + stage.position)
      // The island went with the pointer: its center is where it was let go,
      // less the few pixels travelled before the drag took hold.
      var center = island.x + island.width / 2
      verify(Math.abs(center - 700) <= 20, "center " + center)
      compare(stage.clicks, 0)
      compare(stage.drops, 1)
      verify(!slide.active)
    }

    function test_drag_from_a_button_moves_island_not_button() {
      // 560 is inside the button (island.x 400 + 150..190).
      drag(560, 300)
      verify(stage.position < 0.3, "position " + stage.position)
      compare(stage.buttonClicks, 0)
      compare(stage.clicks, 0)
    }

    function test_button_still_clicks() {
      mouseClick(stage, 570, 20)
      compare(stage.buttonClicks, 1)
      compare(stage.clicks, 0)
    }

    function test_vertical_drag_does_not_slide() {
      mousePress(stage, 500, 10)
      for (var y = 15; y <= 35; y += 5) mouseMove(stage, 500, y)
      mouseRelease(stage, 500, 35)
      compare(stage.position, 0.5)
      compare(stage.drops, 0)
    }

    function test_docks_against_the_right_edge() {
      drag(500, 995)
      compare(stage.position, 1)
      compare(island.x, stage.width - island.width - stage.margin)
      // Docked, it stays flush as it grows.
      island.width = 420
      compare(island.x, stage.width - 420 - stage.margin)
      island.width = 200
    }

    function test_docks_against_the_left_edge() {
      drag(500, 5)
      compare(stage.position, 0)
      compare(island.x, stage.margin)
    }

    function test_catches_on_the_middle() {
      stage.position = 0.8
      // Grab it at its center (800) and bring it back towards 500. It trails
      // the pointer by the travel that started the drag, so it ends a little
      // right of the middle, within reach of it, and catches.
      drag(800, 495)
      compare(stage.position, 0.5)
      compare(island.x, 400)
    }

    function test_right_button_does_not_slide() {
      mousePress(stage, 500, 20, Qt.RightButton)
      for (var x = 505; x <= 700; x += 5) mouseMove(stage, x, 20, -1, Qt.RightButton)
      mouseRelease(stage, 700, 20, Qt.RightButton)
      compare(stage.position, 0.5)
    }
  }

  TestCase {
    name: "Position"

    function test_parse() {
      compare(Model.parsePosition("left"), 0)
      compare(Model.parsePosition("center"), 0.5)
      compare(Model.parsePosition(" Right "), 1)
      compare(Model.parsePosition(75), 0.75)
      compare(Model.parsePosition("12.5"), 0.125)
      compare(Model.parsePosition(0), 0)
      compare(Model.parsePosition(100), 1)
      compare(Model.parsePosition(101), null)
      compare(Model.parsePosition(-1), null)
      compare(Model.parsePosition("middle"), null)
      compare(Model.parsePosition(""), null)
      compare(Model.parsePosition(null), null)
      compare(Model.parsePosition(undefined), null)
      compare(Model.parsePosition(true), null)
      compare(Model.parsePosition([]), null)
    }

    function test_fraction_falls_back_to_the_middle() {
      compare(Model.positionFraction("nonsense"), 0.5)
      compare(Model.positionFraction(undefined), 0.5)
      compare(Model.positionFraction("right"), 1)
    }

    function test_setting_round_trips() {
      compare(Model.positionSetting(0), "left")
      compare(Model.positionSetting(0.5), "center")
      compare(Model.positionSetting(1), "right")
      compare(Model.positionSetting(0.87543), 87.5)
      compare(Model.positionSetting(7), "right")
      compare(Model.positionSetting(-3), "left")
      compare(Model.positionFraction(Model.positionSetting(0.875)), 0.875)
    }

    function test_island_left() {
      // The middle is exactly where the island always was.
      compare(Model.islandLeft(1000, 200, 0.5, 10), 400)
      compare(Model.islandLeft(1000, 200, 0.8, 10), 700)
      compare(Model.islandLeft(1000, 200, 1, 10), 790)
      compare(Model.islandLeft(1000, 200, 0, 10), 10)
      // Wider than the screen allows: centered rather than pinned to a side.
      compare(Model.islandLeft(300, 400, 1, 10), -50)
    }

    function test_slide_position() {
      compare(Model.slidePosition(700, 1000, 200, 10, 16), 0.7)
      compare(Model.slidePosition(890, 1000, 200, 10, 16), 1)
      compare(Model.slidePosition(110, 1000, 200, 10, 16), 0)
      compare(Model.slidePosition(488, 1000, 200, 10, 16), 0.5)
      compare(Model.slidePosition(520, 1000, 200, 10, 16), 0.52)
      compare(Model.slidePosition(100, 0, 200, 10, 16), 0.5)
    }
  }
}
