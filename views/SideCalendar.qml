import QtQuick
import qs.Commons
import "../IslandModel.js" as Model

// The month in the side panel: today filled, the picked day ringed, a dot
// under days with something on, each day darker the more of its eight
// working hours are booked, and under the grid what the picked day holds
// (when the panel is tall enough to show it). Click an event to open its
// link; the month's name brings you back to today.
Rectangle {
  id: cal

  property var island: null
  property date now: new Date()
  // How many of the day's events there is room for: -1 hides the day.
  property int agenda: -1

  readonly property var source: island.calendar
  readonly property string todayKey: Model.dayKey(now.getTime())
  property int year: now.getFullYear()
  property int monthIndex: now.getMonth()
  property double selected: new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime()

  readonly property int firstWeekday: Qt.locale().firstDayOfWeek % 7
  readonly property int lead: (new Date(year, monthIndex, 1).getDay() - firstWeekday + 7) % 7
  readonly property int weeks: Model.weeksIn(year, monthIndex, firstWeekday)
  readonly property var days: source.month(year, monthIndex)
  readonly property var dayEvents: days[Model.dayKey(selected)] || []
  readonly property bool hasCalendars: source.sources.length > 0
  // How long the picked day's events take, for the line that names it.
  readonly property string dayBooked: Model.bookedText(Model.bookedMs(dayEvents, selected))
  readonly property bool lightSurface: Model.isLightColor(String(island.surface))
  readonly property int pad: island.s(12)
  readonly property real cellW: Math.floor((width - pad * 2) / 7)

  radius: island.innerRadius
  color: Util.alpha(island.fg, 0.055)

  function goToday() {
    var t = new Date()
    year = t.getFullYear()
    monthIndex = t.getMonth()
    selected = new Date(t.getFullYear(), t.getMonth(), t.getDate()).getTime()
  }
  // A new day while the panel sits open: move on with it if it was on today.
  onTodayKeyChanged: goToday()
  onVisibleChanged: if (visible) goToday()

  function shiftMonth(delta) {
    var d = new Date(year, monthIndex + delta, 1)
    year = d.getFullYear()
    monthIndex = d.getMonth()
  }

  function timeText(t) {
    return Qt.formatDateTime(new Date(t), island.clockFormat.indexOf("AP") !== -1 ? "h:mm AP" : "HH:mm")
  }

  // ---------------------------------------------------------------- header
  Item {
    id: header
    x: cal.pad
    y: island.s(8)
    width: parent.width - cal.pad * 2
    height: island.s(26)

    Text {
      id: title
      x: island.s(4)
      anchors.verticalCenter: parent.verticalCenter
      text: Qt.locale().standaloneMonthName(cal.monthIndex) + " " + cal.year
      textFormat: Text.PlainText
      renderType: Text.NativeRendering
      font.family: island.textFamily
      font.pixelSize: island.f(13)
      font.weight: Font.DemiBold
      color: titleMouse.containsMouse ? island.accentColor : island.fg

      Behavior on color { ColorAnimation { duration: Style.duration(120) } }

      MouseArea {
        id: titleMouse
        anchors.fill: parent
        anchors.margins: -island.s(4)
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: cal.goToday()
      }
    }

    Row {
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter

      IconButton {
        implicitWidth: island.s(24)
        glyph: "󰅁"
        glyphSize: island.f(13)
        color: island.fg
        fontFamily: island.fontFamily
        onClicked: cal.shiftMonth(-1)
      }

      IconButton {
        implicitWidth: island.s(24)
        glyph: "󰅂"
        glyphSize: island.f(13)
        color: island.fg
        fontFamily: island.fontFamily
        onClicked: cal.shiftMonth(1)
      }
    }
  }

  Row {
    id: weekdays
    x: cal.pad
    y: header.y + header.height + island.s(2)

    Repeater {
      model: 7

      Text {
        required property int index
        width: cal.cellW
        horizontalAlignment: Text.AlignHCenter
        text: Qt.locale().dayName((cal.firstWeekday + index) % 7, Locale.NarrowFormat)
        textFormat: Text.PlainText
        renderType: Text.NativeRendering
        font.family: island.textFamily
        font.pixelSize: island.f(10)
        color: island.fgDim
      }
    }
  }

  Grid {
    id: grid
    x: cal.pad
    y: weekdays.y + weekdays.height + island.s(3)
    columns: 7

    Repeater {
      model: cal.weeks * 7

      Item {
        id: cell
        required property int index
        readonly property date date: new Date(cal.year, cal.monthIndex, 1 - cal.lead + index)
        readonly property double time: date.getTime()
        readonly property bool inMonth: date.getMonth() === cal.monthIndex
        readonly property bool isToday: Model.dayKey(time) === cal.todayKey
        readonly property bool isSelected: time === cal.selected
        readonly property var events: cal.days[Model.dayKey(time)]
        readonly property bool busy: !!events
        // How much of an eight-hour day is booked: 0 to 1.
        readonly property real load: busy ? Model.dayLoad(events, time) : 0
        width: cal.cellW
        height: island.s(Model.sideWeek)

        // The more of the day is booked, the darker it is.
        Rectangle {
          visible: cell.load > 0 && !cell.isToday
          anchors.centerIn: parent
          width: island.s(23)
          height: width
          radius: Math.min(width / 2, island.innerRadius)
          color: Util.alpha("#000000", Model.loadShade(cell.load, cal.lightSurface))
          opacity: cell.inMonth ? 1 : 0.4
        }

        Rectangle {
          anchors.centerIn: parent
          width: island.s(23)
          height: width
          radius: Math.min(width / 2, island.innerRadius)
          // Today keeps its color, and deepens the same way.
          color: cell.isToday ? Qt.tint(island.accentColor, Util.alpha("#000000", 0.3 * cell.load))
            : (dayMouse.containsMouse ? Util.alpha(island.fg, 0.1) : "transparent")
          border.width: cell.isSelected && !cell.isToday ? Math.max(1, island.s(1.5)) : 0
          border.color: island.accentColor
        }

        Text {
          anchors.centerIn: parent
          text: cell.date.getDate()
          textFormat: Text.PlainText
          renderType: Text.NativeRendering
          font.family: island.fontFamily
          font.pixelSize: island.f(11)
          font.bold: cell.isToday || cell.isSelected
          font.features: { "tnum": 1 }
          color: cell.isToday ? island.surface : island.fg
          opacity: cell.inMonth ? 1 : 0.28
        }

        Rectangle {
          visible: cell.busy
          anchors.horizontalCenter: parent.horizontalCenter
          y: parent.height - height
          width: island.s(3)
          height: width
          radius: width / 2
          color: cell.isToday ? island.fg : island.orangeColor
          opacity: cell.inMonth ? 1 : 0.4
        }

        MouseArea {
          id: dayMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            cal.selected = cell.time
            if (!cell.inMonth) cal.shiftMonth(cell.date < new Date(cal.year, cal.monthIndex, 1) ? -1 : 1)
          }
        }
      }
    }
  }

  // ---------------------------------------------------------- the day
  Item {
    id: day
    visible: cal.agenda >= 0
    x: cal.pad
    y: grid.y + cal.weeks * island.s(Model.sideWeek) + island.s(6)
    width: parent.width - cal.pad * 2

    // More than fit: the last row says how many are left over.
    readonly property bool over: cal.dayEvents.length > cal.agenda
    readonly property var shown: cal.dayEvents.slice(0, over ? Math.max(0, cal.agenda - 1) : cal.agenda)

    Rectangle {
      width: parent.width
      height: 1
      color: Util.alpha(island.fg, 0.08)
    }

    Text {
      id: dayTitle
      x: island.s(4)
      y: island.s(6)
      text: Model.dayKey(cal.selected) === cal.todayKey ? "Today"
        : Qt.locale().toString(new Date(cal.selected), "dddd d")
      textFormat: Text.PlainText
      renderType: Text.NativeRendering
      font.family: island.textFamily
      font.pixelSize: island.f(11)
      font.weight: Font.DemiBold
      color: island.fgDim
    }

    // How much of that day is taken.
    Text {
      visible: cal.dayBooked !== ""
      anchors.right: parent.right
      anchors.rightMargin: island.s(4)
      anchors.baseline: dayTitle.baseline
      text: cal.dayBooked + " booked"
      textFormat: Text.PlainText
      renderType: Text.NativeRendering
      font.family: island.fontFamily
      font.pixelSize: island.f(10)
      font.features: { "tnum": 1 }
      color: Util.alpha(island.fg, 0.45)
    }

    Column {
      y: island.s(Model.sideDayHead)
      width: parent.width
      spacing: island.s(4)

      Repeater {
        model: day.shown

        Rectangle {
          id: eventRow
          required property var modelData
          readonly property bool past: !modelData.allDay && modelData.end < cal.now.getTime()
          width: parent.width
          height: island.s(Model.sideEventRow - 4)
          radius: island.innerRadius * 0.6
          color: Util.alpha(island.fg, eventMouse.containsMouse && modelData.url ? 0.1 : 0.045)
          opacity: past ? 0.5 : 1

          Rectangle {
            x: island.s(6)
            anchors.verticalCenter: parent.verticalCenter
            width: island.s(3)
            height: parent.height - island.s(12)
            radius: width / 2
            color: eventRow.modelData.allDay ? island.orangeColor : island.accentColor
          }

          Text {
            id: when
            x: island.s(16)
            anchors.verticalCenter: parent.verticalCenter
            text: eventRow.modelData.allDay ? "All day" : cal.timeText(eventRow.modelData.start)
            textFormat: Text.PlainText
            renderType: Text.NativeRendering
            font.family: island.fontFamily
            font.pixelSize: island.f(10)
            font.features: { "tnum": 1 }
            color: island.fgDim
          }

          Text {
            anchors.left: when.right
            anchors.leftMargin: island.s(8)
            anchors.right: parent.right
            anchors.rightMargin: island.s(eventRow.modelData.url ? 26 : 8)
            anchors.verticalCenter: parent.verticalCenter
            text: eventRow.modelData.title || "Busy"
            textFormat: Text.PlainText
            renderType: Text.NativeRendering
            elide: Text.ElideRight
            font.family: island.textFamily
            font.pixelSize: island.f(12)
            color: island.fg
          }

          Text {
            visible: !!eventRow.modelData.url
            anchors.right: parent.right
            anchors.rightMargin: island.s(8)
            anchors.verticalCenter: parent.verticalCenter
            text: "󰌹"
            textFormat: Text.PlainText
            font.family: island.fontFamily
            font.pixelSize: island.f(12)
            color: island.accentColor
          }

          MouseArea {
            id: eventMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: eventRow.modelData.url ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (eventRow.modelData.url) island.openLink(eventRow.modelData.url)
          }
        }
      }

      // Nothing on, no calendars yet, or more than fit: one line that
      // opens the full calendar.
      Rectangle {
        id: more
        readonly property string say: !cal.hasCalendars ? "Add a calendar"
          : (day.over ? "+" + (cal.dayEvents.length - day.shown.length) + " more" : "Nothing scheduled")
        readonly property bool link: !cal.hasCalendars || day.over
        visible: day.over || cal.dayEvents.length === 0
        width: parent.width
        height: island.s(Model.sideEventRow - 4)
        radius: island.innerRadius * 0.6
        color: link ? Util.alpha(island.fg, moreMouse.containsMouse ? 0.1 : 0.045) : "transparent"

        Text {
          x: island.s(more.link ? 10 : 4)
          anchors.verticalCenter: parent.verticalCenter
          text: (!cal.hasCalendars ? "󰃭  " : "") + more.say
          textFormat: Text.PlainText
          renderType: Text.NativeRendering
          font.family: more.link && !cal.hasCalendars ? island.fontFamily : island.textFamily
          font.pixelSize: island.f(11)
          color: more.link ? island.fg : island.fgDim
        }

        MouseArea {
          id: moreMouse
          anchors.fill: parent
          enabled: more.link
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: island.openCalendar()
        }
      }
    }
  }
}
