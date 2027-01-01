import QtQuick
import qs.Commons
import "../IslandModel.js" as Model

// The reminders still to come, soonest first, each with how long is left in
// the unit that suits it: seconds inside the last minute, then minutes, hours
// and minutes, days and hours. The ring is how much of the wait is left.
// Point at one to read when it is due instead.
Rectangle {
  id: card

  property var island: null
  property var list: []
  // How many of them there is room for.
  property int rows: 0
  property double now: Date.now()

  readonly property int pad: island.s(12)
  readonly property var shown: list.slice(0, Math.max(0, rows))
  readonly property int over: Math.max(0, list.length - shown.length)

  radius: island.innerRadius
  color: Util.alpha(island.fg, 0.055)
  clip: true

  function dueText(at) {
    var when = new Date(at)
    var clock = island.clockFormat.indexOf("AP") !== -1 ? "h:mm AP" : "HH:mm"
    if (Model.dayKey(at) === Model.dayKey(card.now)) return Qt.formatDateTime(when, clock)
    return Qt.locale().toString(when, "ddd d") + ", " + Qt.formatDateTime(when, clock)
  }

  // The countdowns' own tick, only while there is one to see.
  Timer {
    interval: 1000
    repeat: true
    triggeredOnStart: true
    running: card.visible && card.list.length > 0
    onTriggered: card.now = Date.now()
  }

  Text {
    id: title
    x: card.pad + island.s(4)
    y: island.s(9)
    text: "Reminders"
    textFormat: Text.PlainText
    renderType: Text.NativeRendering
    font.family: island.textFamily
    font.pixelSize: island.f(11)
    font.weight: Font.DemiBold
    color: island.fgDim
  }

  Text {
    anchors.left: title.right
    anchors.leftMargin: island.s(7)
    anchors.baseline: title.baseline
    text: String(card.list.length)
    textFormat: Text.PlainText
    renderType: Text.NativeRendering
    font.family: island.fontFamily
    font.pixelSize: island.f(10)
    font.features: { "tnum": 1 }
    color: Util.alpha(island.fg, 0.4)
  }

  Text {
    visible: card.over > 0
    anchors.right: parent.right
    anchors.rightMargin: card.pad + island.s(4)
    anchors.baseline: title.baseline
    text: "+" + card.over + " more"
    textFormat: Text.PlainText
    renderType: Text.NativeRendering
    font.family: island.textFamily
    font.pixelSize: island.f(10)
    color: Util.alpha(island.fg, 0.4)
  }

  Column {
    x: card.pad
    y: island.s(Model.sideRemindBase - 6)
    width: parent.width - card.pad * 2

    Repeater {
      model: card.shown

      Item {
        id: row
        required property var modelData
        readonly property real remaining: modelData.at - card.now
        readonly property bool soon: Model.reminderSoon(remaining)
        width: parent.width
        height: island.s(Model.sideRemindRow)

        HoverHandler { id: hover }

        Rectangle {
          anchors.fill: parent
          anchors.topMargin: island.s(1)
          anchors.bottomMargin: island.s(1)
          radius: island.innerRadius * 0.6
          color: Util.alpha(island.fg, hover.hovered ? 0.07 : 0)
          Behavior on color { ColorAnimation { duration: Style.duration(120) } }
        }

        ProgressRing {
          id: ring
          x: island.s(5)
          anchors.verticalCenter: parent.verticalCenter
          width: island.s(14)
          height: width
          lineWidth: Math.max(1.5, island.s(2))
          progress: Model.reminderLeft(row.modelData, card.now)
          color: row.soon ? island.accentColor : Util.alpha(island.fg, 0.75)
        }

        Text {
          id: count
          anchors.right: parent.right
          anchors.rightMargin: island.s(6)
          anchors.verticalCenter: parent.verticalCenter
          text: hover.hovered ? card.dueText(row.modelData.at) : Model.countdown(row.remaining)
          textFormat: Text.PlainText
          renderType: Text.NativeRendering
          font.family: island.fontFamily
          font.pixelSize: island.f(11)
          font.weight: row.soon && !hover.hovered ? Font.DemiBold : Font.Normal
          font.features: { "tnum": 1 }
          color: hover.hovered ? island.fgDim : (row.soon ? island.accentColor : island.fg)
        }

        Text {
          anchors.left: ring.right
          anchors.leftMargin: island.s(9)
          anchors.right: count.left
          anchors.rightMargin: island.s(10)
          anchors.verticalCenter: parent.verticalCenter
          text: row.modelData.label
          textFormat: Text.PlainText
          renderType: Text.NativeRendering
          elide: Text.ElideRight
          font.family: island.textFamily
          font.pixelSize: island.f(12)
          color: island.fg
        }
      }
    }
  }
}
