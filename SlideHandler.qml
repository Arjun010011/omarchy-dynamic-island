import QtQuick

// Grab the island and slide it sideways.
//
// A pointer handler rather than a MouseArea, so a drag can start anywhere on
// the island: once the pointer has travelled past the drag threshold this
// takes the grab from whatever was pressed (the click it would have made is
// cancelled), while a press that stays put still clicks as before.
//
// It only reports where the island's center is being dragged to, in scene
// coordinates; the island decides what that means and keeps the position.
DragHandler {
  id: slide

  // The island's center right now. Read once, when a drag starts.
  required property real center

  // Where the island's center and the pointer were when the drag took hold.
  // Measured from there, not from the press, so the island does not jump by
  // the drag threshold as it starts to move.
  property real grabCenter: 0
  property real grabX: 0

  signal moved(real center)
  signal dropped()

  target: null
  acceptedButtons: Qt.LeftButton
  xAxis.enabled: true
  yAxis.enabled: false
  cursorShape: Qt.ClosedHandCursor

  onActiveChanged: {
    if (active) {
      grabCenter = center
      grabX = centroid.scenePosition.x
    } else {
      dropped()
    }
  }

  // Scene coordinates on purpose: the island moves (and is scaled while
  // held), so anything measured relative to it would feed back into itself.
  onCentroidChanged: if (active) moved(grabCenter + centroid.scenePosition.x - grabX)
}
