import QtQuick
import QtTest
import "../IslandModel.js" as Model

// How booked a day is: its events' hours against an eight-hour day, and how
// dark that makes the day in the month.
Item {
  width: 10
  height: 10

  readonly property real min: 60000
  readonly property real hour: 3600000
  // A day's midnight, and a time on it.
  readonly property double day: new Date(2026, 11, 16).getTime()
  function at(h, m) { return day + h * hour + (m || 0) * min }
  function ev(from, to, extra) {
    var e = { title: "e", start: from, end: to, allDay: false }
    for (var k in (extra || {})) e[k] = extra[k]
    return e
  }

  TestCase {
    name: "BookedHours"

    function test_a_free_day_books_nothing() {
      compare(Model.bookedMs([], day), 0)
      compare(Model.bookedMs(undefined, day), 0)
      compare(Model.bookedMs(null, day), 0)
      compare(Model.dayLoad([], day), 0)
      compare(Model.dayLoad(undefined, day), 0)
    }

    function test_events_add_up() {
      var events = [ev(at(9), at(10)), ev(at(13), at(14, 30)), ev(at(16), at(16, 15))]
      compare(Model.bookedMs(events, day), 2 * hour + 45 * min)
      fuzzyCompare(Model.dayLoad(events, day), 2.75 / 8, 0.0001)
    }

    function test_half_a_day_is_half() {
      compare(Model.dayLoad([ev(at(9), at(13))], day), 0.5)
      compare(Model.workdayHours, 8)
    }

    function test_two_at_once_are_counted_once() {
      // Double-booked from ten to eleven.
      compare(Model.bookedMs([ev(at(9), at(11)), ev(at(10), at(12))], day), 3 * hour)
      // One inside another adds nothing.
      compare(Model.bookedMs([ev(at(9), at(15)), ev(at(10), at(11))], day), 6 * hour)
      // Back to back is not an overlap.
      compare(Model.bookedMs([ev(at(9), at(10)), ev(at(10), at(11))], day), 2 * hour)
      // The order they come in does not matter.
      compare(Model.bookedMs([ev(at(14), at(15)), ev(at(9), at(11)), ev(at(10), at(12))], day), 4 * hour)
    }

    function test_a_full_day_and_more_is_full() {
      compare(Model.dayLoad([ev(at(9), at(17))], day), 1)
      compare(Model.dayLoad([ev(at(7), at(21))], day), 1)
      // The hours themselves are not capped, only the share.
      compare(Model.bookedMs([ev(at(7), at(21))], day), 14 * hour)
    }

    function test_all_day_events_book_no_hours() {
      var holiday = { title: "Holiday", start: day, end: day + 24 * hour, allDay: true }
      compare(Model.bookedMs([holiday], day), 0)
      compare(Model.bookedMs([holiday, ev(at(9), at(10))], day), hour)
    }

    function test_events_shown_as_free_book_no_hours() {
      compare(Model.bookedMs([ev(at(9), at(12), { free: true })], day), 0)
      compare(Model.bookedMs([ev(at(9), at(12), { free: false })], day), 3 * hour)
    }

    function test_an_event_over_midnight_counts_on_each_day_by_its_part() {
      var late = ev(at(22), at(26))
      compare(Model.bookedMs([late], day), 2 * hour)
      compare(Model.bookedMs([late], day + 24 * hour), 2 * hour)
      // Nothing of it on the day after.
      compare(Model.bookedMs([late], day + 48 * hour), 0)
    }

    function test_nonsense_is_left_out() {
      compare(Model.bookedMs([null, 7, "x", {}, ev(at(11), at(10)), ev(at(9), at(10))], day), hour)
      compare(Model.bookedMs([ev(at(9), at(10))], undefined), 0)
      compare(Model.bookedMs([ev(at(9), at(10))], "tomorrow"), 0)
    }
  }

  TestCase {
    name: "BookedShade"

    function test_a_free_day_is_not_shaded() {
      compare(Model.loadShade(0), 0)
      compare(Model.loadShade(0, true), 0)
      compare(Model.loadShade(-1), 0)
      compare(Model.loadShade(undefined), 0)
      compare(Model.loadShade("busy"), 0)
    }

    function test_the_more_booked_the_darker() {
      var last = 0
      for (var i = 1; i <= 8; i++) {
        var shade = Model.loadShade(i / 8)
        verify(shade > last, i + " hours")
        last = shade
      }
      // Even a quarter of an hour shows.
      verify(Model.loadShade(0.25 / 8) >= 0.07)
      // Two hours are plainly darker than that, and a full day darker by far.
      verify(Model.loadShade(2 / 8) - Model.loadShade(0.25 / 8) > 0.1)
      verify(Model.loadShade(1) - Model.loadShade(2 / 8) > 0.4)
      // Past a full day it is as dark as it gets, and never solid.
      compare(Model.loadShade(3), Model.loadShade(1))
      verify(Model.loadShade(1) < 0.7)
    }

    function test_a_light_body_takes_less() {
      verify(Model.loadShade(1, true) < Model.loadShade(1, false))
      verify(Model.loadShade(0.5, true) < Model.loadShade(0.5))
      verify(Model.loadShade(1, true) <= 0.3)
      verify(Model.loadShade(0.1, true) > 0)
    }

    function test_the_hours_in_words() {
      compare(Model.bookedText(0), "")
      compare(Model.bookedText(undefined), "")
      compare(Model.bookedText(-5 * min), "")
      compare(Model.bookedText(15 * min), "15 min")
      compare(Model.bookedText(hour), "1 hr")
      compare(Model.bookedText(5 * hour + 30 * min), "5 hr 30 min")
      compare(Model.bookedText(14 * hour), "14 hr")
    }
  }

  TestCase {
    name: "BookedFromACalendar"

    function feed(lines) {
      return ["BEGIN:VCALENDAR"].concat(lines).concat(["END:VCALENDAR"]).join("\r\n")
    }
    function month(lines) {
      var from = new Date(2026, 11, 1).getTime()
      var to = new Date(2027, 0, 1).getTime()
      return Model.eventsByDay(Model.parseIcs(feed(lines), from, to, true))
    }

    function test_a_day_read_from_a_feed() {
      var days = month([
        "BEGIN:VEVENT", "SUMMARY:Workshop", "DTSTART:20261216T130000", "DTEND:20261216T170000", "END:VEVENT",
        "BEGIN:VEVENT", "SUMMARY:Standup", "DTSTART:20261216T100000", "DTEND:20261216T101500", "END:VEVENT",
        "BEGIN:VEVENT", "SUMMARY:Holiday", "DTSTART;VALUE=DATE:20261216", "END:VEVENT"
      ])
      var events = days[Model.dayKey(day)]
      compare(events.length, 3)
      compare(Model.bookedMs(events, day), 4 * hour + 15 * min)
      compare(Model.bookedText(Model.bookedMs(events, day)), "4 hr 15 min")
    }

    function test_an_event_marked_free_is_on_the_day_but_books_nothing() {
      var days = month([
        "BEGIN:VEVENT", "SUMMARY:Focus", "DTSTART:20261216T090000", "DTEND:20261216T120000", "TRANSP:TRANSPARENT", "END:VEVENT",
        "BEGIN:VEVENT", "SUMMARY:Review", "DTSTART:20261216T140000", "DTEND:20261216T150000", "TRANSP:OPAQUE", "END:VEVENT"
      ])
      var events = days[Model.dayKey(day)]
      compare(events.length, 2)
      compare(Model.bookedMs(events, day), hour)
    }

    function test_a_repeating_one_marked_free_stays_free() {
      var days = month([
        "BEGIN:VEVENT", "SUMMARY:Gym", "DTSTART:20261214T070000", "DTEND:20261214T080000",
        "RRULE:FREQ=DAILY;COUNT=5", "TRANSP:TRANSPARENT", "END:VEVENT",
        "BEGIN:VEVENT", "SUMMARY:Standup", "DTSTART:20261214T100000", "DTEND:20261214T103000",
        "RRULE:FREQ=DAILY;COUNT=5", "END:VEVENT"
      ])
      compare(Model.bookedMs(days[Model.dayKey(day)], day), 30 * min)
    }

    function test_a_cancelled_one_is_not_there_at_all() {
      var days = month([
        "BEGIN:VEVENT", "SUMMARY:Off", "DTSTART:20261216T090000", "DTEND:20261216T170000", "STATUS:CANCELLED", "END:VEVENT"
      ])
      compare(Model.dayLoad(days[Model.dayKey(day)], day), 0)
    }
  }
}
