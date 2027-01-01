import QtQuick
import qs.Commons
import "../IslandModel.js" as Model

// The opened inbox: every notification that was not clicked yet, newest
// first, under a header with Do Not Disturb and Clear.
//
// Several notifications from one app are stacked into a single row (see
// "groupNotifications"); click the stack to spread it out. On a row: click
// to jump to its app, the bell to mute that app for a while, the moon to
// snooze it, × to clear it.
//
// A cleared row turns to dust where it stood (Dust.qml), a snoozed one
// slides away, and the rows under it close up. With nothing waiting and
// room to spare (the side panel) there is a minefield to play.
Item {
  id: view

  property var island: null
  readonly property var rows: island.inboxRows
  readonly property int count: island.inbox.length
  readonly property int pad: island.s(14)
  readonly property int rowGap: island.s(Model.inboxRowGap)
  // Room kept clear for the buttons in the corner (the cog, the way out to
  // the side panel).
  property int cogRoom: island.s(13 + 26 + 6)
  // Space left between the header and the list, for whoever fills it.
  property real headRoom: 0
  // A tall place to be in (the side panel): the empty state sits in the
  // middle of it.
  property bool roomy: false
  property double now: Date.now()
  // The notification whose row is asking how long to mute its app.
  property int muteKey: -1
  readonly property bool motion: Style.duration(100) > 0
  readonly property int snoozedCount: island.snoozed ? island.snoozed.length : 0
  readonly property bool gameOn: fieldLoader.item !== null && fieldLoader.item.playable

  onVisibleChanged: if (!visible) muteKey = -1

  // ------------------------------------------------------------ leaving
  // Rows on their way out: their dust (or slide) is showing in their place.
  property var gone: ({})
  property bool clearing: false
  function tagOf(info) { return info.kind === "stack" ? "a:" + info.app : "k:" + info.entry.key }
  function setGone(tag, on) {
    var next = {}
    for (var k in gone) if (k !== tag) next[k] = true
    if (on) next[tag] = true
    gone = next
  }

  // The rows under one that went start where they were and slide up.
  property int settleFrom: -1
  property real settleShift: 0
  NumberAnimation {
    id: settle
    target: view
    property: "settleShift"
    to: 0
    duration: Style.duration(240)
    easing.type: Easing.Bezier
    easing.bezierCurve: Style.easeOut
    onFinished: view.settleFrom = -1
  }

  function take(how, info) {
    if (how === "snooze") {
      if (info.kind === "stack") island.notificationSnoozeApp(info.app)
      else island.notificationSnooze(info.entry.key)
    } else {
      if (info.kind === "stack") island.notificationDismissApp(info.app)
      else island.notificationDismiss(info.entry.key)
    }
  }

  // Take a row out of the list and close the list up over where it was.
  function closeUp(how, info, index, height) {
    var y = list.contentY
    settle.stop()
    settleFrom = index
    settleShift = motion ? height + rowGap : 0
    take(how, info)
    setGone(tagOf(info), false)
    list.contentY = Math.max(0, Math.min(y, Math.max(0, list.contentHeight - list.height)))
    settle.restart()
  }

  Component { id: dust; Dust {} }

  // Turn `item` to dust where it stands. `began` runs when the dust has
  // taken its place, `then` once the place is free. False when it cannot
  // (animations are off, nothing to draw), and neither is called.
  function dustOff(item, wait, began, then) {
    if (!motion || !item || item.width < 1 || item.height < 1) return false
    var w = Math.ceil(item.width), h = Math.ceil(item.height)
    return item.grabToImage(function(result) {
      var fx = null
      try {
        var at = item.mapToItem(view, 0, 0)
        if (result) fx = dust.createObject(view, {
          island: view.island, shot: String(result.url), wait: wait,
          sx: Math.round(at.x), sy: Math.round(at.y), sw: w, sh: h
        })
      } catch (e) { fx = null }
      if (!fx) { began(); then(); return }
      // The picture is usually there at once, and the dust already up.
      if (fx.up) began()
      else fx.began.connect(began)
      fx.released.connect(then)
      fx.finished.connect(function() { fx.destroy() })
    }, Qt.size(w, h))
  }

  function clearRow(slot) {
    var info = slot.modelData, index = slot.index, height = slot.height
    var tag = tagOf(info)
    if (clearing || gone[tag] === true || slot.leaving) return
    slot.leaving = true
    var done = false
    function then() {
      if (done) return
      done = true
      view.closeUp("clear", info, index, height)
    }
    if (!dustOff(slot, 0, function() { view.setGone(tag, true) }, then)) then()
  }

  function snoozeRow(slot) {
    if (clearing || slot.leaving) return
    slot.leaving = true
    if (!motion) closeUp("snooze", slot.modelData, slot.index, slot.height)
    else slot.slideAway()
  }

  // Clear: every row in sight goes to dust, one after another, and then
  // the lot is cleared.
  function clearEverything() {
    if (clearing) return
    var slots = []
    var kids = list.contentItem.children
    for (var i = 0; i < kids.length && slots.length < 14; i++) {
      var k = kids[i]
      if (!k || k.modelData === undefined || k.heading || !k.visible) continue
      if (k.y + k.height < list.contentY || k.y > list.contentY + list.height) continue
      slots.push(k)
    }
    slots.sort(function(a, b) { return a.y - b.y })
    var left = 0, over = false
    function finish() {
      if (over) return
      over = true
      view.clearing = false
      view.gone = ({})
      island.notificationClearAll()
    }
    clearing = true
    slots.forEach(function(slot, n) {
      var tag = view.tagOf(slot.modelData)
      var began = function() { view.setGone(tag, true) }
      var then = function() { left -= 1; if (left <= 0) finish() }
      if (view.dustOff(slot, n * 55, began, then)) left += 1
    })
    if (left === 0) finish()
  }

  Timer {
    interval: 30000
    repeat: true
    running: view.visible
    triggeredOnStart: true
    onTriggered: view.now = Date.now()
  }

  // ---------------------------------------------------------------- header
  Item {
    id: header
    x: view.pad
    y: view.pad
    width: parent.width - view.pad - view.cogRoom
    height: island.s(Model.inboxHeaderHeight)

    Text {
      id: title
      x: island.s(6)
      anchors.verticalCenter: parent.verticalCenter
      text: "Notifications"
      textFormat: Text.PlainText
      renderType: Text.NativeRendering
      font.family: island.textFamily
      font.pixelSize: island.f(14)
      font.weight: Font.DemiBold
      color: island.fg
    }

    // What is going on with them: how many wait, or that they are silenced.
    Text {
      anchors.left: title.right
      anchors.leftMargin: island.s(8)
      anchors.right: buttons.left
      anchors.rightMargin: island.s(8)
      anchors.baseline: title.baseline
      text: island.doNotDisturb
        ? "Snoozed" + (island.dndUntil > 0 ? "  ·  " + Model.untilLabel(island.dndUntil, view.now) : "")
        : (view.count > 0 ? String(view.count) : "")
      textFormat: Text.PlainText
      renderType: Text.NativeRendering
      elide: Text.ElideRight
      font.family: island.textFamily
      font.pixelSize: island.f(11)
      color: island.doNotDisturb ? island.orangeColor : island.fgDim
    }

    Row {
      id: buttons
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: island.s(6)

      // Snoozed ones waiting to come back: click to have them back now.
      Rectangle {
        visible: view.snoozedCount > 0
        anchors.verticalCenter: parent.verticalCenter
        height: island.s(24)
        width: napRow.implicitWidth + island.s(16)
        radius: height / 2
        color: Util.alpha(island.fg, napMouse.pressed ? 0.2 : (napMouse.containsMouse ? 0.13 : 0))

        Behavior on color { ColorAnimation { duration: Style.duration(120) } }

        Row {
          id: napRow
          anchors.centerIn: parent
          spacing: island.s(4)

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "󰒲"
            textFormat: Text.PlainText
            font.family: island.fontFamily
            font.pixelSize: island.f(11)
            color: island.fgDim
          }
          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: napMouse.containsMouse ? "Wake " + view.snoozedCount : String(view.snoozedCount)
            textFormat: Text.PlainText
            renderType: Text.NativeRendering
            font.family: island.textFamily
            font.pixelSize: island.f(11)
            color: island.fgDim
          }
        }

        MouseArea {
          id: napMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: island.wakeSnoozed()
        }
      }

      // Clear everything.
      Rectangle {
        visible: view.count > 0
        anchors.verticalCenter: parent.verticalCenter
        height: island.s(24)
        width: clearLabel.implicitWidth + island.s(20)
        radius: height / 2
        color: Util.alpha(island.fg, clearMouse.pressed ? 0.22 : (clearMouse.containsMouse ? 0.15 : 0.08))
        scale: clearMouse.pressed ? 0.96 : 1

        Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: Style.duration(120) } }

        Text {
          id: clearLabel
          anchors.centerIn: parent
          text: "Clear"
          textFormat: Text.PlainText
          renderType: Text.NativeRendering
          font.family: island.textFamily
          font.pixelSize: island.f(11)
          font.weight: Font.DemiBold
          color: island.fg
        }

        MouseArea {
          id: clearMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: view.clearEverything()
        }
      }

      // Do Not Disturb, on or off. (Timed silences are in the settings.)
      IconButton {
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: island.s(26)
        glyph: island.doNotDisturb ? "󰂛" : "󰂚"
        glyphSize: island.f(14)
        color: island.doNotDisturb ? island.orangeColor : island.fg
        fontFamily: island.fontFamily
        held: island.doNotDisturb
        opacity: island.doNotDisturb || hovered ? 1 : 0.5
        onClicked: island.setDnd(island.doNotDisturb ? "off" : "on")

        Behavior on opacity { NumberAnimation { duration: Style.duration(160) } }
      }
    }
  }

  // ----------------------------------------------------------------- empty
  Loader {
    id: fieldLoader
    active: view.roomy && island.sideGame
    visible: view.count === 0
    x: list.x
    y: list.y
    width: list.width
    height: list.height

    sourceComponent: Minefield {
      island: view.island
      caption: island.doNotDisturb ? "Nothing waiting. Banners are silenced." : "No notifications"
    }
  }

  Column {
    visible: view.count === 0 && !view.gameOn
    anchors.horizontalCenter: parent.horizontalCenter
    y: view.roomy ? Math.round(list.y + (list.height - height) / 2) : header.y + header.height + island.s(12) + view.headRoom
    spacing: island.s(10)

    Text {
      visible: view.roomy
      anchors.horizontalCenter: parent.horizontalCenter
      text: island.doNotDisturb ? "󰂛" : "󰂚"
      textFormat: Text.PlainText
      font.family: island.fontFamily
      font.pixelSize: island.f(30)
      color: Util.alpha(island.fg, 0.16)
    }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: island.doNotDisturb ? "Nothing waiting. Banners are silenced." : "No notifications"
      textFormat: Text.PlainText
      renderType: Text.NativeRendering
      font.family: island.textFamily
      font.pixelSize: island.f(12)
      color: island.fgDim
    }
  }

  // ------------------------------------------------------------------ rows
  ListView {
    id: list
    visible: view.count > 0
    x: view.pad
    y: header.y + header.height + island.s(8) + view.headRoom
    width: parent.width - view.pad * 2
    height: parent.height - y - view.pad
    clip: true
    spacing: view.rowGap
    boundsBehavior: Flickable.StopAtBounds
    model: view.rows

    delegate: Item {
      id: slot
      required property var modelData
      required property int index
      readonly property bool heading: modelData.kind === "group"
      width: ListView.view.width
      height: island.s(Model.inboxRowHeightOf(modelData))

      // On its way out: nothing more to press.
      property bool leaving: false
      // Snoozed: it slides off to the side and thins out.
      property real away: 0
      function slideAway() { leave.restart() }
      NumberAnimation {
        id: leave
        target: slot
        property: "away"
        from: 0; to: 1
        duration: Style.duration(210)
        easing.type: Easing.Bezier
        easing.bezierCurve: Style.easeOut
        onFinished: view.closeUp("snooze", slot.modelData, slot.index, slot.height)
      }

      enabled: !leaving && !view.clearing
      opacity: !heading && view.gone[view.tagOf(modelData)] === true ? 0 : 1 - away
      transform: Translate {
        x: slot.away * island.s(46)
        y: view.settleFrom >= 0 && slot.index >= view.settleFrom ? view.settleShift : 0
      }

      // An opened stack's heading: the app, how many, fold it back, clear it.
      Item {
        visible: slot.heading
        anchors.fill: parent

        Text {
          x: island.s(8)
          anchors.verticalCenter: parent.verticalCenter
          text: slot.heading ? slot.modelData.app + "  ·  " + slot.modelData.count : ""
          textFormat: Text.PlainText
          renderType: Text.NativeRendering
          font.family: island.textFamily
          font.pixelSize: island.f(11)
          font.weight: Font.DemiBold
          color: island.fgDim
        }

        Row {
          anchors.right: parent.right
          anchors.rightMargin: island.s(6)
          anchors.verticalCenter: parent.verticalCenter
          spacing: island.s(4)

          Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            height: island.s(20)
            width: lessLabel.implicitWidth + island.s(16)
            radius: height / 2
            color: Util.alpha(island.fg, lessMouse.pressed ? 0.2 : (lessMouse.containsMouse ? 0.13 : 0.07))

            Text {
              id: lessLabel
              anchors.centerIn: parent
              text: "Show less"
              textFormat: Text.PlainText
              renderType: Text.NativeRendering
              font.family: island.textFamily
              font.pixelSize: island.f(10)
              font.weight: Font.DemiBold
              color: island.fg
            }

            MouseArea {
              id: lessMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: island.toggleGroup(slot.modelData.app)
            }
          }

          IconButton {
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: island.s(20)
            glyph: "󰅖"
            glyphSize: island.f(10)
            color: island.fg
            fontFamily: island.fontFamily
            held: true
            onClicked: island.notificationDismissApp(slot.modelData.app)
          }
        }
      }

      InboxRow {
        visible: !slot.heading
        anchors.fill: parent
        island: view.island
        info: slot.heading ? null : slot.modelData
        now: view.now
        muting: !slot.heading && slot.modelData.entry.key === view.muteKey
        onMuteRequested: view.muteKey = slot.modelData.entry.key
        onMuteCancelled: view.muteKey = -1
        onClearRequested: view.clearRow(slot)
        onSnoozeRequested: view.snoozeRow(slot)
      }
    }
  }
}
