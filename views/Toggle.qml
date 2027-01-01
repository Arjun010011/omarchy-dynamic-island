import QtQuick
import qs.Commons

// An on/off switch for the settings panel.
Item {
  id: toggle

  property var island: null
  property bool checked: false

  signal toggled(bool value)

  implicitWidth: island.s(34)
  implicitHeight: island.s(20)
  width: implicitWidth
  height: implicitHeight

  Rectangle {
    anchors.fill: parent
    radius: height / 2
    color: toggle.checked ? island.accentColor : Util.alpha(island.fg, mouse.containsMouse ? 0.24 : 0.16)

    Behavior on color { ColorAnimation { duration: Style.duration(140) } }
  }

  Rectangle {
    readonly property real gap: island.s(2)
    width: parent.height - gap * 2
    height: width
    radius: width / 2
    y: gap
    x: toggle.checked ? parent.width - width - gap : gap
    color: "#ffffff"
    scale: mouse.pressed ? 0.9 : 1

    Behavior on x { NumberAnimation { duration: Style.duration(170); easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    anchors.margins: -island.s(5)
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: toggle.toggled(!toggle.checked)
  }
}
