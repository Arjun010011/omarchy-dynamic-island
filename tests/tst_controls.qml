import QtQuick
import QtTest
import "../views"

// The settings panel's own controls, driven the way the panel drives them.
Item {
  id: stage
  width: 500
  height: 200

  // What the controls need of the island.
  QtObject {
    id: fake
    property color fg: "#ffffff"
    property color fgDim: "#999999"
    property color accentColor: "#0a84ff"
    property string textFamily: ""
    property string fontFamily: ""
    property bool adjusting: false
    function s(px) { return px }
    function f(px) { return px }
  }

  property var picked: null
  property var sizes: [{ label: "Small", value: 0.85 }, { label: "Medium", value: 1 }, { label: "Large", value: 1.15 }]

  // A value that is right from the start and never changes: the highlight
  // must still find its cell.
  Segmented {
    id: fixed
    island: fake
    options: stage.sizes
    value: 1
  }

  Segmented {
    id: seg
    y: 40
    island: fake
    options: stage.sizes
    value: 0.85
    onPicked: function(value) { stage.picked = value; seg.value = value }
  }

  // Never clicked: QtTest leaves a clicked area "hovered" for good.
  Segmented {
    id: hovered
    y: 120
    island: fake
    options: stage.sizes
    value: 0.85
  }

  // Given a width, the choices share it.
  Segmented {
    id: wide
    y: 150
    width: 304
    fill: true
    island: fake
    options: [{ label: "A", value: 1 }, { label: "Longer", value: 2 }, { label: "C", value: 3 }]
    value: 1
  }

  FlipCard {
    id: card
    x: 380
    y: 20
    width: 60
    height: 60
    text: "07"
  }

  property var chipValues: ["time"]
  property var lastToggle: null
  Chips {
    id: chips
    y: 80
    island: fake
    options: [{ label: "Time", value: "time" }, { label: "Date", value: "date" }]
    values: stage.chipValues
    onToggled: function(value, on) { stage.lastToggle = { value: value, on: on } }
  }

  TestCase {
    name: "Controls"
    when: windowShown

    function test_highlight_finds_a_value_set_from_the_start() {
      compare(fixed.index, 1)
      verify(fixed.target !== null)
      compare(fixed.target.modelData.label, "Medium")
    }

    function test_highlight_follows_the_pick() {
      compare(seg.index, 0)
      verify(seg.target !== null)
      compare(seg.target.modelData.label, "Small")
      var third = seg.target.parent.children[2]
      mouseClick(third)
      compare(stage.picked, 1.15)
      compare(seg.index, 2)
      compare(seg.target.modelData.label, "Large")
    }

    function test_no_highlight_for_a_value_that_is_not_an_option() {
      seg.value = 7
      compare(seg.index, -1)
      compare(seg.target, null)
      seg.value = 0.85
      verify(seg.target !== null)
    }

    function test_new_options_get_a_highlight_too() {
      fixed.options = [{ label: "One", value: 1 }, { label: "Two", value: 2 }]
      compare(fixed.index, 0)
      verify(fixed.target !== null)
      compare(fixed.target.modelData.label, "One")
      fixed.options = stage.sizes
      compare(fixed.target.modelData.label, "Medium")
    }

    function test_it_says_which_choice_the_pointer_is_on() {
      compare(hovered.hoverIndex, -1)
      var cells = hovered.target.parent.children
      mouseMove(cells[1], 3, 3)
      compare(hovered.hoverIndex, 1)
      mouseMove(cells[2], 3, 3)
      compare(hovered.hoverIndex, 2)
      mouseMove(stage, 470, 180)
      tryCompare(hovered, "hoverIndex", -1)
    }

    function test_choices_share_a_given_width() {
      compare(wide.width, 304)
      var cells = wide.target.parent.children
      compare(cells[0].width, 100)
      compare(cells[1].width, 100)
      compare(cells[2].width, 100)
    }

    function test_a_flip_card_lands_on_the_new_value() {
      compare(card.settled, "07")
      verify(!card.flipping)
      card.text = "08"
      // The old value is what turns away.
      compare(card.before, "07")
      verify(card.flipping)
      tryCompare(card, "flipping", false, 2000)
      compare(card.settled, "08")
      compare(card.land, 0)
      // Changed again mid-turn: it turns away from the one it was heading for.
      card.text = "09"
      card.text = "10"
      compare(card.before, "09")
      tryCompare(card, "settled", "10", 2000)
      // The same value again is no flip.
      card.text = "10"
      verify(!card.flipping)
    }

    function test_chips_report_what_was_switched() {
      var row = chips.children
      mouseClick(row[1])
      compare(stage.lastToggle.value, "date")
      compare(stage.lastToggle.on, true)
      mouseClick(row[0])
      compare(stage.lastToggle.value, "time")
      compare(stage.lastToggle.on, false)
    }
  }
}
