import QtQuick
import Quickshell
import qs.Commons
import "../IslandModel.js" as Model

// What the side panel holds, top to bottom: the notifications (with the
// mode switch under their header, and what is playing under that), the
// reminders still to come, the month, and the clock at the foot. The day's
// events give way first when the panel is short, then the month.
Item {
  id: panel

  property var island: null
  readonly property int pad: island.s(14)
  readonly property int gap: island.s(Model.sideGap)
  // In the panel's own unscaled pixels, to ask the model what fits.
  readonly property real unit: Math.max(0.01, island.s(1000) / 1000)

  readonly property string faceName: island.sideClock
  readonly property var faceInfo: Model.clockFaceInfo(faceName)
  readonly property var layout: Model.sideLayout(height / unit, {
    clock: faceInfo.h,
    calendar: island.sideCalendar,
    weeks: month.weeks,
    events: month.dayEvents.length,
    media: island.hasMedia,
    reminders: island.reminders.length
  })

  // A light, modern cut for the big numerals when the system has one.
  readonly property string numerals: {
    var have = Qt.fontFamilies()
    var wanted = ["Inter", "Inter Variable", "Adwaita Sans", "Noto Sans"]
    var i
    for (i = 0; i < wanted.length; i++) if (have.indexOf(wanted[i]) !== -1) return wanted[i]
    return island.textFamily
  }

  SystemClock {
    id: clock
    enabled: panel.visible
    precision: panel.island.sideSeconds && panel.layout.clock ? SystemClock.Seconds : SystemClock.Minutes
  }

  // A place of its own: clicks do not fall through to the windows behind,
  // and the wheel scrolls nothing but the list.
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.AllButtons
    onWheel: function(wheel) { wheel.accepted = true }
  }

  // ---------------------------------------------------------- notifications
  InboxView {
    id: inbox
    width: parent.width
    height: widgets.y - panel.gap + panel.pad
    island: panel.island
    cogRoom: island.s(13 + 26 + 4 + 26 + 6)
    headRoom: modes.height + island.s(8) + (media.visible ? media.height + island.s(8) : 0)
    roomy: true
  }

  // Away to the edge, and the settings.
  IconButton {
    id: close
    x: parent.width - width - island.s(13)
    // In line with the header's own buttons.
    y: panel.pad + Math.round((island.s(Model.inboxHeaderHeight) - height) / 2)
    implicitWidth: island.s(26)
    glyph: "󰞔"
    glyphSize: island.f(14)
    color: island.fg
    fontFamily: island.fontFamily
    opacity: hovered ? 1 : 0.5
    // Away to the screen edge; the pointer on that edge brings it back.
    onClicked: island.tuckSide()

    Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
  }

  IconButton {
    x: close.x - width - island.s(4)
    y: close.y
    implicitWidth: island.s(26)
    glyph: "󰒓"
    glyphSize: island.f(14)
    color: island.fg
    fontFamily: island.fontFamily
    opacity: hovered ? 1 : 0.5
    onClicked: island.openSettings()

    Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
  }

  Segmented {
    id: modes
    x: panel.pad
    y: panel.pad + island.s(Model.inboxHeaderHeight) + island.s(8)
    width: parent.width - panel.pad * 2
    height: island.s(26)
    fill: true
    island: panel.island
    options: [{ label: "Off", value: "" }].concat(Model.modes.map(function(m) {
      return { label: m.glyph + "  " + m.label, value: m.value }
    }))
    value: island.mode
    onPicked: function(value) { island.setMode(value) }
  }

  // What is playing, with its buttons.
  SideMedia {
    id: media
    visible: island.hasMedia
    x: panel.pad
    y: modes.y + modes.height + island.s(8)
    width: parent.width - panel.pad * 2
    island: panel.island
  }

  // ---------------------------------------------------------------- widgets
  Column {
    id: widgets
    x: panel.pad
    y: parent.height - height - panel.pad
    width: parent.width - panel.pad * 2
    spacing: panel.gap

    SideReminders {
      id: reminders
      // Open by its own height, so it grows in and draws back.
      visible: height > 1
      width: parent.width
      height: island.s(Model.sideRemindersHeight(panel.layout.reminders))
      island: panel.island
      list: panel.island.reminders
      rows: panel.layout.reminders

      Behavior on height {
        NumberAnimation { duration: Style.duration(220); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
      }
    }

    SideCalendar {
      id: month
      visible: panel.layout.calendar
      width: parent.width
      height: island.s(Model.sideCalendarHeight(panel.layout, weeks))
      island: panel.island
      now: clock.date
      agenda: panel.layout.agenda
    }

    // The clock. A click moves on to the next face; the dots pick one.
    Rectangle {
      id: clockCard
      visible: panel.layout.clock
      width: parent.width
      height: island.s(panel.faceInfo.h)
      radius: island.innerRadius
      color: Util.alpha(island.fg, clockMouse.containsMouse ? 0.075 : 0.055)
      clip: true

      Behavior on height {
        NumberAnimation { duration: Style.duration(220); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
      }
      Behavior on color { ColorAnimation { duration: Style.duration(140) } }

      MouseArea {
        id: clockMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: island.changeSetting("sideClock", Model.nextClockFace(panel.faceName))
      }

      Component {
        id: modernFace
        ClockModern {
          island: panel.island; now: clock.date
          showSeconds: panel.island.sideSeconds; numerals: panel.numerals
        }
      }
      Component {
        id: analogFace
        ClockAnalog {
          island: panel.island; now: clock.date
          showSeconds: panel.island.sideSeconds; numerals: panel.numerals
        }
      }
      Component {
        id: retroFace
        ClockRetro {
          island: panel.island; now: clock.date
          showSeconds: panel.island.sideSeconds; numerals: panel.numerals
        }
      }
      Component {
        id: flipFace
        ClockFlip {
          island: panel.island; now: clock.date
          showSeconds: panel.island.sideSeconds; numerals: panel.numerals
        }
      }

      Loader {
        id: face
        anchors.fill: parent
        sourceComponent: panel.faceName === "analog" ? analogFace
          : (panel.faceName === "retro" ? retroFace : (panel.faceName === "flip" ? flipFace : modernFace))
        onLoaded: arrive.restart()

        // A new face settles in rather than popping.
        NumberAnimation {
          id: arrive
          target: face
          property: "opacity"
          from: 0; to: 1
          duration: Style.duration(200)
          easing.type: Easing.OutCubic
        }
      }

      // Which face, and the others a click away.
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: island.s(7)
        spacing: island.s(5)
        opacity: clockMouse.containsMouse || dotsHover.hovered ? 1 : 0
        visible: opacity > 0.01

        Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
        HoverHandler { id: dotsHover }

        Repeater {
          model: Model.clockFaces

          Rectangle {
            id: dot
            required property var modelData
            readonly property bool on: modelData.value === panel.faceName
            width: island.s(on ? 14 : 6)
            height: island.s(6)
            radius: height / 2
            color: on ? island.accentColor : Util.alpha(island.fg, dotMouse.containsMouse ? 0.6 : 0.28)

            Behavior on width { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }

            MouseArea {
              id: dotMouse
              anchors.fill: parent
              anchors.margins: -island.s(4)
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: island.changeSetting("sideClock", dot.modelData.value)
            }
          }
        }
      }
    }
  }

  // What a mode means, while the pointer is on it.
  ModeTip {
    island: panel.island
    over: modes.hoverIndex
    x: panel.pad
    y: modes.y + modes.height + island.s(6)
    width: parent.width - panel.pad * 2
  }
}
