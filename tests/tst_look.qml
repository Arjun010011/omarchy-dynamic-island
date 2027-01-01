import QtQuick
import QtTest
import "../IslandModel.js" as Model

// The island's outline, its colors, and where the settings panel sits among
// the views: all decided in IslandModel.js.
Item {
  width: 10
  height: 10

  // Every number in a path, in order.
  function numbers(path) {
    return (String(path).match(/-?\d+(\.\d+)?/g) || []).map(Number)
  }

  // The points of a path, as [x, y] pairs.
  function points(path) {
    var n = numbers(path)
    var out = []
    for (var i = 0; i + 1 < n.length; i += 2) out.push([n[i], n[i + 1]])
    return out
  }

  function bounds(path) {
    var p = points(path)
    var b = { x0: Infinity, x1: -Infinity, y0: Infinity, y1: -Infinity }
    for (var i = 0; i < p.length; i++) {
      b.x0 = Math.min(b.x0, p[i][0]); b.x1 = Math.max(b.x1, p[i][0])
      b.y0 = Math.min(b.y0, p[i][1]); b.y1 = Math.max(b.y1, p[i][1])
    }
    return b
  }

  TestCase {
    name: "Outline"

    function test_a_pill_end_is_a_quarter_circle() {
      var c = Model.smoothCorner(16, 16)
      compare(c.a, 16)
      fuzzyCompare(c.c, 16 * (1 - 0.5523), 0.01)
    }

    function test_a_corner_with_room_starts_further_out() {
      var c = Model.smoothCorner(40, 75)
      verify(c.a > 40)
      verify(c.a <= 75)
      verify(c.c < c.a)
      // Still as far from the corner at its middle as a round one would be.
      var mid = c.a * (1 + 3 * c.c / c.a) / 8 * Math.SQRT2
      fuzzyCompare(mid, 40 * (Math.SQRT2 - 1), 0.05)
    }

    function test_a_corner_never_uses_more_than_its_room() {
      compare(Model.smoothCorner(40, 10).a, 10)
      compare(Model.smoothCorner(0, 10).a, 0)
      compare(Model.smoothCorner(10, 0).a, 0)
    }

    function test_shoulders_follow_the_flare() {
      compare(Model.shoulder(0, 32, 1).h, 0)
      compare(Model.shoulder(0, 32, 1).w, 0)
      var half = Model.shoulder(50, 150, 1)
      var full = Model.shoulder(100, 150, 1)
      verify(half.h > 0)
      verify(full.h > half.h)
      verify(full.w > full.h)
      // Out of range reads as the nearest end.
      compare(Model.shoulder(250, 150, 1).h, full.h)
      compare(Model.shoulder(-5, 150, 1).h, 0)
      compare(Model.shoulder("junk", 150, 1).h, 0)
    }

    function test_a_short_island_gets_shorter_shoulders() {
      var tall = Model.shoulder(100, 150, 1)
      var short_ = Model.shoulder(100, 32, 1)
      verify(short_.h < tall.h)
      verify(short_.h <= 32 * 0.3 + 0.001)
    }

    function test_shoulders_scale_with_the_island() {
      fuzzyCompare(Model.shoulder(60, 300, 2).h, Model.shoulder(60, 150, 1).h * 2, 0.001)
    }

    function test_a_free_notch_hangs_from_the_top_with_both_shoulders() {
      var ear = Model.shoulder(60, 150, 1)
      var o = Model.notchOutline({ x0: 300, x1: 700, h: 150, r: 40, ear: ear })
      var b = bounds(o.fill)
      fuzzyCompare(b.x0, 300 - ear.w, 0.01)
      fuzzyCompare(b.x1, 700 + ear.w, 0.01)
      compare(b.y0, 0)
      compare(b.y1, 150)
      verify(o.fill.indexOf("M ") === 0)
      verify(/ Z$/.test(o.fill))
      // The rim is the same line left open along the top.
      verify(!/Z/.test(o.rim))
      var rim = bounds(o.rim)
      fuzzyCompare(rim.x0, b.x0, 0.01)
      fuzzyCompare(rim.x1, b.x1, 0.01)
    }

    function test_no_flare_is_a_plain_tab() {
      var o = Model.notchOutline({ x0: 300, x1: 700, h: 150, r: 40, ear: Model.shoulder(0, 150, 1) })
      var b = bounds(o.fill)
      compare(b.x0, 300)
      compare(b.x1, 700)
    }

    function test_docked_right_it_lies_on_the_screen_edge() {
      var ear = Model.shoulder(60, 150, 1)
      var o = Model.notchOutline({ x0: 600, x1: 1000, h: 150, r: 40, ear: ear, dockRight: 1 })
      var b = bounds(o.fill)
      // Nothing past the edge, and the sweep runs down it below the body.
      compare(b.x1, 1000)
      fuzzyCompare(b.y1, 150 + ear.h, 0.01)
      // The left side is untouched.
      fuzzyCompare(b.x0, 600 - ear.w, 0.01)
      // The rim stops where the island meets the screen edge.
      var rim = points(o.rim)
      var last = rim[rim.length - 1]
      compare(last[0], 1000)
      fuzzyCompare(last[1], 150 + ear.h, 0.01)
    }

    function test_docked_left_mirrors_docked_right() {
      var ear = Model.shoulder(60, 150, 1)
      var left = bounds(Model.notchOutline({ x0: 0, x1: 400, h: 150, r: 40, ear: ear, dockLeft: 1 }).fill)
      var right = bounds(Model.notchOutline({ x0: 600, x1: 1000, h: 150, r: 40, ear: ear, dockRight: 1 }).fill)
      compare(left.x0, 0)
      fuzzyCompare(left.x1, 1000 - right.x0, 0.01)
      fuzzyCompare(left.y1, right.y1, 0.01)
      var rim = points(Model.notchOutline({ x0: 0, x1: 400, h: 150, r: 40, ear: ear, dockLeft: 1 }).rim)
      compare(rim[0][0], 0)
      fuzzyCompare(rim[0][1], 150 + ear.h, 0.01)
    }

    function test_settling_into_a_corner_passes_through_every_shape_between() {
      var ear = Model.shoulder(60, 150, 1)
      var last = -1
      for (var t = 0; t <= 1.0001; t += 0.1) {
        var b = bounds(Model.notchOutline({ x0: 600, x1: 1000, h: 150, r: 40, ear: ear, dockRight: t }).fill)
        verify(b.y1 >= last - 0.001)
        verify(isFinite(b.x0) && isFinite(b.x1) && isFinite(b.y1))
        last = b.y1
      }
    }

    function test_a_tiny_island_still_draws() {
      var o = Model.notchOutline({ x0: 500, x1: 504, h: 3, r: 16, ear: Model.shoulder(60, 3, 1) })
      var n = numbers(o.fill)
      for (var i = 0; i < n.length; i++) verify(isFinite(n[i]))
      var b = bounds(o.fill)
      verify(b.y1 <= 3.001)
    }

    function test_capsule_stays_inside_its_box() {
      var b = bounds(Model.capsuleOutline(10, 6, 126, 32, 16))
      compare(b.x0, 10)
      compare(b.x1, 136)
      compare(b.y0, 6)
      compare(b.y1, 38)
      compare(Model.capsuleOutline(0, 0, 0, 32, 16), "")
      compare(Model.capsuleOutline(0, 0, 100, 0, 16), "")
    }

    function test_capsule_with_no_radius_is_a_box() {
      var p = points(Model.capsuleOutline(0, 0, 100, 40, 0))
      for (var i = 0; i < p.length; i++) {
        verify(p[i][0] === 0 || p[i][0] === 100)
        verify(p[i][1] === 0 || p[i][1] === 40)
      }
    }

    function test_per_side_margins() {
      // Docked right: flush with the right edge, still clear of the left.
      compare(Model.islandLeft(1000, 200, 1, 12, 0), 800)
      compare(Model.islandLeft(1000, 200, 0, 12, 0), 12)
      // One margin still means both sides.
      compare(Model.islandLeft(1000, 200, 1, 12), 788)
    }
  }

  TestCase {
    name: "Corners"

    function test_the_dial_runs_from_crisp_to_a_full_pill() {
      compare(Model.cornerRadius(16, 32, 100), 16)
      compare(Model.cornerRadius(40, 150, 100), 40)
      compare(Model.cornerRadius(40, 150, 0), Model.crispRadius)
      verify(Model.cornerRadius(40, 150, 50) > Model.crispRadius)
      verify(Model.cornerRadius(40, 150, 50) < 40)
    }

    function test_the_default_is_rounded_not_a_blob() {
      // An opened panel: clearly rounded, well short of its roundest.
      var r = Model.cornerRadius(40, 150, Model.defaultSettings.corners)
      verify(r >= 16 && r <= 26, "got " + r)
      // The resting pill is no longer a capsule.
      verify(Model.cornerRadius(16, 32, Model.defaultSettings.corners) < 14)
    }

    function test_never_rounder_than_the_body_allows() {
      compare(Model.cornerRadius(40, 20, 100), 10)
      compare(Model.cornerRadius(4, 8, 50), 4)
      compare(Model.cornerRadius(0, 32, 50), 0)
    }

    function test_a_bad_setting_is_the_default() {
      compare(Model.cornerRadius(40, 150, "junk"), Model.cornerRadius(40, 150, 50))
      compare(Model.cornerRadius(40, 150, undefined), Model.cornerRadius(40, 150, 50))
      compare(Model.cornerRadius(40, 150, 900), 40)
      compare(Model.cornerRadius(40, 150, -3), Model.crispRadius)
    }
  }

  TestCase {
    name: "Thickness"

    readonly property var pill: ({ w: 126, h: 32, r: 16 })

    function test_regular_is_untouched() {
      compare(Model.restingSize(pill, "idle", "regular", false), pill)
      compare(Model.restingSize(pill, "idle", undefined, false), pill)
      compare(Model.restingSize(pill, "idle", "constructor", false), pill)
      verify(!Model.isSlim("idle", "regular", false))
    }

    function test_thin_is_a_line_until_the_pointer_is_near() {
      var line = Model.restingSize(pill, "idle", "thin", false)
      compare(line.h, 8)
      compare(line.r, 4)
      verify(line.w <= pill.w)
      compare(Model.restingSize(pill, "idle", "hairline", false).h, 4)
      compare(Model.restingSize(pill, "idle", "thin", true), pill)
    }

    function test_whatever_is_going_on_rests_as_a_line() {
      var wide = { w: 300, h: 32, r: 16 }
      compare(Model.restingSize(wide, "media", "thin", false).w, Model.thinWidth)
      verify(Model.isSlim("timer", "thin", false))
      verify(Model.isSlim("inbox", "hairline", false))
      verify(Model.isSlim("recording", "thin", false))
    }

    function test_banners_and_opened_views_are_never_thin() {
      var banner = { w: 404, h: 78, r: 34 }
      compare(Model.restingSize(banner, "notification", "thin", false), banner)
      verify(!Model.isSlim("notification", "thin", false))
      verify(!Model.isSlim("hud-progress", "thin", false))
      verify(!Model.isSlim("settings", "thin", false))
      verify(!Model.isSlim("idle-expanded", "thin", false))
      verify(!Model.isSlim("hidden", "thin", false))
    }
  }

  TestCase {
    name: "Width"

    readonly property var pill: ({ w: 126, h: 32, r: 16 })
    readonly property var hover: ({ w: 138, h: 34, r: 17 })

    function test_the_setting_is_kept_in_range() {
      compare(Model.restWidth(200), 200)
      compare(Model.restWidth("180"), 180)
      compare(Model.restWidth(199.6), 200)
      compare(Model.restWidth(5), Model.collapsedWidthRange.min)
      compare(Model.restWidth(9000), Model.collapsedWidthRange.max)
      compare(Model.restWidth(undefined), 126)
      compare(Model.restWidth(null), 126)
      compare(Model.restWidth(""), 126)
      compare(Model.restWidth("wide"), 126)
      compare(Model.restWidth(true), 126)
      compare(Model.defaultSettings.collapsedWidth, 126)
    }

    function test_the_pill_is_as_wide_as_it_is_set() {
      compare(Model.collapsedSize(pill, "idle", 220, 0).w, 220)
      compare(Model.collapsedSize(pill, "idle", 60, 0).w, 60)
      compare(Model.collapsedSize(pill, "idle", 220, 0).h, 32)
      // Hovered it is a little wider still.
      compare(Model.collapsedSize(hover, "idle-hover", 220, 0).w, 232)
    }

    function test_the_default_is_what_it_always_was() {
      compare(Model.collapsedSize(pill, "idle", 126, 0).w, 126)
      compare(Model.collapsedSize(hover, "idle-hover", 126, 0).w, 138)
      // Short text leaves it alone; long text widens it, 22 a side.
      compare(Model.collapsedSize(pill, "idle", 126, 40).w, 126)
      compare(Model.collapsedSize(pill, "idle", 126, 130).w, 174)
      compare(Model.collapsedSize(pill, "idle", 126, 900).w, 260)
    }

    function test_never_narrower_than_what_it_shows() {
      var w = Model.collapsedSize(pill, "idle", 40, 50).w
      verify(w >= 50 + 20, "got " + w)
      verify(w < 50 + 44)
      // Nothing to show (the lens, or plain): exactly as set.
      compare(Model.collapsedSize(pill, "idle", 40, 0).w, 40)
    }

    function test_an_activity_is_never_narrower_than_the_pill() {
      var media = { w: 300, h: 32, r: 16 }
      compare(Model.collapsedSize(media, "media", 126, 0).w, 300)
      compare(Model.collapsedSize(media, "media", 360, 0).w, 360)
      compare(Model.collapsedSize(media, "media", 60, 0).w, 300)
    }

    function test_banners_and_opened_views_keep_their_width() {
      var banner = { w: 404, h: 78, r: 34 }
      compare(Model.collapsedSize(banner, "notification", 60, 0), banner)
      compare(Model.collapsedSize(banner, "settings", 400, 0), banner)
      compare(Model.collapsedSize({ w: 0, h: 32, r: 16 }, "hidden", 200, 0).w, 0)
    }

    function test_around_a_camera_cutout_the_cutout_decides() {
      var cut = { w: 200, h: 38, r: 10 }
      compare(Model.collapsedSize(cut, "idle", 0, 0).w, 200)
      compare(Model.collapsedSize({ w: 212, h: 38, r: 10 }, "idle-hover", 0, 0).w, 212)
      compare(Model.collapsedSize(cut, "media", 0, 0), cut)
    }

    function test_a_thin_island_is_a_line_of_that_width() {
      compare(Model.restingSize(pill, "idle", "thin", false, 220).w, 126)
      compare(Model.restingSize({ w: 220, h: 32, r: 16 }, "idle", "thin", false, 220).w, 220)
      compare(Model.restingSize({ w: 300, h: 32, r: 16 }, "media", "thin", false, 80).w, 80)
      compare(Model.restingSize({ w: 300, h: 32, r: 16 }, "media", "hairline", false, 80).h, 4)
      // Near the pointer it is the full view again.
      compare(Model.restingSize({ w: 300, h: 32, r: 16 }, "media", "thin", true, 80).w, 300)
    }
  }

  TestCase {
    name: "Liquid"

    function test_the_lean_follows_the_lag_and_is_kept_small() {
      compare(Model.leanFor(100, 100, 8), 0)
      verify(Model.leanFor(90, 100, 8) < 0)
      verify(Model.leanFor(110, 100, 8) > 0)
      compare(Model.leanFor(0, 500, 8), -8)
      compare(Model.leanFor(900, 500, 8), 8)
      compare(Model.leanFor(NaN, 500, 8), 0)
      compare(Model.leanFor(90, 100, 0), 0)
    }

    function test_a_hanging_body_leans_from_the_edge_it_hangs_on() {
      var ear = Model.shoulder(60, 150, 1)
      var still = bounds(Model.notchOutline({ x0: 300, x1: 700, h: 150, r: 20, ear: ear }).fill)
      var leaning = points(Model.notchOutline({ x0: 300, x1: 700, h: 150, r: 20, ear: ear, lean: 10 }).fill)
      for (var i = 0; i < leaning.length; i++) {
        // The top edge has not moved; the lip has, by the whole lean.
        if (leaning[i][1] === 0) verify(leaning[i][0] >= still.x0 - 0.01 && leaning[i][0] <= still.x1 + 0.01)
        if (leaning[i][1] === 150) verify(leaning[i][0] >= 300 + 10 - 0.01)
      }
      compare(bounds(Model.notchOutline({ x0: 300, x1: 700, h: 150, r: 20, ear: ear, lean: 10 }).fill).y1, 150)
    }

    function test_a_floating_body_leans_about_its_middle() {
      var b = bounds(Model.capsuleShape(100, 6, 126, 32, 11, { lean: 8 }).fill)
      fuzzyCompare(b.x0, 100 - 4, 1.5)
      fuzzyCompare(b.x1, 226 + 4, 1.5)
      compare(b.y0, 6)
      compare(b.y1, 38)
    }

    function test_no_lean_against_a_screen_edge() {
      var ear = Model.shoulder(60, 150, 1)
      compare(Model.notchOutline({ x0: 600, x1: 1000, h: 150, r: 20, ear: ear, dockRight: 1, lean: 10 }).fill,
              Model.notchOutline({ x0: 600, x1: 1000, h: 150, r: 20, ear: ear, dockRight: 1 }).fill)
      compare(Model.capsuleShape(874, 6, 126, 32, 11, { dockRight: 1, lean: 10, sweep: ear }).fill,
              Model.capsuleShape(874, 6, 126, 32, 11, { dockRight: 1, sweep: ear }).fill)
    }

    function test_a_lean_never_tears_a_narrow_body() {
      var b = bounds(Model.capsuleShape(100, 0, 20, 8, 4, { lean: 500 }).fill)
      verify(b.x1 - b.x0 < 30)
    }
  }

  TestCase {
    name: "Corner"

    readonly property var sweep: ({ w: 12, h: 9 })

    function test_a_floating_island_grows_out_of_the_screen_edge() {
      var o = Model.capsuleShape(874, 6, 126, 32, 11, { dockRight: 1, sweep: sweep, rise: 6 })
      var b = bounds(o.fill)
      compare(b.x1, 1000)
      compare(b.x0, 874)
      // It sweeps into the edge above (as far as the gap allows) and below.
      compare(b.y0, 0)
      compare(b.y1, 38 + 9)
      // The rim starts and ends on the screen edge and is not closed.
      verify(!/Z/.test(o.rim))
      var rim = points(o.rim)
      compare(rim[0][0], 1000)
      compare(rim[rim.length - 1][0], 1000)
    }

    function test_left_mirrors_right() {
      var left = bounds(Model.capsuleShape(0, 6, 126, 32, 11, { dockLeft: 1, sweep: sweep, rise: 6 }).fill)
      compare(left.x0, 0)
      compare(left.x1, 126)
      compare(left.y0, 0)
      compare(left.y1, 47)
    }

    function test_free_it_is_the_plain_capsule() {
      compare(Model.capsuleShape(10, 6, 126, 32, 16, { sweep: sweep }).fill, Model.capsuleOutline(10, 6, 126, 32, 16))
      compare(Model.capsuleShape(10, 6, 126, 32, 16, null).rim, Model.capsuleOutline(10, 6, 126, 32, 16))
      compare(Model.capsuleShape(10, 6, 0, 32, 16, null).fill, "")
    }

    function test_settling_passes_through_every_shape_between() {
      var last = 0
      for (var t = 0; t <= 1.0001; t += 0.1) {
        var b = bounds(Model.capsuleShape(874, 6, 126, 32, 11, { dockRight: t, sweep: sweep, rise: 6 }).fill)
        verify(isFinite(b.x0) && isFinite(b.y0) && isFinite(b.y1))
        verify(b.y1 >= last - 0.001)
        last = b.y1
      }
    }
  }

  TestCase {
    name: "Color"

    function test_picked_colors() {
      compare(Model.pickedColor("#0A84FF"), "#0a84ff")
      compare(Model.pickedColor("#abc"), "#aabbcc")
      compare(Model.pickedColor(" #1c1c1e "), "#1c1c1e")
    }

    function test_anything_else_follows_the_theme() {
      compare(Model.pickedColor("theme"), "")
      compare(Model.pickedColor("black"), "")
      compare(Model.pickedColor("#12345"), "")
      compare(Model.pickedColor("red"), "")
      compare(Model.pickedColor("#gggggg"), "")
      compare(Model.pickedColor(undefined), "")
      compare(Model.pickedColor(null), "")
      compare(Model.pickedColor(7), "")
    }

    function test_light_bodies_get_dark_text() {
      verify(Model.isLightColor("#f2f2f7"))
      verify(Model.isLightColor("#ffd60a"))
      verify(!Model.isLightColor("#0f172a"))
      verify(!Model.isLightColor("#000000"))
      verify(!Model.isLightColor("theme"))
    }

    function test_every_swatch_is_a_usable_value() {
      var all = Model.bodySwatches.concat(Model.accentSwatches)
      for (var i = 0; i < all.length; i++) {
        var v = all[i].value
        verify(v === "theme" || v === "black" || Model.pickedColor(v) === v, all[i].name)
      }
    }

    function test_opacity_never_goes_clear() {
      compare(Model.bodyAlpha(100), 1)
      compare(Model.bodyAlpha(64), 0.64)
      compare(Model.bodyAlpha(0), 0.3)
      compare(Model.bodyAlpha(-20), 0.3)
      compare(Model.bodyAlpha(400), 1)
      compare(Model.bodyAlpha("80"), 0.8)
      compare(Model.bodyAlpha("junk"), 1)
      compare(Model.bodyAlpha(undefined), 1)
    }

    function test_nearest() {
      compare(Model.nearest([0.85, 1, 1.15, 1.3], 1), 1)
      compare(Model.nearest([0.85, 1, 1.15, 1.3], 1.2), 1.15)
      compare(Model.nearest([0.85, 1, 1.15, 1.3], 2), 1.3)
      compare(Model.nearest([0.85, 1, 1.15, 1.3], 0.1), 0.85)
    }
  }

  TestCase {
    name: "SettingsView"

    function test_the_panel_wins_while_the_island_is_open() {
      compare(Model.viewFor({ userExpanded: true, settingsOpen: true }), "settings")
      compare(Model.viewFor({ userExpanded: true, settingsOpen: true, inboxOpen: true }), "settings")
      compare(Model.viewFor({ userExpanded: true, settingsOpen: true, recording: true }), "settings")
    }

    function test_never_on_a_closed_island() {
      compare(Model.viewFor({ userExpanded: false, settingsOpen: true }), "idle")
      compare(Model.viewFor({ userExpanded: false, settingsOpen: true, notification: true }), "notification")
    }

    function test_the_panel_is_as_tall_as_its_page() {
      compare(Model.sizeFor("settings", { settingsHeight: 280 }, null).h, 280)
      compare(Model.sizeFor("settings", { settingsHeight: 9000 }, null).h, Model.settingsSize(346).h)
      compare(Model.sizeFor("settings", { settingsHeight: 10 }, null).h, 200)
      compare(Model.sizeFor("settings", {}, null).h, Model.sizes["settings"].h)
    }

    function test_it_has_a_size_and_the_cog() {
      var size = Model.sizeFor("settings", {}, null)
      verify(size.w > 400)
      verify(size.h > 250)
      verify(Model.cogViews.indexOf("settings") !== -1)
      verify(Model.cogViews.indexOf("idle-expanded") !== -1)
      verify(Model.cogViews.indexOf("inbox-expanded") !== -1)
      // Stop keeps its corner.
      compare(Model.cogViews.indexOf("recording-expanded"), -1)
      // Never on the resting pill or a banner.
      compare(Model.cogViews.indexOf("idle"), -1)
      compare(Model.cogViews.indexOf("notification"), -1)
    }

    function test_new_settings_have_defaults() {
      var d = Model.defaultSettings
      compare(d.flare, 60)
      compare(d.opacity, 100)
      compare(d.blur, true)
      compare(d.shadow, true)
      compare(d.accent, "theme")
      compare(d.bannerSeconds, 6)
      compare(d.previews, "always")
      compare(d.groupNotifications, true)
      compare(d.notificationSound, false)
      compare(d.thickness, "regular")
      compare(d.liquid, true)
      compare(d.banners, "show")
      compare(d.idleShow, ["time", "date", "battery", "event", "status"])
      // And only missing ones are ever filled in.
      var missing = Model.missingSettings({ opacity: 80, flare: 0, blur: false })
      compare(missing.indexOf("opacity"), -1)
      compare(missing.indexOf("flare"), -1)
      compare(missing.indexOf("blur"), -1)
      verify(missing.indexOf("accent") !== -1)
    }
  }

  TestCase {
    name: "SidePanel"

    function test_width_stays_in_range() {
      compare(Model.sideWidth(360), 360)
      compare(Model.sideWidth("420"), 420)
      compare(Model.sideWidth(10), Model.sideWidthRange.min)
      compare(Model.sideWidth(5000), Model.sideWidthRange.max)
      compare(Model.sideWidth(undefined), 360)
      compare(Model.sideWidth(""), 360)
      compare(Model.sideWidth("wide"), 360)
      compare(Model.sideWidth(null), 360)
    }

    function test_clock_faces() {
      compare(Model.clockFaces.map(function(f) { return f.value }), ["modern", "analog", "retro", "flip"])
      compare(Model.clockFace("retro"), "retro")
      compare(Model.clockFace("sundial"), "modern")
      compare(Model.clockFace(undefined), "modern")
      compare(Model.clockFace("constructor"), "modern")
      // Clicking the clock goes round all of them and back.
      compare(Model.nextClockFace("modern"), "analog")
      compare(Model.nextClockFace("analog"), "retro")
      compare(Model.nextClockFace("retro"), "flip")
      compare(Model.nextClockFace("flip"), "modern")
      compare(Model.nextClockFace("sundial"), "analog")
      // Every face says how tall it stands.
      for (var i = 0; i < Model.clockFaces.length; i++) verify(Model.clockFaces[i].h > 60)
    }

    function test_hands() {
      compare(Model.clockHands(0, 0, 0), { hour: 0, minute: 0, second: 0 })
      compare(Model.clockHands(3, 0, 0), { hour: 90, minute: 0, second: 0 })
      compare(Model.clockHands(15, 0, 0).hour, 90)
      compare(Model.clockHands(6, 30, 0), { hour: 195, minute: 180, second: 0 })
      // The minute hand creeps with the seconds, the hour hand with both.
      compare(Model.clockHands(0, 0, 30).minute, 3)
      compare(Model.clockHands(0, 0, 30).second, 180)
      fuzzyCompare(Model.clockHands(1, 30, 30).hour, 45.25, 0.0001)
      compare(Model.clockHands("x", null, undefined), { hour: 0, minute: 0, second: 0 })
    }

    function test_time_in_pieces() {
      var pm = Model.clockParts(13, 5, 9, true)
      compare(pm.hour, "1"); compare(pm.hour2, " 1"); compare(pm.minute, "05")
      compare(pm.second, "09"); compare(pm.suffix, "PM")
      compare(Model.clockParts(0, 0, 0, true).hour, "12")
      compare(Model.clockParts(0, 0, 0, true).suffix, "AM")
      compare(Model.clockParts(12, 0, 0, true).hour, "12")
      compare(Model.clockParts(12, 0, 0, true).suffix, "PM")
      compare(Model.clockParts(23, 59, 59, true).hour2, "11")
      var day = Model.clockParts(7, 5, 9, false)
      compare(day.hour, "7"); compare(day.hour2, "07"); compare(day.suffix, "")
      compare(Model.clockParts(0, 0, 0, false).hour2, "00")
      // Nonsense is held inside a day.
      compare(Model.clockParts(99, 99, 99, false).hour2, "23")
      compare(Model.clockParts(-4, -1, -1, false).minute, "00")
    }

    function test_weeks_in_a_month() {
      // December 2026 starts on a Tuesday.
      compare(Model.weeksIn(2026, 11, 0), 5)
      compare(Model.weeksIn(2026, 11, 1), 5)
      // February 2026 starts on a Sunday: four weeks exactly, Sunday first.
      compare(Model.weeksIn(2026, 1, 0), 4)
      compare(Model.weeksIn(2026, 1, 1), 5)
      // May 2027 starts on a Saturday: six weeks, either way.
      compare(Model.weeksIn(2027, 4, 0), 6)
      compare(Model.weeksIn(2027, 4, 1), 6)
    }

    function test_a_tall_panel_shows_everything() {
      var l = Model.sideLayout(1300, { clock: 96, weeks: 5, events: 2 })
      compare(l.clock, true)
      compare(l.calendar, true)
      compare(l.agenda, 2)
      compare(Model.sideCalendarHeight(l, 5), Model.sideMonthBase + 5 * Model.sideWeek + Model.sideDayHead + 2 * Model.sideEventRow)
    }

    function test_the_day_never_shows_more_than_a_few_events() {
      compare(Model.sideLayout(2000, { clock: 96, weeks: 5, events: 12 }).agenda, Model.sideEventsMax)
      // An empty day still gets a line ("Nothing scheduled").
      compare(Model.sideLayout(2000, { clock: 96, weeks: 5, events: 0 }).agenda, 1)
    }

    function test_a_shorter_panel_gives_up_the_day_then_the_month_then_the_clock() {
      var clock = 96
      var month = Model.sideMonthBase + 5 * Model.sideWeek + Model.sideGap
      var base = Model.sideHead + Model.sideListMin + clock + Model.sideGap
      // Room for the month and one event exactly.
      var one = Model.sideLayout(base + month + Model.sideDayHead + Model.sideEventRow, { clock: clock, weeks: 5, events: 3 })
      compare(one.calendar, true); compare(one.agenda, 1)
      // A little less: the month alone.
      var none = Model.sideLayout(base + month + Model.sideDayHead + Model.sideEventRow - 1, { clock: clock, weeks: 5, events: 3 })
      compare(none.calendar, true); compare(none.agenda, -1)
      compare(Model.sideCalendarHeight(none, 5), Model.sideMonthBase + 5 * Model.sideWeek)
      // Less still: the clock alone.
      var bare = Model.sideLayout(base + month - 1, { clock: clock, weeks: 5, events: 3 })
      compare(bare.clock, true); compare(bare.calendar, false)
      compare(Model.sideCalendarHeight(bare, 5), 0)
      // And then only the notifications, which always keep their room.
      var list = Model.sideLayout(base - 1, { clock: clock, weeks: 5, events: 3 })
      compare(list.clock, false); compare(list.calendar, false)
    }

    function test_the_month_can_be_switched_off() {
      var l = Model.sideLayout(1300, { clock: 96, calendar: false, weeks: 5, events: 2 })
      compare(l.clock, true)
      compare(l.calendar, false)
      compare(l.agenda, -1)
    }

    function test_a_longer_month_needs_more_room() {
      var h = Model.sideHead + Model.sideListMin + 96 + Model.sideGap + Model.sideMonthBase + 5 * Model.sideWeek + Model.sideGap
      compare(Model.sideLayout(h, { clock: 96, weeks: 5 }).calendar, true)
      compare(Model.sideLayout(h, { clock: 96, weeks: 6 }).calendar, false)
    }

    function test_nonsense_gets_nothing() {
      var l = Model.sideLayout(undefined, null)
      compare(l.clock, false); compare(l.calendar, false); compare(l.agenda, -1)
      compare(Model.sideCalendarHeight(null, 5), 0)
    }

    function test_the_way_out_is_offered_beside_the_cog() {
      verify(Model.dockViews.length > 0)
      for (var i = 0; i < Model.dockViews.length; i++)
        verify(Model.cogViews.indexOf(Model.dockViews[i]) !== -1, Model.dockViews[i])
      // The settings have the whole top row to themselves.
      compare(Model.dockViews.indexOf("settings"), -1)
      compare(Model.dockViews.indexOf("idle"), -1)
    }

    function test_its_settings_have_defaults() {
      var d = Model.defaultSettings
      compare(d.sideOpen, false)
      compare(d.sideTucked, false)
      compare(d.sideEdge, true)
      compare(d.sideWidth, 360)
      // Out, it takes its room like a window.
      compare(d.sidePush, true)
      compare(d.sideGame, true)
      compare(d.sideClock, "modern")
      compare(d.sideSeconds, true)
      compare(d.sideCalendar, true)
      verify(Model.isSetting("sideClock"))
      verify(Model.isSetting("sideOpen"))
    }
  }

  TestCase {
    name: "Segments"

    function test_digits() {
      compare(Model.segments("8"), "abcdefg")
      compare(Model.segments("1"), "bc")
      compare(Model.segments(7), "abc")
      compare(Model.segments("0").indexOf("g"), -1)
      compare(Model.segments(" "), "")
      compare(Model.segments("x"), "")
      compare(Model.segments("constructor"), "")
      compare(Model.segments(undefined), "")
    }

    function test_one_shape_per_lit_segment() {
      function shapes(lit) {
        var p = Model.segmentPath(lit, 20, 36, 4, 0.5, 0)
        return p === "" ? 0 : p.split("Z").length - 1
      }
      compare(shapes("abcdefg"), 7)
      compare(shapes(Model.segments("1")), 2)
      compare(shapes(Model.segments("4")), 4)
      compare(shapes(""), 0)
      compare(shapes("xyz"), 0)
    }

    function test_segments_stay_in_the_box() {
      var nums = Model.segmentPath("abcdefg", 20, 36, 4, 0.5, 0).match(/-?[0-9.]+ -?[0-9.]+/g)
      verify(nums.length >= 42)
      for (var i = 0; i < nums.length; i++) {
        var xy = nums[i].split(" ")
        verify(Number(xy[0]) >= 0 && Number(xy[0]) <= 20, nums[i])
        verify(Number(xy[1]) >= 0 && Number(xy[1]) <= 36, nums[i])
      }
    }

    function test_a_slant_leans_the_top_to_the_right() {
      var straight = Model.segmentPath("a", 20, 36, 4, 0.5, 0)
      var leaning = Model.segmentPath("a", 20, 36, 4, 0.5, 0.1)
      var x0 = Number(straight.split(" ")[1]), x1 = Number(leaning.split(" ")[1])
      verify(x1 > x0)
      // The bottom goes the other way, about the middle.
      var low0 = Number(Model.segmentPath("d", 20, 36, 4, 0.5, 0).split(" ")[1])
      var low1 = Number(Model.segmentPath("d", 20, 36, 4, 0.5, 0.1).split(" ")[1])
      verify(low1 < low0)
    }
  }

  TestCase {
    name: "InnerCorners"

    function test_the_default_keeps_the_card_as_drawn() {
      compare(Model.innerRadius(11, 50), 11)
      compare(Model.innerRadius(18, 50), 18)
    }

    function test_cards_follow_the_dial() {
      verify(Model.innerRadius(11, 5) < 4)
      verify(Model.innerRadius(11, 5) > 0)
      verify(Model.innerRadius(11, 100) > 11)
      verify(Model.innerRadius(11, 25) < Model.innerRadius(11, 50))
      // Nothing to go on: the default.
      compare(Model.innerRadius(11, undefined), 11)
      compare(Model.innerRadius(11, "round"), 11)
      compare(Model.innerRadius(undefined, 50), 0)
    }
  }

  TestCase {
    name: "SideStates"

    function to(open, tucked, action) { return Model.sideNext(open, tucked, action).state }

    function test_three_states() {
      compare(Model.sideState(false, false), "off")
      compare(Model.sideState(true, false), "out")
      compare(Model.sideState(true, true), "tucked")
      // Not docked is off, whatever else is left over.
      compare(Model.sideState(false, true), "off")
      compare(Model.sideState(undefined, undefined), "off")
      compare(Model.sideState("yes", false), "off")
    }

    function test_the_arrow_tucks_it_away() {
      compare(to(true, false, "hide"), "tucked")
      compare(to(true, false, "tuck"), "tucked")
      // Nothing to hide when it is not out.
      compare(to(true, true, "hide"), "tucked")
      compare(to(false, false, "hide"), "off")
    }

    function test_the_edge_brings_it_back() {
      compare(to(true, true, "show"), "out")
      compare(to(true, true, "open"), "out")
      compare(to(false, false, "open"), "out")
      compare(to(true, false, "open"), "out")
    }

    function test_a_key_goes_between_out_and_tucked() {
      compare(to(true, false, "toggle"), "tucked")
      compare(to(true, true, "toggle"), "out")
      compare(to(false, false, "toggle"), "out")
    }

    function test_the_button_in_the_island_docks_and_undocks() {
      compare(to(false, false, "dock"), "out")
      compare(to(true, false, "dock"), "off")
      // Tucked away, it is brought out rather than undocked unseen.
      compare(to(true, true, "dock"), "out")
    }

    function test_close_undocks_from_anywhere() {
      compare(to(true, false, "close"), "off")
      compare(to(true, true, "close"), "off")
      compare(to(false, false, "close"), "off")
      // Off is not left tucked for the next time.
      compare(Model.sideNext(true, true, "close").tucked, false)
      compare(Model.sideNext(true, true, "close").open, false)
    }

    function test_nonsense_changes_nothing() {
      compare(to(true, false, "sideways"), "out")
      compare(to(true, true, undefined), "tucked")
      compare(to(false, false, ""), "off")
    }

    function test_every_command_is_an_action() {
      for (var i = 0; i < Model.sideActions.length; i++) {
        var next = Model.sideNext(true, false, Model.sideActions[i])
        verify(["off", "out", "tucked"].indexOf(next.state) !== -1, Model.sideActions[i])
      }
      verify(Model.sideActions.indexOf("hide") !== -1)
      verify(Model.sideActions.indexOf("toggle") !== -1)
    }

    function test_the_wiggle_trails_then_swings_past() {
      // Still catching up: behind where it belongs.
      verify(Model.sideWiggle(0.5, 1, 368, 18) < 0)
      // Swung past: further out.
      verify(Model.sideWiggle(1.3, 1, 368, 18) > 0)
      compare(Model.sideWiggle(1, 1, 368, 18), 0)
      // Never more than the limit either way.
      compare(Model.sideWiggle(0, 1, 368, 18), -18)
      compare(Model.sideWiggle(3, 1, 368, 18), 18)
      compare(Model.sideWiggle(undefined, 1, 368, 18), 0)
      compare(Model.sideWiggle(1.2, 1, 368, 0), 0)
    }

    function test_something_playing_takes_room_from_the_month() {
      var h = Model.sideHead + Model.sideListMin + 96 + Model.sideGap + Model.sideMonthBase + 5 * Model.sideWeek + Model.sideGap
      compare(Model.sideLayout(h, { clock: 96, weeks: 5 }).calendar, true)
      compare(Model.sideLayout(h, { clock: 96, weeks: 5, media: true }).calendar, false)
      compare(Model.sideLayout(h + Model.sideMedia + Model.sideGap, { clock: 96, weeks: 5, media: true }).calendar, true)
    }
  }

  TestCase {
    name: "Minefield"

    // The same field every time.
    property int seed: 7
    function roll() { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646 }
    function init() { seed = 7 }

    function count(list) { var n = 0; for (var i = 0; i < list.length; i++) if (list[i]) n++; return n }

    function test_a_board_that_fits() {
      compare(Model.minesGrid(332, 600), { cols: 10, rows: 10, mines: 15 })
      // Narrower and shorter: fewer tiles, the same share of mines.
      var small = Model.minesGrid(250, 260)
      compare(small.cols, 8)
      compare(small.rows, 6)
      compare(small.mines, 7)
      // Too little room to be worth playing.
      compare(Model.minesGrid(332, 190), null)
      compare(Model.minesGrid(150, 600), null)
      compare(Model.minesGrid(undefined, undefined), null)
      compare(Model.minesBoardWidth(10), 10 * Model.minesTile + 9 * Model.minesGap)
    }

    function test_a_new_field_is_all_closed() {
      var g = Model.minesNew(10, 10, 15)
      compare(g.status, "ready")
      compare(g.mines, null)
      compare(count(g.open), 0)
      compare(count(g.flags), 0)
      compare(Model.minesLeft(g), 15)
      // There is always a tile to win with.
      compare(Model.minesNew(3, 3, 99).count, 8)
    }

    function test_neighbours() {
      compare(Model.minesNeighbors(3, 3, 4).length, 8)
      compare(Model.minesNeighbors(3, 3, 0), [1, 3, 4])
      compare(Model.minesNeighbors(3, 3, 5), [1, 2, 4, 7, 8])
      compare(Model.minesNeighbors(1, 1, 0), [])
    }

    function test_the_first_dig_is_safe_and_opens_ground() {
      var g = Model.minesDig(Model.minesNew(10, 10, 15), 44, roll)
      compare(g.status, "playing")
      compare(count(g.mines), 15)
      compare(g.mines[44], false)
      // Nothing touches the first tile either, so it opens more than itself.
      compare(g.near[44], 0)
      var around = Model.minesNeighbors(10, 10, 44)
      for (var i = 0; i < around.length; i++) {
        compare(g.mines[around[i]], false)
        compare(g.open[around[i]], true)
      }
      verify(g.opened > 9)
      compare(g.opened, count(g.open))
      // No mine was opened by the spread.
      for (var k = 0; k < 100; k++) verify(!(g.open[k] && g.mines[k]))
    }

    function test_a_crowded_board_still_spares_the_first_tile() {
      var g = Model.minesDig(Model.minesNew(3, 3, 8), 4, roll)
      compare(g.mines[4], false)
      compare(count(g.mines), 8)
      // The only clear tile is open: that is the game.
      compare(g.status, "won")
    }

    function test_numbers_count_the_mines_around() {
      var near = Model.minesCount(3, 3, [true, false, false, false, false, false, false, false, true])
      compare(near[4], 2)
      compare(near[1], 1)
      compare(near[2], 0)
      compare(near[5], 1)
    }

    function test_a_mine_ends_it() {
      var g = Model.minesDig(Model.minesNew(10, 10, 15), 44, roll)
      var mine = g.mines.indexOf(true)
      var lost = Model.minesDig(g, mine, roll)
      compare(lost.status, "lost")
      compare(lost.hit, mine)
      // And nothing more can be done to it.
      compare(Model.minesDig(lost, 0, roll), lost)
      compare(Model.minesFlag(lost, 0), lost)
      // The game before it is untouched.
      compare(g.status, "playing")
    }

    function test_clearing_every_safe_tile_wins() {
      var g = Model.minesDig(Model.minesNew(10, 10, 15), 44, roll)
      for (var i = 0; i < 100; i++) if (!g.mines[i]) g = Model.minesDig(g, i, roll)
      compare(g.status, "won")
      compare(g.opened, 85)
      // The mines are all flagged for you.
      compare(Model.minesLeft(g), 0)
      for (var k = 0; k < 100; k++) compare(g.flags[k], g.mines[k])
    }

    function test_flags() {
      var g = Model.minesDig(Model.minesNew(10, 10, 15), 44, roll)
      var mine = g.mines.indexOf(true)
      var flagged = Model.minesFlag(g, mine)
      compare(flagged.flags[mine], true)
      compare(Model.minesLeft(flagged), 14)
      // A flagged tile cannot be dug by accident.
      compare(Model.minesDig(flagged, mine, roll), flagged)
      // Again takes it off.
      compare(Model.minesFlag(flagged, mine).flags[mine], false)
      // An open tile takes no flag.
      compare(Model.minesFlag(g, 44), g)
      // Flags can go down before the first dig.
      compare(Model.minesFlag(Model.minesNew(5, 5, 4), 3).flags[3], true)
    }

    function test_a_number_with_its_flags_digs_the_rest() {
      // One mine in the corner of a 3 by 3; the middle tile says 1.
      var g = Model.minesNew(3, 3, 1)
      g.mines = [true, false, false, false, false, false, false, false, false]
      g.near = Model.minesCount(3, 3, g.mines)
      g.status = "playing"
      g = Model.minesDig(g, 4, roll)
      compare(g.opened, 1)
      // Without the flag it does nothing.
      compare(Model.minesChord(g, 4), g)
      var won = Model.minesChord(Model.minesFlag(g, 0), 4)
      compare(won.status, "won")
      compare(won.opened, 8)
      // A wrong flag makes it dig the mine.
      var lost = Model.minesChord(Model.minesFlag(g, 1), 4)
      compare(lost.status, "lost")
      compare(lost.hit, 0)
    }

    function test_ripples_spread_from_the_last_move() {
      var g = Model.minesDig(Model.minesNew(10, 10, 15), 44, roll)
      compare(g.origin, 44)
      compare(Model.minesDistance(g, 44), 0)
      compare(Model.minesDistance(g, 47), 3)
      compare(Model.minesDistance(g, 74), 3)
      fuzzyCompare(Model.minesDistance(g, 55), Math.sqrt(2), 0.0001)
      compare(Model.minesDistance(Model.minesNew(10, 10, 15), 5), 0)
    }

    function test_the_clock_reads_in_minutes() {
      compare(Model.minesClock(0), "0:00")
      compare(Model.minesClock(42), "0:42")
      compare(Model.minesClock(125), "2:05")
      compare(Model.minesClock(-3), "0:00")
      compare(Model.minesClock("x"), "0:00")
    }
  }

  TestCase {
    name: "Dust"

    property int seed: 11
    function roll() { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646 }
    function init() { seed = 11 }

    function test_one_grain_per_cell() {
      compare(Model.dustGrains(84, 15, roll).length, 84 * 15)
      compare(Model.dustGrains(1, 1, roll).length, 1)
    }

    function test_the_front_runs_from_the_right_end_to_the_left() {
      var grains = Model.dustGrains(40, 1, roll)
      // The grain by the × lets go first, the far end last.
      verify(grains[39].start < 0.11)
      verify(grains[0].start >= Model.dustSweep)
      verify(grains[0].start > grains[20].start)
      verify(grains[20].start > grains[39].start - 0.11)
    }

    function test_every_grain_is_gone_by_the_end() {
      var grains = Model.dustGrains(30, 6, roll)
      for (var i = 0; i < grains.length; i++) {
        verify(grains[i].start + grains[i].life < 1, "grain " + i)
        verify(grains[i].life > 0.2)
        // Up and away to the right.
        verify(grains[i].vx > 0)
        verify(grains[i].vy < 0)
      }
    }

    function test_a_grain_in_flight() {
      var grain = { start: 0.1, life: 0.4, vx: 5, vy: -3, sway: 0, spark: false }
      compare(Model.dustAt(grain, 0.05), null)
      compare(Model.dustAt(grain, 0.1), null)
      compare(Model.dustAt(grain, 0.5), null)
      compare(Model.dustAt(grain, 0.9), null)
      var mid = Model.dustAt(grain, 0.3)
      fuzzyCompare(mid.age, 0.5, 0.0001)
      fuzzyCompare(mid.dx, 3.75, 0.0001)
      verify(mid.dy < 0)
      // It slows as it goes: most of the way in the first half of its life.
      var late = Model.dustAt(grain, 0.49)
      verify(late.dx > mid.dx)
      verify(late.dx - mid.dx < mid.dx)
      // A spark carries further.
      var spark = Model.dustAt({ start: 0.1, life: 0.4, vx: 5, vy: -3, sway: 0, spark: true }, 0.3)
      verify(spark.dx > mid.dx)
    }

    function test_the_same_holder_can_be_filled_again() {
      var grain = { start: 0, life: 0.5, vx: 4, vy: -2, sway: 1, spark: false }
      var into = { age: 0, dx: 0, dy: 0 }
      compare(Model.dustAt(grain, 0.25, into), into)
      fuzzyCompare(into.age, 0.5, 0.0001)
      compare(Model.dustAt(grain, 0.9, into), null)
    }
  }

  TestCase {
    name: "Reminders"

    readonly property real sec: 1000
    readonly property real min: 60000
    readonly property real hour: 3600000
    readonly property real day: 86400000

    function test_the_unit_suits_the_wait() {
      compare(Model.countdown(42 * sec), "42 sec")
      compare(Model.countdown(12 * min), "12 min")
      // The one that started it: never "432 min".
      compare(Model.countdown(432 * min), "7 hr 12 min")
      compare(Model.countdown(2 * day + 5 * hour), "2 days 5 hr")
    }

    function test_whole_units_say_nothing_more() {
      compare(Model.countdown(hour), "1 hr")
      compare(Model.countdown(3 * hour), "3 hr")
      compare(Model.countdown(day), "1 day")
      compare(Model.countdown(7 * day), "7 days")
      // Days are counted in days and hours; the minutes no longer matter.
      compare(Model.countdown(day + 30 * min), "1 day")
      compare(Model.countdown(day + 90 * min), "1 day 1 hr")
    }

    function test_each_wording_lasts_its_whole_unit() {
      // Counted down like a clock: "2 min" for the whole of the second minute.
      compare(Model.countdown(2 * min + 59 * sec), "2 min")
      compare(Model.countdown(2 * min), "2 min")
      compare(Model.countdown(2 * min - 1), "2 min")
      compare(Model.countdown(2 * min - sec), "1 min")
      compare(Model.countdown(60 * sec), "1 min")
      // Inside the last minute the seconds take over.
      compare(Model.countdown(59 * sec), "59 sec")
      compare(Model.countdown(1), "1 sec")
      compare(Model.countdown(59 * min + 59 * sec), "59 min")
      compare(Model.countdown(23 * hour + 59 * min + 59 * sec), "23 hr 59 min")
    }

    function test_due_or_nonsense_is_now() {
      compare(Model.countdown(0), "now")
      compare(Model.countdown(-5000), "now")
      compare(Model.countdown(undefined), "now")
      compare(Model.countdown("soon"), "now")
    }

    function test_close_ones_are_marked() {
      verify(Model.reminderSoon(4 * min))
      verify(Model.reminderSoon(5 * min))
      verify(!Model.reminderSoon(5 * min + 1))
      verify(!Model.reminderSoon(undefined))
    }

    function printed(rows) { return JSON.stringify({ count: rows.length, reminders: rows }) }

    function test_what_omarchy_prints_becomes_a_list_soonest_first() {
      var list = Model.reminderList(printed([
        { unit: "omarchy-reminder-432m-1797400000", minutes: 432, message: "", label: "432 minute reminder", at: 1797425920 },
        { unit: "omarchy-reminder-15m-1797400001", minutes: 15, message: "Pickup Jack", label: "Pickup Jack", at: 1797400901 }
      ]))
      compare(list.length, 2)
      compare(list[0].label, "Pickup Jack")
      compare(list[0].at, 1797400901000)
      compare(list[0].span, 15 * min)
      // One with no words of its own is not named after its minutes.
      compare(list[1].label, "Reminder")
      compare(list[1].span, 432 * min)
    }

    function test_odd_rows_are_left_out() {
      var list = Model.reminderList(printed([
        { unit: "../../etc/passwd", minutes: 1, message: "not a reminder", at: 1797400901 },
        { unit: "omarchy-reminder-5m-1; rm -rf", minutes: 5, message: "nor this", at: 1797400901 },
        { unit: "omarchy-reminder-5m-2", minutes: 5, message: "no time", at: "later" },
        null, 7, "text",
        { unit: "omarchy-reminder-5m-3", minutes: "x", message: "  kept,\n tidied  ", at: 1797400901 }
      ]))
      compare(list.length, 1)
      compare(list[0].label, "kept, tidied")
      // How long it was set for is not known: no ring to draw.
      compare(list[0].span, 0)
      compare(Model.reminderLeft(list[0], 0), 0)
    }

    function test_markup_stays_text_and_long_words_are_cut() {
      var long = ""
      for (var i = 0; i < 40; i++) long += "0123456789"
      var list = Model.reminderList(printed([
        { unit: "omarchy-reminder-1m-1", minutes: 1, message: "<img src=x onerror=y>", at: 1797400901 },
        { unit: "omarchy-reminder-1m-2", minutes: 1, message: long, at: 1797400902 }
      ]))
      // Kept as written: the card shows it as plain text.
      compare(list[0].label, "<img src=x onerror=y>")
      compare(list[1].label.length, 160)
    }

    function test_no_more_than_the_list_can_hold() {
      var rows = []
      for (var i = 0; i < 80; i++) rows.push({ unit: "omarchy-reminder-1m-" + i, minutes: 1, message: "n" + i, at: 1797400901 + i })
      compare(Model.reminderList(printed(rows)).length, Model.remindersMax)
    }

    function test_nothing_printed_is_an_empty_list() {
      compare(Model.reminderList(""), [])
      compare(Model.reminderList("omarchy-reminder: command not found"), [])
      compare(Model.reminderList("{}"), [])
      compare(Model.reminderList('{"reminders":5}'), [])
      compare(Model.reminderList(undefined), [])
    }

    function test_the_due_ones_leave() {
      var list = [{ id: "a", at: 1000 }, { id: "b", at: 2000 }, { id: "c", at: 3000 }]
      compare(Model.remindersAhead(list, 2000).map(function(r) { return r.id }), ["c"])
      compare(Model.remindersAhead(list, 0).length, 3)
      compare(Model.remindersAhead(null, 0), [])
      compare(Model.remindersAhead([null, { id: "d", at: 5 }], 1).length, 1)
    }

    function test_the_ring_empties_as_it_comes_due() {
      var item = { at: 10 * min, span: 10 * min }
      compare(Model.reminderLeft(item, 0), 1)
      compare(Model.reminderLeft(item, 5 * min), 0.5)
      compare(Model.reminderLeft(item, 10 * min), 0)
      compare(Model.reminderLeft(item, 20 * min), 0)
      // Set before the clock was put back: full, not more than full.
      compare(Model.reminderLeft(item, -5 * min), 1)
      compare(Model.reminderLeft(null, 0), 0)
    }

    function test_when_to_look_again() {
      compare(Model.reminderWait([], 0), 0)
      compare(Model.reminderWait(null, 0), 0)
      // Just after the next one is due...
      compare(Model.reminderWait([{ at: 5000 }, { at: 9000 }], 1000), 4300)
      // ...at once for one already past...
      compare(Model.reminderWait([{ at: 500 }], 1000), 300)
      // ...and never a wait a timer cannot hold.
      compare(Model.reminderWait([{ at: 40 * day }], 0), 6 * hour)
    }

    function test_the_sample_has_one_of_each() {
      var now = 1797400000000
      var words = Model.sampleReminders(now).map(function(r) { return Model.countdown(r.at - now) })
      compare(words, ["42 sec", "12 min", "7 hr 12 min", "2 days 5 hr"])
    }

    function test_they_take_their_room_above_the_month() {
      var tall = Model.sideLayout(1300, { clock: 96, weeks: 5, events: 2, reminders: 3 })
      compare(tall.reminders, 3)
      compare(tall.calendar, true)
      compare(tall.agenda, 2)
      // None waiting, no card: everything else is as it was.
      compare(Model.sideLayout(1300, { clock: 96, weeks: 5, events: 2 }).reminders, 0)
      compare(Model.sideLayout(1300, { clock: 96, weeks: 5, events: 2, reminders: 0 }).reminders, 0)
      // More than fit get a "+N more", not more lines.
      compare(Model.sideLayout(2000, { clock: 96, weeks: 5, reminders: 30 }).reminders, Model.sideRemindMax)
      compare(Model.sideRemindersHeight(3), Model.sideRemindBase + 3 * Model.sideRemindRow)
      compare(Model.sideRemindersHeight(0), 0)
      compare(Model.sideRemindersHeight(undefined), 0)
    }

    function test_a_short_panel_keeps_the_soonest_and_the_month() {
      var month = Model.sideMonthBase + 5 * Model.sideWeek + Model.sideGap
      var one = Model.sideRemindBase + Model.sideRemindRow + Model.sideGap
      var base = Model.sideHead + Model.sideListMin + 96 + Model.sideGap
      // Room for the month and one line: the other two wait behind "+2 more".
      var tight = Model.sideLayout(base + one + month, { clock: 96, weeks: 5, events: 2, reminders: 3 })
      compare(tight.reminders, 1)
      compare(tight.calendar, true)
      compare(tight.agenda, -1)
      // A line more of room goes to the next reminder before the day's events.
      var looser = Model.sideLayout(base + one + month + Model.sideRemindRow, { clock: 96, weeks: 5, events: 2, reminders: 3 })
      compare(looser.reminders, 2)
      compare(looser.agenda, -1)
      // Too short for both: the reminders stay, the month gives way.
      var short_ = Model.sideLayout(base + one + month - 1, { clock: 96, weeks: 5, events: 2, reminders: 3 })
      compare(short_.calendar, false)
      verify(short_.reminders >= 1)
      // No room for even one line: none.
      compare(Model.sideLayout(base + one - 1, { clock: 96, weeks: 5, reminders: 3 }).reminders, 0)
    }

    function test_they_show_with_the_month_turned_off() {
      var l = Model.sideLayout(1300, { clock: 96, calendar: false, weeks: 5, reminders: 2 })
      compare(l.calendar, false)
      compare(l.reminders, 2)
      compare(l.agenda, -1)
    }
  }
}
