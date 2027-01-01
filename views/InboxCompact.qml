import QtQuick
import qs.Commons

// Unread notifications, compact: a bell on the leading edge and how many are
// waiting on the trailing edge, the time-sensitive ones counted apart.
Item {
  id: view

  property var island: null

  Text {
    anchors.left: parent.left
    anchors.leftMargin: island.s(13)
    anchors.verticalCenter: parent.verticalCenter
    text: "󰂚"
    textFormat: Text.PlainText
    renderType: Text.NativeRendering
    font.family: island.fontFamily
    font.pixelSize: island.f(15)
    color: island.accentColor
  }

  component Badge: Rectangle {
    property string label: ""
    property color tone: island.accentColor
    anchors.verticalCenter: parent.verticalCenter
    height: island.s(18)
    width: Math.max(height, badgeText.implicitWidth + island.s(12))
    radius: height / 2
    color: Util.alpha(tone, 0.22)

    Text {
      id: badgeText
      anchors.centerIn: parent
      text: parent.label
      textFormat: Text.PlainText
      renderType: Text.NativeRendering
      font.family: island.fontFamily
      font.pixelSize: island.f(11)
      font.weight: Font.DemiBold
      color: parent.tone
    }
  }

  Row {
    anchors.right: parent.right
    anchors.rightMargin: island.s(9)
    height: parent.height
    spacing: island.s(5)

    Badge {
      visible: island.alertCounts.urgent > 0
      label: "󰥕 " + island.alertCounts.urgent
      tone: island.urgentColor
    }

    Badge {
      visible: island.alertCounts.normal > 0 || island.alertCounts.urgent === 0
      label: String(island.alertCounts.normal)
    }
  }
}
