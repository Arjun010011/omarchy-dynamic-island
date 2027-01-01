import QtQuick
import QtTest
import "../IslandModel.js" as Model

// Notification-center rules: stacking by app, Do Not Disturb with an end,
// muted apps, how long banners hold, and hidden previews.
Item {
  width: 10
  height: 10

  function entry(app, key, extra) {
    var e = { app: app, key: key, summary: "s" + key, body: "", time: 1000 - key }
    for (var k in (extra || {})) e[k] = extra[k]
    return e
  }

  function kinds(rows) {
    return rows.map(function(r) { return r.kind + ":" + r.app + (r.count ? "x" + r.count : "") })
  }

  TestCase {
    name: "Inbox"

    readonly property var items: [
      entry("Slack", 1), entry("Chromium", 2), entry("Slack", 3), entry("", 4), entry("Slack", 5)
    ]

    function test_ungrouped_is_one_row_each_in_order() {
      var rows = Model.inboxRows(items, false, {})
      compare(rows.length, 5)
      compare(rows.map(function(r) { return r.entry.key }), [1, 2, 3, 4, 5])
      compare(rows.filter(function(r) { return r.kind !== "item" }).length, 0)
    }

    function test_several_from_one_app_stack_under_its_newest() {
      var rows = Model.inboxRows(items, true, {})
      compare(kinds(rows), ["stack:Slackx3", "item:Chromium", "item:Notification"])
      compare(rows[0].entry.key, 1)
    }

    function test_an_opened_stack_lists_them_under_a_heading() {
      var rows = Model.inboxRows(items, true, { Slack: true })
      compare(kinds(rows), ["group:Slackx3", "item:Slack", "item:Slack", "item:Slack", "item:Chromium", "item:Notification"])
      compare(rows.slice(1, 4).map(function(r) { return r.entry.key }), [1, 3, 5])
    }

    function test_an_app_with_one_left_is_no_longer_a_group() {
      var rows = Model.inboxRows([entry("Slack", 1), entry("Mail", 2)], true, { Slack: true })
      compare(kinds(rows), ["item:Slack", "item:Mail"])
    }

    function test_nothing_in_nothing_out() {
      compare(Model.inboxRows([], true, {}).length, 0)
      compare(Model.inboxRows(undefined, true, {}).length, 0)
      compare(Model.inboxRows(null, false, null).length, 0)
    }

    function test_app_names_that_look_like_object_keys() {
      var rows = Model.inboxRows([entry("constructor", 1), entry("constructor", 2), entry("__proto__", 3)], true, {})
      compare(rows.length, 2)
      compare(rows[0].kind, "stack")
      compare(rows[0].count, 2)
      // Nor does such a name count as an opened stack.
      compare(Model.inboxRows([entry("constructor", 1), entry("constructor", 2)], true, {})[0].kind, "stack")
      compare(Model.inboxRows([entry("constructor", 1), entry("constructor", 2)], true, { constructor: true })[0].kind, "group")
    }

    function test_only_real_settings_can_be_set() {
      verify(Model.isSetting("opacity"))
      verify(Model.isSetting("style"))
      verify(!Model.isSetting("constructor"))
      verify(!Model.isSetting("toString"))
      verify(!Model.isSetting("nope"))
      verify(!Model.isSetting(""))
    }

    function test_the_list_is_as_tall_as_its_rows() {
      compare(Model.inboxListHeight([]), 0)
      var one = Model.inboxListHeight(Model.inboxRows([entry("A", 1)], true, {}))
      compare(one, Model.inboxRowHeight)
      var open = Model.inboxListHeight(Model.inboxRows(items, true, { Slack: true }))
      compare(open, Model.inboxGroupHeight + 5 * Model.inboxRowHeight + 5 * Model.inboxRowGap)
    }

    function test_the_inbox_grows_then_scrolls() {
      var empty = Model.inboxSize(0)
      var one = Model.inboxSize(Model.inboxRowHeight)
      var many = Model.inboxSize(5000)
      verify(one.h > empty.h - 1)
      verify(many.h > one.h)
      compare(many.h, Model.inboxSize(Model.inboxListMax).h)
      compare(Model.sizeFor("inbox-expanded", { inboxHeight: 5000 }, null).h, many.h)
      compare(Model.sizeFor("inbox-expanded", {}, null).h, empty.h)
    }
  }

  TestCase {
    name: "DoNotDisturb"

    readonly property double noon: new Date(2026, 11, 16, 12, 0, 0).getTime()

    function test_an_hour() {
      compare(Model.dndUntil("hour", noon), noon + 3600000)
    }

    function test_until_tomorrow_is_eight_the_next_morning() {
      var until = new Date(Model.dndUntil("tomorrow", noon))
      compare(until.getDate(), 17)
      compare(until.getHours(), 8)
      compare(until.getMinutes(), 0)
      // Also late at night, and across a month end.
      var late = new Date(Model.dndUntil("tomorrow", new Date(2026, 11, 31, 23, 59, 0).getTime()))
      compare(late.getFullYear(), 2027)
      compare(late.getMonth(), 0)
      compare(late.getDate(), 1)
      compare(late.getHours(), 8)
    }

    function test_on_and_off_have_no_end() {
      compare(Model.dndUntil("on", noon), 0)
      compare(Model.dndUntil("off", noon), 0)
      compare(Model.dndUntil("nonsense", noon), 0)
    }

    function test_which_choice_is_lit() {
      compare(Model.dndMode(false, 0, ""), "off")
      compare(Model.dndMode(false, noon, "hour"), "off")
      compare(Model.dndMode(true, 0, ""), "on")
      compare(Model.dndMode(true, noon, "hour"), "hour")
      compare(Model.dndMode(true, noon, "tomorrow"), "tomorrow")
      // An end with no name, or a name with no end, is plain "on".
      compare(Model.dndMode(true, noon, ""), "on")
      compare(Model.dndMode(true, 0, "hour"), "on")
    }

    function test_how_long_is_left() {
      compare(Model.untilLabel(0, noon), "until turned back on")
      compare(Model.untilLabel(noon + 60000, noon), "1 min left")
      compare(Model.untilLabel(noon + 59 * 60000, noon), "59 min left")
      compare(Model.untilLabel(noon + 3600000, noon), "1h left")
      compare(Model.untilLabel(noon + 80 * 60000, noon), "1h 20m left")
      // Already over: never zero or negative.
      compare(Model.untilLabel(noon - 5000, noon), "1 min left")
    }
  }

  TestCase {
    name: "Mute"

    readonly property double noon: new Date(2026, 11, 16, 12, 0, 0).getTime()

    function test_how_long() {
      compare(Model.muteUntil("hour", noon), noon + 3600000)
      var today = new Date(Model.muteUntil("today", noon))
      compare(today.getDate(), 17)
      compare(today.getHours(), 0)
      compare(Model.muteUntil("always", noon), 0)
    }

    function test_muted_until_the_time_passes() {
      var muted = { Slack: noon + 1000, Mail: 0 }
      verify(Model.isMuted(muted, "Slack", noon))
      verify(!Model.isMuted(muted, "Slack", noon + 1000))
      verify(!Model.isMuted(muted, "Slack", noon + 5000))
      verify(Model.isMuted(muted, "Mail", noon + 9e12))
    }

    function test_other_apps_are_not_muted() {
      var muted = { Slack: 0 }
      verify(!Model.isMuted(muted, "slack", noon))
      verify(!Model.isMuted(muted, "Signal", noon))
      verify(!Model.isMuted(muted, "", noon))
      verify(!Model.isMuted(muted, undefined, noon))
      verify(!Model.isMuted({}, "Slack", noon))
      verify(!Model.isMuted(null, "Slack", noon))
      // Names every object answers to are not mutes.
      verify(!Model.isMuted(muted, "constructor", noon))
      verify(!Model.isMuted(muted, "toString", noon))
    }

    function test_only_running_mutes_are_kept() {
      var live = Model.activeMutes({ Slack: noon + 1000, Old: noon - 1, Mail: 0, Odd: "x" }, noon)
      compare(Object.keys(live).sort(), ["Mail", "Odd", "Slack"])
      compare(live.Odd, 0)
      compare(Object.keys(Model.activeMutes(null, noon)).length, 0)
    }
  }

  TestCase {
    name: "Banner"

    function test_holds_for_the_setting() {
      compare(Model.bannerDuration({}, 6), 6000)
      compare(Model.bannerDuration({}, 10), 10000)
      compare(Model.bannerDuration({ low: true }, 6), 4000)
    }

    function test_critical_stays() {
      compare(Model.bannerDuration({ critical: true }, 6), 0)
      compare(Model.bannerDuration({ critical: true, timeout: 3000 }, 6), 0)
    }

    function test_a_senders_longer_timeout_wins_up_to_half_a_minute() {
      compare(Model.bannerDuration({ timeout: 12000 }, 6), 12000)
      compare(Model.bannerDuration({ timeout: 2000 }, 6), 6000)
      compare(Model.bannerDuration({ timeout: 90000 }, 6), 30000)
    }

    function test_a_bad_setting_falls_back() {
      compare(Model.bannerDuration({}, undefined), 6000)
      compare(Model.bannerDuration({}, "junk"), 6000)
      compare(Model.bannerDuration({}, 0), 6000)
      compare(Model.bannerDuration({}, -3), 6000)
      compare(Model.bannerDuration({}, 1), 2000)
      compare(Model.bannerDuration({}, 600), 30000)
      compare(Model.bannerDuration(null, 6), 0)
    }

    function test_previews() {
      verify(!Model.previewsHidden("always", false))
      verify(!Model.previewsHidden("always", true))
      verify(!Model.previewsHidden("private", false))
      verify(Model.previewsHidden("private", true))
      verify(Model.previewsHidden("never", false))
      verify(Model.previewsHidden("never", true))
      verify(!Model.previewsHidden("nonsense", true))
      verify(!Model.previewsHidden(undefined, true))
    }
  }

  TestCase {
    name: "Pill"

    readonly property var facts: ({ time: "10:42", date: "Wed 16" })

    function texts(items) { return items.map(function(item) { return item.text }) }

    function test_the_setting_as_a_clean_list() {
      compare(Model.idleShow(["time", "alerts"], "ticker"), ["time", "alerts"])
      compare(Model.idleShow("Time, alerts ,bogus,time", "ticker"), ["time", "alerts"])
      compare(Model.idleShow(undefined, "ticker"), Model.defaultSettings.idleShow)
      compare(Model.idleShow(7, "ticker"), Model.defaultSettings.idleShow)
      compare(Model.idleShow([], "ticker"), ["time"])
      compare(Model.idleShow(["nope"], "ticker"), ["time"])
      // The old "clock" face is the time alone, whatever is picked.
      compare(Model.idleShow(["date", "alerts"], "clock"), ["time"])
    }

    function test_every_choice_is_a_known_one() {
      var values = Model.idleChoices.map(function(c) { return c.value })
      compare(Model.idleShow(values, "ticker"), values)
    }

    function test_picking_and_unpicking() {
      compare(Model.toggleIdleShow(["time"], "alerts", true), ["time", "alerts"])
      compare(Model.toggleIdleShow(["time", "alerts"], "time", false), ["alerts"])
      compare(Model.toggleIdleShow(["time", "alerts"], "alerts", true), ["time", "alerts"])
      // Something always stays picked.
      compare(Model.toggleIdleShow(["time"], "time", false), ["time"])
    }

    function test_counting_what_waits() {
      var n = Model.alertCounts([{ critical: true }, {}, { critical: false }, { critical: "yes" }])
      compare(n.total, 4)
      compare(n.urgent, 1)
      compare(n.normal, 3)
      compare(Model.alertCounts(null).total, 0)
      compare(Model.alertCounts([]).urgent, 0)
    }

    function test_the_default_pill_is_what_it_always_was() {
      var show = Model.defaultSettings.idleShow
      compare(texts(Model.idleItems(show, facts)), ["10:42", "Wed 16"])
      // Snoozed joins while notifications are silenced.
      var quiet = Model.idleItems(show, { time: "10:42", date: "Wed 16", snoozed: true })
      compare(quiet.length, 3)
      compare(quiet[2].key, "status")
      compare(quiet[2].tone, "orange")
    }

    function test_battery_and_events_show_only_when_there_are_any() {
      var all = Model.idleItems(["time", "battery", "event"], {
        time: "10:42", battery: { text: "80%", tone: "green" }, event: "in 20 min", festival: "Solstice"
      })
      compare(all.map(function(item) { return item.key }), ["time", "battery", "event", "festival"])
      compare(Model.idleItems(["time", "battery", "event"], facts).length, 1)
    }

    function test_alerts_count_ordinary_and_time_sensitive_apart() {
      var both = Model.idleItems(["alerts"], { alerts: { total: 4, urgent: 1, normal: 3 } })[0]
      verify(both.text.indexOf("3") !== -1)
      verify(both.tail.indexOf("1") !== -1)
      compare(both.tone, "accent")
      compare(both.tailTone, "urgent")
      var plain = Model.idleItems(["alerts"], { alerts: { total: 2, urgent: 0, normal: 2 } })[0]
      compare(plain.tail, "")
      var urgent = Model.idleItems(["alerts"], { alerts: { total: 2, urgent: 2, normal: 0 } })[0]
      verify(urgent.text.indexOf("2") !== -1)
      compare(urgent.tone, "urgent")
      verify(!urgent.tail)
    }

    function test_a_pick_with_nothing_to_say_steps_aside() {
      // Nothing waiting, not snoozed, no mode: only the time is left.
      compare(texts(Model.idleItems(["time", "alerts", "status", "mode"], facts)), ["10:42"])
      // Unless it is all that was picked.
      var only = Model.idleItems(["status"], facts)
      compare(only.length, 1)
      verify(only[0].text.indexOf("Active") !== -1)
      var none = Model.idleItems(["alerts", "status"], facts)
      compare(none.length, 1)
      compare(none[0].key, "alerts")
      verify(none[0].text.indexOf("0") !== -1)
    }

    function test_status_and_mode() {
      var items = Model.idleItems(["status", "mode"], { snoozed: true, mode: Model.modeInfo("work") })
      compare(items.length, 2)
      verify(items[0].text.indexOf("Snoozed") !== -1)
      verify(items[1].text.indexOf("Work") !== -1)
      compare(items[1].color, Model.modeInfo("work").color)
    }

    function test_nothing_picked_is_still_the_time() {
      compare(texts(Model.idleItems([], facts)), ["10:42"])
      compare(texts(Model.idleItems(null, facts)), ["10:42"])
      compare(Model.idleItems(["time"], null).length, 1)
    }
  }

  TestCase {
    name: "Modes"

    function test_the_three_modes() {
      compare(Model.modes.map(function(m) { return m.value }), ["work", "personal", "play"])
      compare(Model.modeInfo("Work").value, "work")
      compare(Model.modeInfo(" play ").label, "Play")
      compare(Model.modeInfo("off"), null)
      compare(Model.modeInfo(""), null)
      compare(Model.modeInfo(undefined), null)
      compare(Model.modeInfo("constructor"), null)
    }

    function test_each_mode_keeps_its_own_apps_quiet() {
      var saved = Model.setModeMute(null, "play", "Slack", true)
      verify(Model.isModeMuted(saved, "play", "Slack"))
      verify(!Model.isModeMuted(saved, "work", "Slack"))
      verify(!Model.isModeMuted(saved, "", "Slack"))
      verify(!Model.isModeMuted(saved, "play", "Signal"))
      verify(!Model.isModeMuted(saved, "play", ""))
      verify(!Model.isModeMuted(saved, "play", "constructor"))
      verify(!Model.isModeMuted(null, "play", "Slack"))
      saved = Model.setModeMute(saved, "play", "Slack", false)
      verify(!Model.isModeMuted(saved, "play", "Slack"))
    }

    function test_a_saved_file_is_cleaned_up() {
      var clean = Model.modeMutes({ work: { Slack: true, Old: false }, junk: { X: true }, play: "nope" })
      compare(Object.keys(clean).sort(), ["personal", "play", "work"])
      compare(Object.keys(clean.work), ["Slack"])
      compare(Object.keys(clean.play).length, 0)
      compare(Object.keys(Model.modeMutes(null)).length, 3)
      // An unknown mode or an empty name changes nothing.
      compare(Model.setModeMute(clean, "sleep", "Slack", true), clean)
      compare(Model.setModeMute(clean, "work", "", true), clean)
    }

    function test_every_mode_says_what_it_does() {
      for (var i = 0; i < Model.modes.length; i++) {
        var m = Model.modes[i]
        verify(m.about.length > 40, m.value)
        verify(["", "flash", "hold"].indexOf(m.banners) !== -1, m.value)
        verify(["", "private"].indexOf(m.previews) !== -1, m.value)
      }
      verify(Model.noModeAbout.length > 20)
    }

    function test_the_quiet_list_in_words() {
      var saved = Model.setModeMute(Model.setModeMute(null, "work", "Steam", true), "work", "Discord", true)
      compare(Model.modeQuietLine(saved, "work"), "Silenced for Work: Discord, Steam.")
      verify(Model.modeQuietLine(saved, "play").indexOf("No apps are silenced for Play") === 0)
      compare(Model.modeQuietLine(saved, ""), "")
      compare(Model.modeQuietLine(null, "nope"), "")
    }
  }

  // What each mode promises, checked the way an arriving notification is
  // decided: Model.delivery is what Notifications.qml asks.
  TestCase {
    name: "Delivery"

    readonly property var plain: ({ app: "Signal", critical: false })
    readonly property var urgent: ({ app: "Calendar", critical: true })
    readonly property var toast: ({ app: "omarchy-action", critical: false })

    function how(entry, state) {
      var st = { dnd: false, bypassesDnd: false, muted: {}, modeMuted: Model.modeMutes(null), mode: "", banners: "show", now: 1000 }
      for (var k in (state || {})) st[k] = state[k]
      return Model.delivery(entry, st)
    }

    function test_no_mode_follows_the_settings() {
      compare(how(plain), "banner")
      compare(how(plain, { banners: "flash" }), "flash")
      compare(how(urgent, { banners: "flash" }), "banner")
      compare(how(plain, { banners: "nonsense" }), "banner")
    }

    function test_work_turns_banners_into_a_flash() {
      compare(how(plain, { mode: "work" }), "flash")
      compare(how(plain, { mode: "work", banners: "flash" }), "flash")
      // Time-sensitive ones still show.
      compare(how(urgent, { mode: "work" }), "banner")
    }

    function test_work_hides_previews_while_the_screen_is_recorded() {
      compare(Model.previewsSetting("always", "work"), "private")
      verify(Model.previewsHidden(Model.previewsSetting("always", "work"), true))
      verify(!Model.previewsHidden(Model.previewsSetting("always", "work"), false))
      // The other modes leave previews as set, and no mode shows more than
      // the setting does.
      compare(Model.previewsSetting("always", "personal"), "always")
      compare(Model.previewsSetting("always", "play"), "always")
      compare(Model.previewsSetting("always", ""), "always")
      compare(Model.previewsSetting("private", "personal"), "private")
      compare(Model.previewsSetting("never", "work"), "never")
      compare(Model.previewsSetting("never", "personal"), "never")
    }

    function test_personal_changes_nothing_but_its_quiet_list() {
      compare(how(plain, { mode: "personal" }), "banner")
      compare(how(plain, { mode: "personal", banners: "flash" }), "flash")
      compare(how(urgent, { mode: "personal" }), "banner")
      var quiet = Model.setModeMute(null, "personal", "Slack", true)
      compare(how({ app: "Slack" }, { mode: "personal", modeMuted: quiet }), "hold")
      compare(how({ app: "Signal" }, { mode: "personal", modeMuted: quiet }), "banner")
    }

    function test_play_holds_everything_but_the_time_sensitive() {
      compare(how(plain, { mode: "play" }), "hold")
      compare(how(plain, { mode: "play", banners: "flash" }), "hold")
      compare(how(urgent, { mode: "play" }), "banner")
    }

    function test_a_modes_quiet_list_is_only_for_that_mode() {
      var quiet = Model.setModeMute(null, "work", "Steam", true)
      compare(how({ app: "Steam" }, { mode: "work", modeMuted: quiet }), "hold")
      // Even a time-sensitive one: silenced means silenced.
      compare(how({ app: "Steam", critical: true }, { mode: "work", modeMuted: quiet }), "hold")
      compare(how({ app: "Steam" }, { mode: "personal", modeMuted: quiet }), "banner")
      compare(how({ app: "Steam" }, { mode: "", modeMuted: quiet }), "banner")
    }

    function test_do_not_disturb_and_mutes_come_first() {
      compare(how(plain, { dnd: true }), "hold")
      compare(how(urgent, { dnd: true }), "hold")
      compare(how(urgent, { dnd: true, bypassesDnd: true }), "banner")
      compare(how(plain, { muted: { Signal: 0 } }), "hold")
      compare(how(plain, { muted: { Signal: 5000 } }), "hold")
      compare(how(plain, { muted: { Signal: 500 } }), "banner")
      compare(how(plain, { dnd: true, mode: "work" }), "hold")
    }

    function test_omarchys_own_toasts_always_show() {
      compare(how(toast), "banner")
      compare(how(toast, { banners: "flash" }), "banner")
      compare(how(toast, { mode: "work" }), "banner")
      compare(how(toast, { mode: "play" }), "banner")
      compare(how({ app: "notify-send" }, { mode: "play" }), "banner")
    }

    function test_with_the_side_panel_out_arrivals_land_in_its_list() {
      // A flash says so; nothing drops out of the island over your work.
      compare(how(plain, { panel: true }), "flash")
      compare(how(plain, { panel: true, mode: "personal" }), "flash")
      // The quieter answers still win.
      compare(how(plain, { panel: true, mode: "play" }), "hold")
      compare(how(plain, { panel: true, dnd: true }), "hold")
      compare(how(plain, { panel: true, muted: { Signal: 0 } }), "hold")
      // And what always shows still shows.
      compare(how(urgent, { panel: true }), "banner")
      compare(how(toast, { panel: true }), "banner")
      // Anything but true is not "out".
      compare(how(plain, { panel: "yes" }), "banner")
    }

    function test_nothing_to_go_on_is_a_banner() {
      compare(Model.delivery(null, null), "banner")
      compare(Model.delivery({}, {}), "banner")
      compare(how(plain, { mode: "sleep" }), "banner")
    }
  }

  TestCase {
    name: "Snooze"

    function test_an_hour_unless_told_otherwise() {
      compare(Model.snoozeMinutes(60), 60)
      compare(Model.snoozeMinutes("15"), 15)
      compare(Model.snoozeMinutes(0.05), 0.05)
      compare(Model.snoozeMinutes(undefined), 60)
      compare(Model.snoozeMinutes(""), 60)
      compare(Model.snoozeMinutes("soon"), 60)
      compare(Model.snoozeMinutes(0), 60)
      compare(Model.snoozeMinutes(-5), 60)
      // Never longer than a day.
      compare(Model.snoozeMinutes(99999), 1440)
      compare(Model.defaultSettings.snoozeMinutes, 60)
    }

    function test_when_it_is_due_back() {
      compare(Model.snoozeUntil(1000, 60), 1000 + 3600000)
      compare(Model.snoozeUntil(1000, 0.05), 4000)
      compare(Model.snoozeUntil(1000, undefined), 1000 + 3600000)
    }

    function test_the_due_ones_come_back_and_the_rest_wait() {
      var list = [{ id: "a", until: 500 }, { id: "b", until: 2000 }, { id: "c", until: 1000 }]
      var parts = Model.splitSnoozed(list, 1000)
      compare(parts.due.map(function(e) { return e.id }), ["a", "c"])
      compare(parts.waiting.map(function(e) { return e.id }), ["b"])
      // Nothing to go on: it is due, not lost.
      compare(Model.splitSnoozed([{ id: "x" }], 1000).due.length, 1)
      compare(Model.splitSnoozed(null, 1000), { due: [], waiting: [] })
      compare(Model.splitSnoozed([null], 1000), { due: [], waiting: [] })
    }

    function test_the_next_one_due() {
      compare(Model.nextWake([{ until: 5000 }, { until: 2000 }, { until: 9000 }]), 2000)
      compare(Model.nextWake([]), 0)
      compare(Model.nextWake(null), 0)
      compare(Model.nextWake([{}, { until: 700 }]), 700)
    }

    function test_how_soon_to_look_again() {
      // Right on time for one that is close...
      compare(Model.snoozeTick([{ until: 5000 }], 1000), 4000)
      // ...never a long sleep for one that is far off...
      compare(Model.snoozeTick([{ until: 3600000 }], 1000), 20000)
      // ...and not in a spin for one that is overdue.
      compare(Model.snoozeTick([{ until: 500 }], 1000), 500)
      compare(Model.snoozeTick([], 1000), 20000)
    }
  }
}
