import QtQuick
import qs.Commons
import "../IslandModel.js" as Model

// One notification in the opened inbox, or a stack of them from one app.
//
// A notification: click to jump to its app, the bell to mute that app, the
// moon to snooze it (out of the list for a while, then back), × to clear
// it. A stack (several from one app, shown as its newest with a count and a
// second card peeking out underneath): click to spread it out; the moon and
// × take all of them.
//
// The row only asks: the list it is in clears and snoozes, so it can let
// the row leave in style first.
Item {
  id: row

  property var island: null
  // { kind: "item" | "stack", entry, app, count }
  property var info: null
  property double now: 0
  // The bell was pressed: the row offers how long to mute the app for.
  property bool muting: false

  readonly property var entry: info ? info.entry : null
  readonly property bool stack: info !== null && info.kind === "stack"
  readonly property bool critical: entry !== null && entry.critical === true
  readonly property bool hovered: hover.hovered

  signal muteRequested()
  signal muteCancelled()
  signal clearRequested()
  signal snoozeRequested()

  HoverHandler { id: hover }

  // The rest of a stack, tucked in underneath: only its lower edge shows.
  Item {
    visible: row.stack
    anchors.horizontalCenter: parent.horizontalCenter
    y: parent.height
    width: parent.width - island.s(24)
    height: island.s(5)
    clip: true

    Rectangle {
      anchors.bottom: parent.bottom
      width: parent.width
      height: island.s(40)
      radius: card.radius
      color: Util.alpha(island.fg, 0.05)
    }
  }

  Rectangle {
    id: card
    anchors.fill: parent
    radius: island.innerRadius * 18 / 11
    color: Util.alpha(island.fg, cardMouse.containsMouse && !row.muting ? 0.1 : 0.055)

    Behavior on color { ColorAnimation { duration: Style.duration(120) } }

    MouseArea {
      id: cardMouse
      anchors.fill: parent
      hoverEnabled: true
      enabled: !row.muting
      cursorShape: Qt.PointingHandCursor
      onClicked: {
        if (!row.entry) return
        if (row.stack) island.toggleGroup(row.info.app)
        else island.notificationOpen(row.entry.key)
      }
    }

    AlbumArt {
      id: icon
      anchors.left: parent.left
      anchors.leftMargin: island.s(10)
      anchors.verticalCenter: parent.verticalCenter
      width: island.s(36)
      height: width
      radius: Math.round(width * 0.28)
      source: row.entry ? island.notificationIcon(row.entry) : ""
      placeholder: row.entry && row.entry.glyph ? row.entry.glyph : "󰂚"
      tint: row.critical ? island.urgentColor : island.accentColor
      fontFamily: island.fontFamily
    }

    // ------------------------------------------------ the notification
    Item {
      anchors.fill: parent
      opacity: row.muting ? 0 : 1
      visible: opacity > 0.01

      Behavior on opacity { NumberAnimation { duration: Style.duration(140) } }

      // × clears this one (or the whole stack).
      IconButton {
        id: close
        anchors.right: parent.right
        anchors.rightMargin: island.s(9)
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: island.s(24)
        glyph: "󰅖"
        glyphSize: island.f(12)
        color: island.fg
        fontFamily: island.fontFamily
        held: true
        onClicked: if (row.entry) row.clearRequested()
      }

      // Snooze: away for a while, then back in the list. With the pointer.
      IconButton {
        id: snooze
        anchors.right: close.left
        anchors.rightMargin: island.s(4)
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: island.s(24)
        glyph: "󰒲"
        glyphSize: island.f(12)
        color: island.fg
        fontFamily: island.fontFamily
        opacity: row.hovered ? 0.85 : 0
        visible: opacity > 0.01
        onClicked: if (row.entry) row.snoozeRequested()

        Behavior on opacity { NumberAnimation { duration: Style.duration(140) } }
      }

      // Mute this app: appears with the pointer.
      IconButton {
        id: bell
        anchors.right: snooze.left
        anchors.rightMargin: island.s(4)
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: island.s(24)
        glyph: "󰂛"
        glyphSize: island.f(12)
        color: island.fg
        fontFamily: island.fontFamily
        opacity: row.hovered ? 0.85 : 0
        visible: opacity > 0.01
        onClicked: row.muteRequested()

        Behavior on opacity { NumberAnimation { duration: Style.duration(140) } }
      }

      Column {
        anchors.left: parent.left
        anchors.leftMargin: island.s(56)
        anchors.right: bell.visible ? bell.left : close.left
        anchors.rightMargin: island.s(8)
        anchors.verticalCenter: parent.verticalCenter
        spacing: island.s(1)

        Row {
          width: parent.width
          spacing: island.s(6)

          Text {
            width: Math.min(implicitWidth, parent.width - (count.visible ? count.width + parent.spacing : 0))
            text: row.info ? row.info.app + "  ·  " + Model.ago(row.entry.time, row.now)
              + (row.entry.woke === true ? "  ·  was snoozed" : "") : ""
            textFormat: Text.PlainText
            renderType: Text.NativeRendering
            elide: Text.ElideRight
            font.family: island.textFamily
            font.pixelSize: island.f(10)
            color: row.critical ? island.urgentColor : island.fgDim
          }

          // How many are in the stack.
          Rectangle {
            id: count
            visible: row.stack
            anchors.verticalCenter: parent.verticalCenter
            height: countText.implicitHeight + island.s(1)
            width: countText.implicitWidth + island.s(10)
            radius: height / 2
            color: Util.alpha(island.accentColor, 0.24)

            Text {
              id: countText
              anchors.centerIn: parent
              text: row.stack ? String(row.info.count) : ""
              textFormat: Text.PlainText
              renderType: Text.NativeRendering
              font.family: island.fontFamily
              font.pixelSize: island.f(9)
              font.weight: Font.DemiBold
              color: island.accentColor
            }
          }
        }

        Text {
          width: parent.width
          text: row.entry ? row.entry.summary : ""
          textFormat: Text.PlainText
          renderType: Text.NativeRendering
          elide: Text.ElideRight
          font.family: island.textFamily
          font.pixelSize: island.f(12)
          font.weight: Font.DemiBold
          color: island.fg
        }

        Text {
          width: parent.width
          visible: text !== ""
          text: row.entry ? row.entry.body : ""
          textFormat: Text.PlainText
          renderType: Text.NativeRendering
          elide: Text.ElideRight
          font.family: island.textFamily
          font.pixelSize: island.f(11)
          color: island.fgDim
        }
      }
    }

    // ------------------------------------------------- how long to mute
    Item {
      anchors.fill: parent
      opacity: row.muting ? 1 : 0
      visible: opacity > 0.01

      Behavior on opacity { NumberAnimation { duration: Style.duration(160) } }

      IconButton {
        id: cancel
        anchors.right: parent.right
        anchors.rightMargin: island.s(9)
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: island.s(24)
        glyph: "󰅖"
        glyphSize: island.f(12)
        color: island.fg
        fontFamily: island.fontFamily
        onClicked: row.muteCancelled()
      }

      Row {
        id: choices
        anchors.right: cancel.left
        anchors.rightMargin: island.s(6)
        anchors.verticalCenter: parent.verticalCenter
        spacing: island.s(5)

        Repeater {
          // In a mode, an app can also be kept quiet just for that mode.
          model: [
            { label: "1 hour", mode: "hour" },
            { label: "Today", mode: "today" }
          ].concat(island.modeInfo ? [{ label: "In " + island.modeInfo.label, mode: "mode" }] : [])
           .concat([{ label: "Always", mode: "always" }])

          Rectangle {
            id: choice
            required property var modelData
            height: island.s(26)
            width: choiceText.implicitWidth + island.s(20)
            radius: height / 2
            color: Util.alpha(island.orangeColor, choiceMouse.pressed ? 0.34 : (choiceMouse.containsMouse ? 0.26 : 0.16))

            Behavior on color { ColorAnimation { duration: Style.duration(120) } }

            Text {
              id: choiceText
              anchors.centerIn: parent
              text: choice.modelData.label
              textFormat: Text.PlainText
              renderType: Text.NativeRendering
              font.family: island.textFamily
              font.pixelSize: island.f(11)
              font.weight: Font.DemiBold
              color: island.orangeColor
            }

            MouseArea {
              id: choiceMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (choice.modelData.mode === "mode") island.muteInMode(row.info.app)
                else island.muteApp(row.info.app, choice.modelData.mode)
                row.muteCancelled()
              }
            }
          }
        }
      }

      Text {
        anchors.left: parent.left
        anchors.leftMargin: island.s(56)
        anchors.right: choices.left
        anchors.rightMargin: island.s(8)
        anchors.verticalCenter: parent.verticalCenter
        text: row.info ? "Mute " + row.info.app : ""
        textFormat: Text.PlainText
        renderType: Text.NativeRendering
        elide: Text.ElideRight
        font.family: island.textFamily
        font.pixelSize: island.f(12)
        font.weight: Font.DemiBold
        color: island.fg
      }
    }
  }
}
