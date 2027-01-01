import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "IslandModel.js" as Model

// The island's notification daemon.
//
// Only one process can own org.freedesktop.Notifications, so this runs only
// while Omarchy's own `omarchy.notifications` service is disabled (Island.qml
// arranges that). It answers the same `notifications` IPC target, so
// Omarchy's keybinds and scripts (dismiss, invoke, history, silencing) keep
// working, and it shares Omarchy's do-not-disturb state file.
//
// Life of a notification, iOS style:
//   banner  - it drops out of the island for a few seconds;
//   inbox   - if it was not clicked or closed, it waits in the inbox (a bell
//             with a count in the island) until opened or cleared;
//   gone    - clicking it jumps to the app, × clears it.
//
// Quiet, three ways: Do Not Disturb (on, for an hour, or until tomorrow)
// holds every banner back, a muted app's banners are held back on their own,
// and either way the notification still lands in the inbox.
Item {
  id: service

  property var island: null
  // Held off until Omarchy's server has let go of the bus name.
  property bool active: false

  readonly property string home: Quickshell.env("HOME")
  readonly property string stateDir: home + "/.local/state/omarchy/dynamic-island"
  readonly property string settingsPath: home + "/.local/state/omarchy/notifications.json"
  readonly property string inboxPath: stateDir + "/inbox.json"
  // The island's own quiet state: when a timed Do Not Disturb ends, and the
  // muted apps. (Whether Do Not Disturb is on at all lives in Omarchy's
  // file above, which Omarchy's own tools read.)
  readonly property string quietPath: stateDir + "/quiet.json"
  readonly property int inboxLimit: 50

  // Newest first. Each entry is a plain snapshot plus `ref`, the live
  // Notification while its sender still holds it (for actions and updates).
  property var banners: []
  property var inbox: []
  // Put aside for a while: each entry, with `until` for when it is due back.
  property var snoozed: []
  readonly property var current: banners.length > 0 ? banners[0] : null
  readonly property int pending: Math.max(0, banners.length - 1)
  property bool doNotDisturb: false
  // A Do Not Disturb with an end: when (ms, 0 for none) and which choice.
  property double dndUntil: 0
  property string dndTimed: ""
  readonly property string dndMode: Model.dndMode(doNotDisturb, dndUntil, dndTimed)
  // App name -> when its mute ends (0: never).
  property var muted: ({})
  // The mode you are in ("work", "personal", "play", or "" for none), and
  // the apps each mode keeps quiet: { mode: { app: true } }.
  property string mode: ""
  // What became of the newest notification: "banner", "flash" or "hold".
  property string lastDelivery: ""
  property var modeMuted: Model.modeMutes(null)
  property int serial: 0
  property bool tearingDown: false

  Component.onDestruction: tearingDown = true

  // ---------------------------------------------------------------- server
  LazyLoader {
    active: service.active

    NotificationServer {
      keepOnReload: false
      imageSupported: true
      actionsSupported: true
      bodyMarkupSupported: true
      bodyHyperlinksSupported: false
      persistenceSupported: true

      onNotification: function(notification) { service.receive(notification) }
    }
  }

  function receive(n) {
    // Setting, firing and clearing a reminder each say so with one.
    if (island && island.refreshReminders) island.refreshReminders()
    n.tracked = true
    var entry = snapshot(n)
    // The sender withdrew it (read elsewhere, app closed it): drop it
    // everywhere without echoing a close back. Only a sender's own
    // CloseNotification counts; objects torn down with the shell (restart,
    // reload) also emit `closed`, and those must stay in the saved inbox.
    n.closed.connect(function(reason) {
      if (service.tearingDown || reason !== NotificationCloseReason.CloseRequested) return
      service.remove(entry.key, "")
    })

    // A replaces_id update arrives as the same object: replace, don't stack.
    banners = banners.filter(function(e) { return e.ref !== n })
    var before = inbox.length + snoozed.length
    inbox = inbox.filter(function(e) { return e.ref !== n })
    snoozed = snoozed.filter(function(e) { return e.ref !== n })
    if (inbox.length + snoozed.length !== before) saveInbox()

    // Do Not Disturb, the quiet lists, the mode and the banner style decide
    // what becomes of it; whatever shows no banner waits in the inbox so
    // nothing is missed (Omarchy's passing toasts have nowhere to wait).
    var how = Model.delivery(entry, {
      dnd: doNotDisturb, bypassesDnd: bypassesDnd(entry),
      muted: muted, modeMuted: modeMuted, mode: mode,
      banners: island ? island.setting("banners", "show") : "show",
      panel: island ? island.sideOut === true : false,
      now: Date.now()
    })
    lastDelivery = how
    if (how !== "banner") {
      if (Model.isEphemeralApp(entry.app)) n.tracked = false
      else addToInbox(entry)
      if (how === "flash") {
        if (island) island.flash(entry.critical)
        chime()
      }
      return
    }
    banners = [entry].concat(banners)
    chime()
  }

  // An arrival sound, when asked for ("notificationSound").
  function chime() {
    if (!island || island.setting("notificationSound", false) !== true) return
    Quickshell.execDetached(["sh", "-c",
      "f=/usr/share/sounds/freedesktop/stereo/message.oga; [ -f \"$f\" ] || exit 0; " +
      "pw-play \"$f\" 2>/dev/null || paplay \"$f\" 2>/dev/null"])
  }

  function snapshot(n) {
    serial += 1
    var actions = []
    try {
      for (var i = 0; i < n.actions.length; i++) {
        var a = n.actions[i]
        if (a && a.identifier !== "default" && a.text) actions.push({ id: a.identifier, text: a.text })
      }
    } catch (e) {}
    return {
      key: serial,
      ref: n,
      app: String(n.appName || ""),
      appIcon: String(n.appIcon || ""),
      desktopEntry: String(n.desktopEntry || ""),
      summary: Model.plainText(n.summary),
      body: Model.plainText(n.body),
      image: String(n.image || ""),
      // Omarchy's own toasts: a Nerd Font glyph for the icon slot and a
      // command to run on click (omarchy-notification-send --glyph/--exec).
      glyph: Model.stringHint(n.hints, "omarchy-glyph"),
      execArgv: Model.stringHint(n.hints, "omarchy-exec-argv"),
      critical: n.urgency === NotificationUrgency.Critical,
      low: n.urgency === NotificationUrgency.Low,
      timeout: Number(n.expireTimeout || 0),
      actions: actions.slice(0, 3),
      time: Date.now()
    }
  }

  // Demo / testing: a notification with no live sender.
  function inject(fields) {
    serial += 1
    banners = [{
      key: serial, ref: null, app: fields.app || "", appIcon: fields.appIcon || "", desktopEntry: "",
      summary: fields.summary || "", body: fields.body || "", image: fields.image || "",
      glyph: fields.glyph || "", execArgv: "", critical: fields.critical === true, low: false,
      timeout: 0, actions: fields.actions || [], time: Date.now()
    }].concat(banners)
  }

  // Omarchy's rule: its own action toasts, and bare `notify-send` criticals.
  function bypassesDnd(entry) {
    return entry.app === "omarchy-action" || (entry.app === "notify-send" && entry.critical)
  }

  // How long a banner holds ("bannerSeconds"). Critical ones stay until
  // handled; a sender's own longer timeout is honoured.
  function durationFor(entry) {
    return Model.bannerDuration(entry, island ? island.setting("bannerSeconds", 6) : 6)
  }

  function find(key) {
    for (var i = 0; i < banners.length; i++) if (banners[i].key === key) return banners[i]
    for (var j = 0; j < inbox.length; j++) if (inbox[j].key === key) return inbox[j]
    for (var k = 0; k < snoozed.length; k++) if (snoozed[k].key === key) return snoozed[k]
    return null
  }

  // Take an entry out of the banners and the inbox. `close` is how the
  // sender is told: "dismiss" (user cleared it), "expire", or "" (silent).
  function remove(key, close) {
    var entry = find(key)
    if (!entry) return null
    banners = banners.filter(function(e) { return e.key !== key })
    var before = inbox.length + snoozed.length
    inbox = inbox.filter(function(e) { return e.key !== key })
    snoozed = snoozed.filter(function(e) { return e.key !== key })
    if (inbox.length + snoozed.length !== before) saveInbox()
    var ref = entry.ref
    entry.ref = null
    if (ref && close) {
      try {
        if (close === "dismiss") ref.dismiss()
        else ref.expire()
      } catch (e) {}
    }
    return entry
  }

  // A banner's time ran out without a click: into the inbox, unless it was
  // only feedback noise (Omarchy's "Theme changed" and friends).
  function retire(key) {
    var entry = find(key)
    if (!entry) return
    if (Model.isEphemeralApp(entry.app)) {
      remove(key, "expire")
      return
    }
    banners = banners.filter(function(e) { return e.key !== key })
    addToInbox(entry)
  }

  function addToInbox(entry) {
    // Newest arrival first, however long each banner happened to stay up.
    inbox = [entry].concat(inbox.filter(function(e) { return e.key !== entry.key }))
      .sort(function(a, b) { return b.time - a.time })
      .slice(0, inboxLimit)
    saveInbox()
  }

  // Click: the sender's own handling (its default action, or Omarchy's exec
  // command), then bring its window forward, so a click always lands in the
  // app the notification came from.
  function open(key) {
    var entry = find(key)
    if (!entry) return
    var argv = Model.parseExecArgv(entry.execArgv)
    if (argv) {
      Quickshell.execDetached(["bash", "-lc", 'exec "$@"', "bash"].concat(argv))
    } else {
      try {
        if (entry.ref && entry.ref.actions) {
          for (var i = 0; i < entry.ref.actions.length; i++) {
            var a = entry.ref.actions[i]
            if (a && a.identifier === "default") { a.invoke(); break }
          }
        }
      } catch (e) {}
      focusApp(entry)
    }
    remove(key, "dismiss")
  }

  // Omarchy's helper matches a window class; try the sender's desktop entry
  // (usually the class) and fall back to its app name.
  function focusApp(entry) {
    var app = Model.isEphemeralApp(entry.app) ? "" : String(entry.app || "")
    var desktop = String(entry.desktopEntry || "")
    if (!app && !desktop) return
    Quickshell.execDetached(["sh", "-c",
      'f="$OMARCHY_PATH/bin/omarchy-hyprland-focus-app"; { [ -n "$1" ] && "$f" "$1"; } || { [ -n "$2" ] && "$f" "$2"; }',
      "sh", desktop, app])
  }

  function invokeAction(key, id) {
    var entry = find(key)
    if (!entry) return
    try {
      if (entry.ref) {
        for (var i = 0; i < entry.ref.actions.length; i++) {
          var a = entry.ref.actions[i]
          if (a && a.identifier === id) { a.invoke(); break }
        }
      }
    } catch (e) {}
    remove(key, "dismiss")
  }

  function dismiss(key) { remove(key, "dismiss") }

  // Everything one app has waiting.
  function dismissApp(app) {
    var keys = banners.concat(inbox)
      .filter(function(e) { return Model.appKey(e) === app })
      .map(function(e) { return e.key })
    for (var i = 0; i < keys.length; i++) remove(keys[i], "dismiss")
  }

  function clearAll() {
    var keys = banners.concat(inbox).map(function(e) { return e.key })
    for (var i = 0; i < keys.length; i++) remove(keys[i], "dismiss")
    saveInbox()
  }

  // --------------------------------------------------------------- snooze
  // Out of sight for a while, then back at the top of the list. The sender
  // is not told anything: its buttons still work when it comes back.
  function snooze(key, minutes) {
    var entry = find(key)
    if (!entry || snoozed.indexOf(entry) !== -1) return false
    banners = banners.filter(function(e) { return e.key !== key })
    inbox = inbox.filter(function(e) { return e.key !== key })
    entry.until = Model.snoozeUntil(Date.now(), minutes)
    snoozed = snoozed.concat([entry]).slice(-inboxLimit)
    saveInbox()
    retimeSnooze()
    return true
  }

  function snoozeApp(app, minutes) {
    var keys = banners.concat(inbox)
      .filter(function(e) { return Model.appKey(e) === app })
      .map(function(e) { return e.key })
    for (var i = 0; i < keys.length; i++) snooze(keys[i], minutes)
    return keys.length
  }

  // Bring back the ones that are due (`all`: every one of them, now). They
  // arrive the quiet way, with a flash of the island's light, unless Do Not
  // Disturb or the mode is holding things back.
  function wakeSnoozed(all) {
    var now = Date.now()
    var parts = all === true ? { due: snoozed, waiting: [] } : Model.splitSnoozed(snoozed, now)
    if (parts.due.length === 0) { retimeSnooze(); return 0 }
    snoozed = parts.waiting
    var loud = false, urgent = false
    for (var i = 0; i < parts.due.length; i++) {
      var e = parts.due[i]
      e.until = 0
      e.woke = true
      e.time = now + i
      var how = Model.delivery(e, {
        dnd: doNotDisturb, bypassesDnd: bypassesDnd(e), muted: muted, modeMuted: modeMuted, mode: mode,
        banners: "flash", panel: false, now: now
      })
      if (how !== "hold") loud = true
      if (e.critical) urgent = true
    }
    inbox = parts.due.concat(inbox)
      .sort(function(a, b) { return b.time - a.time })
      .slice(0, inboxLimit)
    saveInbox()
    retimeSnooze()
    if (loud && all !== true) {
      if (island) island.flash(urgent)
      chime()
    }
    return parts.due.length
  }

  function retimeSnooze() {
    snoozeTimer.interval = Model.snoozeTick(snoozed, Date.now())
    if (snoozed.length > 0) snoozeTimer.restart()
  }

  // Looked at often rather than slept on, so it also holds across a suspend.
  Timer {
    id: snoozeTimer
    interval: 20000
    repeat: true
    running: service.snoozed.length > 0
    onTriggered: service.wakeSnoozed(false)
  }

  // The newest thing on screen, else the newest in the inbox (keybinds).
  function newestKey() {
    if (current) return current.key
    return inbox.length > 0 ? inbox[0].key : -1
  }

  // Banner timeout, paused while the pointer is on the island.
  Timer {
    id: expiry
    interval: Math.max(1000, service.durationFor(service.current))
    running: service.current !== null && service.durationFor(service.current) > 0
      && !(service.island && service.island.hovered)
    onTriggered: if (service.current) service.retire(service.current.key)
  }

  onCurrentChanged: if (expiry.running) expiry.restart()

  // ------------------------------------------------------------- inbox file
  // Snapshots only: after a restart the senders are gone, so restored rows
  // open by focusing their app.
  function saveInbox() {
    if (tearingDown) return
    // The snoozed ride along in the same file, marked with when they are due.
    var rows = inbox.concat(snoozed).map(function(e) {
      var image = e.image && e.image.indexOf("/tmp/") === -1 && e.image.indexOf("image://") !== 0 ? e.image : ""
      var row = {
        app: e.app, appIcon: e.appIcon, desktopEntry: e.desktopEntry, summary: e.summary,
        body: e.body, image: image, glyph: e.glyph, execArgv: e.execArgv, critical: e.critical, time: e.time
      }
      if (e.until > 0) row.until = e.until
      return row
    })
    inboxFile.setText(JSON.stringify(rows) + "\n")
  }

  function restoreInbox(raw) {
    var rows = []
    try { rows = JSON.parse(raw || "[]") } catch (e) { rows = [] }
    if (!Array.isArray(rows)) return
    var restored = [], asleep = []
    var now = Date.now()
    for (var i = 0; i < rows.length && i < inboxLimit * 2; i++) {
      var r = rows[i] || {}
      serial += 1
      var entry = {
        key: serial, ref: null, app: r.app || "", appIcon: r.appIcon || "", desktopEntry: r.desktopEntry || "",
        summary: r.summary || "", body: r.body || "", image: r.image || "", glyph: r.glyph || "",
        execArgv: r.execArgv || "", critical: r.critical === true, low: false, timeout: 0,
        actions: [], time: r.time || now
      }
      // Still snoozed: back to waiting. Due while the shell was away: it
      // is simply in the list.
      if (Number(r.until) > now) {
        entry.until = Number(r.until)
        asleep.push(entry)
      } else {
        restored.push(entry)
      }
    }
    inbox = restored.concat(inbox).slice(0, inboxLimit)
    snoozed = asleep.concat(snoozed).slice(-inboxLimit)
    retimeSnooze()
  }

  property bool inboxRestored: false

  Process {
    running: true
    command: ["mkdir", "-p", service.stateDir]
    onExited: {
      inboxFile.reload()
      quietFile.reload()
    }
  }

  FileView {
    id: inboxFile
    path: service.inboxPath
    printErrors: false
    atomicWrites: true
    onLoaded: {
      if (service.inboxRestored) return
      service.inboxRestored = true
      service.restoreInbox(text())
    }
    // No inbox yet: nothing to restore, and the first save must not be
    // read back in as if it were old rows.
    onLoadFailed: service.inboxRestored = true
  }

  // ----------------------------------------------------------------- DND
  // "off", "on", or timed: "hour", "tomorrow" (until 8 in the morning).
  function setDndMode(mode) {
    var m = ["off", "on", "hour", "tomorrow"].indexOf(mode) !== -1 ? mode : "off"
    applyDnd(m !== "off", Model.dndUntil(m, Date.now()), m, true)
  }

  function setDoNotDisturb(value) { applyDnd(!!value, 0, "", true) }

  function applyDnd(on, until, mode, announce) {
    doNotDisturb = on
    dndUntil = on ? until : 0
    dndTimed = on && until > 0 ? mode : ""
    settingsFile.setText(JSON.stringify({ version: 3, dnd: doNotDisturb }, null, 2) + "\n")
    saveQuiet()
    if (!announce || !island) return
    var label = !doNotDisturb ? "Notifications On"
      : (dndTimed === "hour" ? "Snoozed for 1 hour" : (dndTimed === "tomorrow" ? "Snoozed until tomorrow" : "Snoozed"))
    island.showHud({
      key: "dnd",
      layout: "label",
      label: label,
      icon: doNotDisturb ? "󰂛" : "󰂚",
      valueText: "",
      color: doNotDisturb ? island.orangeColor : island.fg,
      duration: 1800
    })
  }

  // ---------------------------------------------------------------- mutes
  // "hour", "today" or "always".
  function mute(app, mode) {
    var name = String(app || "")
    if (!name) return
    var m = ["hour", "today", "always"].indexOf(mode) !== -1 ? mode : "hour"
    var next = Model.activeMutes(muted, Date.now())
    next[name] = Model.muteUntil(m, Date.now())
    muted = next
    saveQuiet()
    if (island) island.showHud({
      key: "mute",
      layout: "label",
      label: name + " muted",
      icon: "󰂛",
      valueText: m === "hour" ? "1 hour" : (m === "today" ? "today" : ""),
      color: island.orangeColor,
      duration: 1800
    })
  }

  function unmute(app) {
    var next = Model.activeMutes(muted, Date.now())
    delete next[String(app || "")]
    muted = next
    saveQuiet()
  }

  // ---------------------------------------------------------------- modes
  // "work", "personal", "play"; anything else is no mode.
  function setMode(name) {
    var info = Model.modeInfo(name)
    var next = info ? info.value : ""
    if (next === mode) return
    mode = next
    saveQuiet()
    if (island) island.showHud({
      key: "mode",
      layout: "label",
      label: info ? info.label + " mode" : "No mode",
      valueText: info ? info.brief : "",
      icon: info ? info.glyph : "󰧟",
      color: info ? info.color : island.fg,
      duration: 1600
    })
  }

  // Keep one app quiet (or not) whenever `name` is the mode.
  function muteInMode(name, app, on) {
    var info = Model.modeInfo(name)
    var who = String(app || "")
    if (!info || !who) return
    modeMuted = Model.setModeMute(modeMuted, info.value, who, on)
    saveQuiet()
    if (on && island) island.showHud({
      key: "mute",
      layout: "label",
      label: who + " muted",
      icon: info.glyph,
      valueText: "in " + info.label,
      color: info.color,
      duration: 1800
    })
  }

  // A timed silence or mute that has run out. Checked on a slow tick rather
  // than one long timer, so it also holds across a suspend.
  Timer {
    interval: 20000
    repeat: true
    running: service.dndUntil > 0 || Object.keys(service.muted).length > 0
    onTriggered: service.expireQuiet()
  }

  function expireQuiet() {
    var now = Date.now()
    if (doNotDisturb && dndUntil > 0 && now >= dndUntil) applyDnd(false, 0, "", true)
    var live = Model.activeMutes(muted, now)
    if (Object.keys(live).length !== Object.keys(muted).length) {
      muted = live
      saveQuiet()
    }
  }

  property bool quietLoaded: false

  function saveQuiet() {
    if (tearingDown || !quietLoaded) return
    quietFile.setText(JSON.stringify({ dndUntil: dndUntil, dndMode: dndTimed, muted: muted,
                                       mode: mode, modeMuted: modeMuted }, null, 2) + "\n")
  }

  FileView {
    id: quietFile
    path: service.quietPath
    printErrors: false
    atomicWrites: true
    onLoaded: {
      if (service.quietLoaded) return
      var state = {}
      try { state = JSON.parse(text() || "{}") || {} } catch (e) { state = {} }
      service.dndUntil = Number(state.dndUntil) || 0
      service.dndTimed = String(state.dndMode || "")
      var saved = state.muted && typeof state.muted === "object" && !Array.isArray(state.muted) ? state.muted : {}
      service.muted = Model.activeMutes(saved, Date.now())
      var info = Model.modeInfo(state.mode)
      service.mode = info ? info.value : ""
      service.modeMuted = Model.modeMutes(state.modeMuted)
      service.quietLoaded = true
      service.expireQuiet()
    }
    onLoadFailed: service.quietLoaded = true
  }

  FileView {
    id: settingsFile
    path: service.settingsPath
    atomicWrites: true
    onLoaded: {
      try { service.doNotDisturb = JSON.parse(text() || "{}").dnd === true } catch (e) {}
    }
  }

  // ----------------------------------------------------------------- IPC
  // Same target and methods as Omarchy's service, so SUPER+, and friends,
  // omarchy-toggle-notification-silencing and omarchy-notification-* work.
  IpcHandler {
    target: "notifications"
    enabled: service.active

    function dndState(): string { return service.doNotDisturb ? "on" : "off" }
    function toggleDnd(): string { service.setDoNotDisturb(!service.doNotDisturb); return dndState() }
    function setDnd(value: string): string {
      var v = String(value || "").toLowerCase()
      service.setDoNotDisturb(v === "true" || v === "1" || v === "on" || v === "yes")
      return dndState()
    }
    function isDnd(): string { return dndState() }
    // off | on | hour | tomorrow
    function dnd(mode: string): string {
      if (["off", "on", "hour", "tomorrow"].indexOf(mode) === -1) return "usage: dnd off|on|hour|tomorrow"
      service.setDndMode(mode)
      return service.dndMode
    }
    // Hold one app's banners back: hour | today | always.
    function mute(app: string, mode: string): string {
      if (!app) return "usage: mute <app> hour|today|always"
      service.mute(app, mode || "hour")
      return "ok"
    }
    function unmute(app: string): string { service.unmute(app); return "ok" }
    function muted(): string { return JSON.stringify(Model.activeMutes(service.muted, Date.now())) }
    // The mode you are in: work | personal | play | off. No argument reads it.
    function mode(name: string): string {
      var n = String(name || "").toLowerCase()
      if (n === "") return service.mode || "off"
      if (n !== "off" && n !== "none" && !Model.modeInfo(n)) return "usage: mode work|personal|play|off"
      service.setMode(n)
      return service.mode || "off"
    }
    // Keep an app quiet while a mode is on: modeMute work Slack [off].
    function modeMute(name: string, app: string, value: string): string {
      if (!Model.modeInfo(name) || !app) return "usage: modeMute work|personal|play <app> [off]"
      service.muteInMode(name, app, String(value || "").toLowerCase() !== "off")
      return JSON.stringify(service.modeMuted)
    }
    // Omarchy's "notification history" keybind opens the inbox list.
    function showHistory(): string {
      if (service.island) service.island.openInbox()
      return service.inbox.length > 0 ? "ok" : "none"
    }
    function clear(): string { service.clearAll(); return "ok" }
    function dismissAll(): string { service.clearAll(); return "ok" }
    function dismissOne(): string {
      var key = service.newestKey()
      if (key < 0) return "none"
      service.dismiss(key)
      return "ok"
    }
    function invokeLast(): string {
      var key = service.newestKey()
      if (key < 0) return "none"
      service.open(key)
      return "ok"
    }
    function dismiss(summary: string): string {
      var needle = String(summary || "")
      if (!needle) return "none"
      var keys = service.banners.concat(service.inbox)
        .filter(function(e) { return String(e.summary || "").indexOf(needle) !== -1 })
        .map(function(e) { return e.key })
      for (var i = 0; i < keys.length; i++) service.dismiss(keys[i])
      return keys.length > 0 ? "ok" : "none"
    }
    // Put the ones whose title has this in it aside, for an hour unless
    // told otherwise; `wake` brings every snoozed one back now.
    function snooze(summary: string, minutes: string): string {
      var needle = String(summary || "")
      if (!needle) return "none"
      var keys = service.banners.concat(service.inbox)
        .filter(function(e) { return String(e.summary || "").indexOf(needle) !== -1 })
        .map(function(e) { return e.key })
      var span = minutes !== "" ? minutes : (service.island ? service.island.setting("snoozeMinutes", 60) : 60)
      for (var i = 0; i < keys.length; i++) service.snooze(keys[i], span)
      return keys.length > 0 ? "ok" : "none"
    }
    function wake(): string { return String(service.wakeSnoozed(true)) }
    function snoozed(): string {
      return JSON.stringify(service.snoozed.map(function(e) { return { app: e.app, summary: e.summary, until: e.until } }))
    }
    function ping(): string { return "ok" }
  }
}
