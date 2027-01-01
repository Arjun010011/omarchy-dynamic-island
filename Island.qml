import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import qs.Commons
import qs.Commons as Commons
import "views"
import "sources"
import "IslandModel.js" as Model

// Dynamic Island for Omarchy.
//
// A keep-loaded panel plugin: the shell mounts it at startup and it draws its
// own layer-shell strip across the top of one monitor. Only the island (and
// the split bubble) take input; everything else in the strip is click-through.
//
// Data flows one way: live sources (MPRIS, PipeWire, UPower, backlight,
// gpu-screen-recorder) feed plain properties on this root, those resolve to a
// single `view` name, and the shape springs to that view's size while the
// matching content fades in.
Item {
  id: root

  property var shell: null
  property var manifest: null
  readonly property string pluginId: manifest && manifest.id ? manifest.id : "omarchy-dynamic-island"

  // ------------------------------------------------------------------
  // Settings: this plugin's entry in ~/.config/omarchy/shell.json plugins[]
  // ------------------------------------------------------------------
  property var settings: ({})
  // Changes made in the island's own settings panel apply at once and are
  // written to shell.json a moment later; until the file comes back with
  // them they are read from here, so a slider never lags behind the pointer.
  property var pendingSettings: ({})

  function setting(key, fallback) {
    if (pendingSettings[key] !== undefined) return pendingSettings[key]
    var v = settings ? settings[key] : undefined
    return v === undefined || v === null ? fallback : v
  }

  function changeSetting(key, value) {
    var next = {}
    for (var k in pendingSettings) next[k] = pendingSettings[k]
    next[key] = value
    pendingSettings = next
    settingsSave.restart()
  }

  // Drop the pending changes shell.json now agrees with.
  function settlePending() {
    var next = {}
    for (var k in pendingSettings)
      if (JSON.stringify(settings[k]) !== JSON.stringify(pendingSettings[k])) next[k] = pendingSettings[k]
    pendingSettings = next
  }

  Timer {
    id: settingsSave
    interval: 220
    onTriggered: root.saveSettings(root.pendingSettings)
  }

  readonly property bool notch: setting("style", "notch") !== "island"
  // How wide the notch's shoulders sweep into the top edge (0 to 100).
  readonly property real flare: Math.max(0, Math.min(100, Number(setting("flare", 60)) || 0))
  readonly property string backgroundSetting: String(setting("background", "theme"))
  readonly property bool blackBackground: backgroundSetting === "black"
  // A body color of the user's own ("#rrggbb"), or "" to follow the theme.
  readonly property string pickedBody: Model.pickedColor(backgroundSetting)
  readonly property bool ownBody: blackBackground || pickedBody !== ""
  readonly property bool lightBody: pickedBody !== "" && Model.isLightColor(pickedBody)
  readonly property string pickedAccent: Model.pickedColor(setting("accent", "theme"))
  // See-through body: 1 is solid. Text and controls stay fully opaque.
  readonly property real bodyAlpha: Model.bodyAlpha(setting("opacity", 100))
  readonly property bool translucent: bodyAlpha < 0.995
  readonly property bool blurBehind: translucent && setting("blur", true) !== false
  readonly property bool shadowEnabled: setting("shadow", true) !== false
  readonly property bool idleHidden: setting("idle", "pill") === "hidden"
  readonly property real scaleFactor: Math.max(0.6, Math.min(2, Number(setting("scale", 1)) || 1))
  readonly property int topMargin: notch ? 0 : s(Number(setting("topMargin", 6)))
  readonly property bool reserveSpace: setting("reserveSpace", true) !== false
  readonly property string monitorSetting: String(setting("monitor", "primary"))
  // Where the island sits across the screen, as the fraction of the screen
  // width its center is at. Dragging the island sideways moves it and saves
  // the new place; the dragged value holds until shell.json comes back with
  // it, so the island never flicks to the old place in between.
  readonly property real savedPosition: Model.positionFraction(setting("position", "center"))
  property real dragPosition: -1
  readonly property real islandPosition: dragPosition >= 0 ? dragPosition : savedPosition
  onSettingsChanged: if (!slide.active) dragPosition = -1
  readonly property bool expandOnHover: setting("expandOnHover", false) === true
  readonly property string clockFormat: String(setting("clockFormat", "h:mm AP"))
  readonly property bool showVolume: setting("volume", true) !== false
  readonly property bool showBrightness: setting("brightness", true) !== false
  readonly property bool showCharging: setting("charging", true) !== false
  readonly property bool showTrackChange: setting("trackChange", true) !== false
  readonly property bool showRecording: setting("recording", true) !== false
  readonly property bool showMic: setting("mic", true) !== false
  // Match a real display cutout (MacBook notch): its size in pixels.
  readonly property var notchSize: ({
    w: Math.max(0, Number(setting("notchWidth", 0)) || 0),
    h: Math.max(0, Number(setting("notchHeight", 0)) || 0),
    r: Math.max(0, Number(setting("notchRadius", 0)) || 0)
  })
  readonly property string idleFace: {
    var f = String(setting("idleFace", "ticker"))
    return ["ticker", "clock", "lens", "none"].indexOf(f) !== -1 ? f : "ticker"
  }
  readonly property bool artworkTint: setting("visualizerColor", "accent") === "artwork"
  readonly property bool glowEnabled: setting("glow", false) === true
  readonly property int mediaLingerMs: Math.max(0, Number(setting("mediaLingerSeconds", 30))) * 1000

  property var disabledPlugins: []
  property bool configLoaded: false

  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/shell.json"
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      var cfg = Model.parseConfig(text())
      root.settings = Model.entryFor(cfg, root.pluginId)
      root.settlePending()
      root.disabledPlugins = Array.isArray(cfg.disabledPlugins) ? cfg.disabledPlugins : []
      root.configLoaded = true
    }
    onLoadFailed: {
      root.settings = ({})
      root.configLoaded = true
    }
  }

  // ------------------------------------------------------------------
  // Theme: Omarchy's shell tokens, plus the theme's green/yellow for the
  // charging and privacy tones the shell palette does not name.
  // ------------------------------------------------------------------
  property var themeColors: ({})

  FileView {
    id: themeColorsFile
    path: Commons.Color.currentThemePath + "/colors.toml"
    onLoaded: root.themeColors = Model.parseColors(text())
  }

  Connections {
    target: Commons.Color
    function onBackgroundChanged() { themeColorsFile.reload() }
    function onAccentChanged() { themeColorsFile.reload() }
  }

  readonly property color surface: blackBackground ? "#000000" : (pickedBody !== "" ? pickedBody : Commons.Color.background)
  readonly property color fg: lightBody ? "#1d1d1f" : (ownBody ? "#f5f5f7" : Commons.Color.foreground)
  readonly property color fgDim: Util.alpha(fg, 0.6)
  readonly property color accentColor: pickedAccent !== "" ? pickedAccent : Commons.Color.accent
  readonly property color urgentColor: Commons.Color.urgent
  readonly property color greenColor: themeColors.color2 || Commons.Color.accent
  readonly property color orangeColor: themeColors.color3 || Commons.Color.urgent
  readonly property color outline: blackBackground ? "transparent" : Util.alpha(fg, 0.1)
  // Obsidian body: lit a touch from above, deepening toward the lip, with a
  // hairline rim. All derived from the theme, all vector (stays crisp).
  readonly property color surfaceTop: Qt.tint(surface, Util.alpha(fg, blackBackground ? 0.05 : 0.055))
  readonly property color surfaceBottom: blackBackground ? "#000000" : Qt.darker(surface, lightBody ? 1.07 : 1.28)
  // What the body is actually painted with: the same shading, let through
  // by the opacity setting.
  readonly property color bodyTop: Util.alpha(surfaceTop, bodyAlpha)
  readonly property color bodyBottom: Util.alpha(surfaceBottom, bodyAlpha)
  function bodyAt(t) {
    var a = surfaceTop, b = surfaceBottom
    return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1)
  }
  readonly property color rim: Util.alpha(fg, lightBody ? 0.16 : (blackBackground ? 0.08 : (translucent ? 0.16 : 0.1)))
  // Numbers, time and icons in the theme's (Nerd) monospace; words in iA
  // Writer Quattro, which Omarchy ships and which sits well beside a mono.
  // "textFont": "theme" keeps everything in the theme font.
  readonly property string fontFamily: Style.font.family
  readonly property string textFamily: {
    var t = String(setting("textFont", "iA Writer Quattro V"))
    return t === "theme" ? Style.font.family : t
  }

  function s(px) { return Math.round(Style.space(px) * scaleFactor) }

  // Device pixel grid (1.25 on a 125% display).
  readonly property real dpr: win.devicePixelRatio > 0 ? win.devicePixelRatio : 1
  function snap(v) { return Math.round(v * dpr) / dpr }

  // Content appears only once the shape has (nearly) reached the new size,
  // so a view is never drawn cut off by a shape still growing towards it.
  readonly property bool shapeSettled: Math.abs(stage.w - s(viewSize.w)) < s(18)
    && Math.abs(stage.h - s(viewSize.h)) < s(12)
  function showing(name) { return view === name && shapeSettled && !slim }

  // A view already up can stay up while the shape only has to come in
  // around it (a row cleared from the inbox): nothing of it is cut off, and
  // a blink there would hide the row turning to dust.
  readonly property bool shapeRoomy: stage.w > s(viewSize.w) - s(18) && stage.h > s(viewSize.h) - s(12)
  property string heldView: ""
  onShapeSettledChanged: if (shapeSettled) heldView = view
  onViewChanged: {
    heldView = ""
    Qt.callLater(function() { if (root.shapeSettled) root.heldView = root.view })
  }
  readonly property bool shapeHeld: shapeSettled
    || (view === "inbox-expanded" && heldView === view && shapeRoomy)
  function holding(name) { return view === name && !slim && shapeHeld }

  // ------------------------------------------------------------------
  // Shape settings: how round the corners are, how thick the resting
  // island is, and whether it moves like a liquid.
  // ------------------------------------------------------------------
  readonly property real roundness: {
    var n = Number(setting("corners", 50))
    return isFinite(n) ? Math.max(0, Math.min(100, n)) : 50
  }
  // The cards inside the island and the side panel follow the same dial.
  readonly property real innerRadius: s(10 * Model.innerRadius(11, roundness)) / 10
  // "thin" and "hairline": the resting island is a line of light, and
  // thickens into the pill as the pointer comes near. Not around a real
  // camera cutout, which it could not hide.
  readonly property string thickness: {
    var t = String(setting("thickness", "regular"))
    return Model.thinHeight(t) > 0 && !(notchSize.w > 0) ? t : "regular"
  }
  readonly property bool thin: thickness !== "regular"
  // How wide the collapsed island is ("collapsedWidth"). A real camera
  // cutout decides that by itself.
  readonly property real restWidth: notchSize.w > 0 ? 0 : Model.restWidth(setting("collapsedWidth", undefined))
  // The pointer is on the island or in the strip around it (held a moment
  // after it leaves, so brushing past the edge does not make it flutter).
  property bool near: false
  readonly property bool nearNow: thin && (sensorHover.hovered || islandHover.hovered)
  onNearNowChanged: {
    if (nearNow) { nearLinger.stop(); near = true }
    else nearLinger.restart()
  }
  onThinChanged: if (!thin) near = false
  Timer { id: nearLinger; interval: 550; onTriggered: root.near = false }
  readonly property bool slim: Model.isSlim(view, thickness, near || userExpanded)
  readonly property bool liquid: setting("liquid", true) !== false && Style.duration(100) > 0

  // A flash of the island's light: a notification arrived that shows no
  // banner (the "banners" setting is "flash").
  property real flashLevel: 0
  property color flashTone: accentColor
  function flash(urgent) {
    flashTone = urgent ? urgentColor : accentColor
    edgeSweep++
    flashAnim.restart()
  }
  SequentialAnimation {
    id: flashAnim
    loops: 3
    NumberAnimation { target: root; property: "flashLevel"; to: 1; duration: 150; easing.type: Easing.OutCubic }
    NumberAnimation { target: root; property: "flashLevel"; to: 0; duration: 430; easing.type: Easing.InOutSine }
  }

  // The mode you are in (work, personal, play), if any.
  readonly property string mode: notifications.mode
  readonly property var modeInfo: Model.modeInfo(mode)
  readonly property var modeMuted: notifications.modeMuted
  function setMode(name) { notifications.setMode(name) }
  function muteInMode(app) { notifications.muteInMode(mode, app, true) }
  function unmuteInMode(name, app) { notifications.muteInMode(name, app, false) }
  function f(px) { return Math.max(6, Math.round(px * Style.fontScale * scaleFactor)) }

  // Nothing announces itself for the first moments after (re)load, so the
  // initial volume/brightness/battery reads do not pop HUDs.
  property bool ready: false
  Timer { interval: 2500; running: true; onTriggered: root.ready = true }

  // ------------------------------------------------------------------
  // Media (MPRIS)
  // ------------------------------------------------------------------
  readonly property var players: Mpris.players ? Mpris.players.values : []
  property string currentPlayerKey: ""
  property int playerTick: 0
  readonly property var player: { playerTick; return Model.pickPlayer(players, currentPlayerKey) }

  // Remember what is on screen so the choice survives a pause. Deferred so
  // the write does not land inside the evaluation of `player` itself.
  onPlayerChanged: Qt.callLater(function() {
    if (root.player) root.currentPlayerKey = Model.playerKey(root.player)
  })

  Instantiator {
    model: root.players
    delegate: Connections {
      required property var modelData
      target: modelData
      function onIsPlayingChanged() {
        // A player that starts playing takes over the island, unless it is
        // only a poorer copy of a song another player already shows.
        if (modelData.isPlaying && Model.candidates(root.players).indexOf(modelData) !== -1)
          root.currentPlayerKey = Model.playerKey(modelData)
        root.playerTick++
      }
      function onTrackTitleChanged() { root.playerTick++ }
      function onTrackArtistChanged() { root.playerTick++ }
    }
  }

  // Demo data (IPC `demo`) stands in for live sources so every state can be
  // previewed without a player running.
  property var demo: null
  readonly property var demoMedia: demo && demo.media ? demo.media : null
  readonly property bool demoOwnsMedia: !!demo && demo.media !== undefined

  readonly property bool hasMedia: demoOwnsMedia ? demoMedia !== null : player !== null
  readonly property bool mediaPlaying: demoMedia ? demoMedia.playing === true : (player ? player.isPlaying : false)
  readonly property string mediaTitle: demoMedia ? demoMedia.title : (player ? (player.trackTitle || "") : "")
  readonly property string mediaArtist: demoMedia ? demoMedia.artist : (player ? (player.trackArtist || "") : "")
  readonly property string mediaArt: demoMedia ? (demoMedia.art || "") : (player ? (player.trackArtUrl || "") : "")
  readonly property real mediaLength: demoMedia ? demoMedia.length
    : (player && player.lengthSupported ? player.length : 0)
  readonly property bool mediaCanSeek: !demoMedia && !!player && player.canSeek && player.positionSupported
  readonly property bool mediaCanNext: demoMedia ? true : (!!player && player.canGoNext)
  readonly property bool mediaCanPrevious: demoMedia ? true : (!!player && player.canGoPrevious)
  property real mediaPosition: 0

  // Keep the activity up for a while after pausing, like iOS does, so a
  // quick pause does not make the island collapse and re-open.
  property bool mediaLinger: false
  onMediaPlayingChanged: {
    if (!mediaPlaying && hasMedia && mediaLingerMs > 0) {
      mediaLinger = true
      lingerTimer.restart()
    }
  }
  Timer { id: lingerTimer; interval: root.mediaLingerMs; onTriggered: root.mediaLinger = false }

  // MPRIS position is not pushed; poll it while something shows it.
  Timer {
    interval: 500
    repeat: true
    running: root.hasMedia && (root.view === "media-expanded" || root.sideOut)
    triggeredOnStart: true
    onTriggered: {
      if (root.demoMedia) {
        if (root.demoMedia.playing) root.mediaPosition = (root.mediaPosition + 0.5) % Math.max(1, root.mediaLength)
      } else if (root.player && root.player.positionSupported) {
        root.player.positionChanged()
        root.mediaPosition = root.player.position
      }
    }
  }

  function updateDemo(mutator) {
    var next = JSON.parse(JSON.stringify(root.demo || {}))
    mutator(next)
    root.demo = next
  }

  function mediaToggle() {
    if (demoMedia) updateDemo(function(d) { d.media.playing = !d.media.playing })
    else if (player && player.canTogglePlaying) player.togglePlaying()
  }

  function mediaNext() {
    if (demoMedia) root.mediaPosition = 0
    else if (player && player.canGoNext) player.next()
  }

  function mediaPrevious() {
    if (demoMedia) root.mediaPosition = 0
    else if (player && player.canGoPrevious) player.previous()
  }

  function mediaSeek(fraction) {
    if (!mediaCanSeek || mediaLength <= 0) return
    var target = Math.max(0, Math.min(1, fraction)) * mediaLength
    player.position = target
    mediaPosition = target
  }

  // Track change → brief now-playing card. Debounced because players send
  // title and artist as separate updates.
  readonly property string trackSignature: mediaTitle + "\u0001" + mediaArtist
  property string shownTrack: ""
  onTrackSignatureChanged: trackDebounce.restart()

  Timer {
    id: trackDebounce
    interval: 450
    onTriggered: {
      var sig = root.trackSignature
      if (sig === root.shownTrack) return
      root.shownTrack = sig
      if (root.ready && root.showTrackChange && root.mediaPlaying && root.mediaTitle !== "" && !root.userExpanded)
        root.showHud({ layout: "track", duration: 3200 })
    }
  }

  // ------------------------------------------------------------------
  // Audio (PipeWire): output volume HUD and microphone privacy activity
  // ------------------------------------------------------------------
  readonly property var sink: Pipewire.defaultAudioSink
  PwObjectTracker { objects: root.sink ? [root.sink] : [] }

  readonly property real volume: sink && sink.audio ? sink.audio.volume : 0
  readonly property bool muted: sink && sink.audio ? sink.audio.muted : false
  onVolumeChanged: volumeHud()
  onMutedChanged: volumeHud()

  function volumeHud() {
    if (!ready || !showVolume || !sink) return
    showHud({
      key: "volume",
      layout: "progress",
      icon: Model.volumeIcon(volume, muted),
      value: muted ? 0 : volume,
      valueText: muted ? "Mute" : Math.round(volume * 100) + "%",
      color: muted ? fgDim : fg,
      duration: 1500
    })
  }

  function adjustVolume(delta) {
    if (!sink || !sink.audio || delta === 0) return
    sink.audio.muted = false
    sink.audio.volume = Math.max(0, Math.min(1, sink.audio.volume + (delta > 0 ? 0.05 : -0.05)))
  }

  readonly property var pwNodes: Pipewire.nodes ? Pipewire.nodes.values : []
  readonly property bool micActive: {
    for (var i = 0; i < pwNodes.length; i++)
      if (Model.isMicStream(pwNodes[i])) return true
    return false
  }

  // ------------------------------------------------------------------
  // Power (UPower): charging and low-battery HUDs
  // ------------------------------------------------------------------
  readonly property var battery: UPower.displayDevice
  readonly property bool hasBattery: !!(battery && battery.isPresent)
  readonly property real batteryLevel: hasBattery ? Model.clamp01(battery.percentage) : 0
  readonly property bool charging: hasBattery && battery.state !== UPowerDeviceState.Discharging
    && battery.state !== UPowerDeviceState.Empty && battery.state !== UPowerDeviceState.Unknown

  onChargingChanged: {
    if (!ready || !showCharging || !charging) return
    edgeSweep++
    showHud({
      key: "power",
      layout: "label",
      label: "Charging",
      icon: Model.batteryIcon(batteryLevel, true),
      valueText: Model.percentText(batteryLevel),
      color: greenColor,
      duration: 2600
    })
  }

  property real lastBatteryLevel: -1
  onBatteryLevelChanged: {
    var previous = lastBatteryLevel
    lastBatteryLevel = batteryLevel
    if (!ready || !showCharging || charging || previous < 0) return
    var crossed = (previous > 0.2 && batteryLevel <= 0.2) || (previous > 0.1 && batteryLevel <= 0.1)
    if (!crossed) return
    showHud({
      key: "power",
      layout: "label",
      label: "Low Battery",
      icon: Model.batteryIcon(batteryLevel, false),
      valueText: Model.percentText(batteryLevel),
      color: urgentColor,
      duration: 3500
    })
  }

  // ------------------------------------------------------------------
  // Backlight: sysfs does not notify, so poll the one small file.
  // ------------------------------------------------------------------
  property string backlightDir: ""
  property int brightnessMax: 0
  property real brightness: -1

  Process {
    id: backlightProbe
    running: true
    command: ["sh", "-c", "for d in /sys/class/backlight/*; do [ -r \"$d/brightness\" ] && echo \"$d\" && cat \"$d/max_brightness\" && break; done"]
    stdout: StdioCollector {
      onStreamFinished: {
        var lines = String(text || "").trim().split("\n")
        if (lines.length < 2) return
        root.brightnessMax = parseInt(lines[1], 10) || 0
        root.backlightDir = lines[0]
      }
    }
  }

  FileView {
    id: brightnessFile
    path: root.backlightDir ? root.backlightDir + "/brightness" : ""
    blockLoading: true
  }

  Timer {
    interval: 350
    repeat: true
    running: root.backlightDir !== "" && root.brightnessMax > 0 && root.showBrightness
    onTriggered: {
      brightnessFile.reload()
      var raw = parseInt(brightnessFile.text(), 10)
      if (isNaN(raw)) return
      var level = Model.clamp01(raw / root.brightnessMax)
      var previous = root.brightness
      root.brightness = level
      if (previous < 0 || Math.abs(level - previous) < 0.001 || !root.ready) return
      root.showHud({
        key: "brightness",
        layout: "progress",
        icon: Model.brightnessIcon(level),
        value: level,
        valueText: Math.round(level * 100) + "%",
        color: root.fg,
        duration: 1500
      })
    }
  }

  // ------------------------------------------------------------------
  // Screen recording (gpu-screen-recorder, which Omarchy's capture uses)
  // ------------------------------------------------------------------
  property bool recording: false
  property int recordingElapsed: 0

  Process {
    id: recordingProbe
    command: ["sh", "-c", "p=$(pgrep -of '^gpu-screen-recorder') && ps -o etimes= -p \"$p\""]
    stdout: StdioCollector {
      onStreamFinished: {
        if (root.demo && root.demo.recording !== undefined) return
        var elapsed = parseInt(String(text || "").trim(), 10)
        root.recording = !isNaN(elapsed)
        if (!isNaN(elapsed)) root.recordingElapsed = elapsed
      }
    }
  }

  Timer {
    interval: 2000
    repeat: true
    running: root.showRecording
    triggeredOnStart: true
    onTriggered: if (!recordingProbe.running) recordingProbe.running = true
  }

  Timer {
    interval: 1000
    repeat: true
    running: root.recordingActivity
    onTriggered: root.recordingElapsed++
  }

  // Same command the bar's recording indicator runs.
  function stopRecording() {
    if (demo && demo.recording !== undefined) {
      updateDemo(function(d) { d.recording = false })
      collapse()
      return
    }
    Quickshell.execDetached(["omarchy-capture-screenrecording", "--stop-recording"])
    collapse()
    recordingRecheck.restart()
  }

  Timer {
    id: recordingRecheck
    interval: 900
    onTriggered: if (!recordingProbe.running) recordingProbe.running = true
  }

  // ------------------------------------------------------------------
  // Takeovers: the island replaces Omarchy's notification service and its
  // on-screen display (the volume, brightness, microphone, keyboard light,
  // power and download popups at the bottom of the screen).
  //
  // Only one program can own each, so on first run the island disables the
  // Omarchy plugin (leaving a marker so it knows it did), and does the job
  // itself once that plugin has let go. Setting "notifications": false or
  // "osd": false, or disabling/removing this plugin, gives the job back.
  // ------------------------------------------------------------------
  readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/omarchy/dynamic-island"
  readonly property bool wantsNotifications: setting("notifications", true) !== false
  readonly property bool wantsOsd: setting("osd", true) !== false
  readonly property bool omarchyNotificationsOff: disabledPlugins.indexOf("omarchy.notifications") !== -1
  readonly property bool omarchyOsdOff: disabledPlugins.indexOf("omarchy.osd") !== -1
  property bool notificationsReady: false
  property bool osdReady: false
  property var takeoverRequested: ({})

  onWantsNotificationsChanged: syncTakeovers()
  onOmarchyNotificationsOffChanged: syncTakeovers()
  onWantsOsdChanged: syncTakeovers()
  onOmarchyOsdOffChanged: syncTakeovers()
  onConfigLoadedChanged: {
    syncTakeovers()
    fillDefaultSettings()
    syncKeybind()
    syncBlur(false)
  }

  function syncTakeovers() {
    if (!configLoaded) return
    syncTakeover("notifications", wantsNotifications, omarchyNotificationsOff)
    syncTakeover("osd", wantsOsd, omarchyOsdOff)
    if (!(wantsNotifications && omarchyNotificationsOff)) notificationsReady = false
    if (!(wantsOsd && omarchyOsdOff)) osdReady = false
    takeoverReadyTimer.restart()
  }

  // `name` is both the Omarchy plugin (omarchy.<name>) and the marker file.
  function syncTakeover(name, wants, off) {
    if (wants === off || takeoverRequested[name]) return
    takeoverRequested[name] = true
    var args = ["sh", stateDir + "/" + name + "-takeover", "omarchy." + name]
    if (wants)
      Quickshell.execDetached(["sh", "-c",
        "mkdir -p \"$(dirname \"$1\")\" && touch \"$1\" && \"$OMARCHY_PATH/bin/omarchy-plugin-disable\" \"$2\""].concat(args))
    else
      // Only hand back what this plugin took.
      Quickshell.execDetached(["sh", "-c",
        "[ -f \"$1\" ] && \"$OMARCHY_PATH/bin/omarchy-plugin-enable\" \"$2\" && rm -f \"$1\""].concat(args))
  }

  // Give Omarchy's plugins a moment to let go after a reload.
  Timer {
    id: takeoverReadyTimer
    interval: 1500
    onTriggered: {
      root.notificationsReady = root.wantsNotifications && root.omarchyNotificationsOff
      root.osdReady = root.wantsOsd && root.omarchyOsdOff
    }
  }

  // ------------------------------------------------------------------
  // Settings in place: every setting the island's entry in shell.json lacks
  // is written there with its default, so people change values instead of
  // looking keys up. Values already there are never touched.
  // ------------------------------------------------------------------
  // shell.json is only ever written by Omarchy's shell (in-process, atomic):
  // this merges `changes` into the plugin's current entry and hands the whole
  // entry to shell.updateEntryInline, which replaces it.
  function saveSettings(changes) {
    if (!shell || typeof shell.updateEntryInline !== "function") return false
    var next = {}
    for (var k in settings) if (k !== "id") next[k] = settings[k]
    for (var c in changes) next[c] = changes[c]
    return shell.updateEntryInline(pluginId, next)
  }

  onShellChanged: fillDefaultSettings()

  function fillDefaultSettings() {
    if (!configLoaded) return
    var missing = Model.missingSettings(settings)
    if (missing.length === 0) return
    var changes = {}
    for (var i = 0; i < missing.length; i++) changes[missing[i]] = Model.defaultSettings[missing[i]]
    saveSettings(changes)
  }

  // ------------------------------------------------------------------
  // Frosted glass: with a see-through body ("opacity" under 100, "blur" on)
  // Hyprland blurs what is behind the island. The rule lives only in the
  // running compositor, nothing is written to the Hyprland config: it is
  // made once, switched on and off with the settings, and made again after
  // Hyprland reloads its config, which forgets it. Only pixels more solid
  // than the body's faintest setting are blurred behind, so the soft shadow
  // and the empty strip around the island stay clear.
  // ------------------------------------------------------------------
  function syncBlur(forget) {
    if (!configLoaded) return
    Quickshell.execDetached(["hyprctl", "eval",
      (forget ? "_G.dynamic_island_glass = nil\n_G.dynamic_island_side = nil\n_G.dynamic_island_blur = nil\n" : "") +
      // The side panel slides in by itself: Hyprland leaves its layer be.
      "if not _G.dynamic_island_side then\n" +
      "  _G.dynamic_island_side = hl.layer_rule({ match = { namespace = '^dynamic-island-side$' }, no_anim = true, animation = 'none' })\n" +
      "end\n" +
      // An earlier version's rule, which knew the island only.
      "if _G.dynamic_island_blur then _G.dynamic_island_blur:set_enabled(false); _G.dynamic_island_blur = nil end\n" +
      "local on = " + (blurBehind ? "true" : "false") + "\n" +
      "if not _G.dynamic_island_glass then\n" +
      "  if not on then return end\n" +
      "  _G.dynamic_island_glass = hl.layer_rule({ match = { namespace = '^dynamic-island(-side)?$' }, blur = true, ignore_alpha = 0.28 })\n" +
      "end\n" +
      "_G.dynamic_island_glass:set_enabled(on)"])
  }

  onBlurBehindChanged: syncBlur(false)

  Timer { id: blurResync; interval: 500; onTriggered: root.syncBlur(true) }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event && String(event.name) === "configreloaded") blurResync.restart()
    }
  }

  // ------------------------------------------------------------------
  // Keybinding: the "keybind" setting (SUPER + ALT + I) toggles
  // reserveSpace. It lives in a marked block in ~/.config/hypr/bindings.lua.
  // A key something else already uses is left alone, "keybind": false
  // drops it, and disabling/removing the plugin removes the block.
  // ------------------------------------------------------------------
  readonly property string bindingsFile: Quickshell.env("HOME") + "/.config/hypr/bindings.lua"
  readonly property string keybind: {
    var k = setting("keybind", Model.defaultSettings.keybind)
    return k === false ? "" : String(k).trim()
  }
  // Shell snippets for the file in $1 and plugin id $2. Edits are written to
  // a new file beside it and renamed over it, and a bindings.lua that is a
  // symlink or not a regular file is left alone.
  readonly property string bindingsGuard: "[ -f \"$1\" ] && [ ! -L \"$1\" ] || exit 0; "
  // Replace the file with stdin, atomically.
  readonly property string bindingsReplace:
    "t=$(mktemp \"$1.island.XXXXXX\") || exit 1; cat > \"$t\" && chmod --reference=\"$1\" \"$t\" " +
    "&& mv -f \"$t\" \"$1\" || rm -f \"$t\"; "
  readonly property string removeBindingsBlock:
    bindingsGuard +
    "grep -qxF -e \"-- BEGIN $2\" \"$1\" || exit 0; " +
    "sed \"/^-- BEGIN $2\\$/,/^-- END $2\\$/d\" \"$1\" | { " + bindingsReplace + "}; true"

  onKeybindChanged: syncKeybind()

  function syncKeybind() {
    if (!configLoaded) return
    var parsed = Model.parseKeybind(keybind)
    if (!parsed) {
      Quickshell.execDetached(["sh", "-c", removeBindingsBlock, "sh", bindingsFile, pluginId])
      return
    }
    var bind = "o.bind(\"" + keybind + "\", \"Toggle island reserved space\", " +
               "\"omarchy-shell dynamic-island reserveSpace toggle\")"
    var block = [
      "-- BEGIN " + pluginId,
      "-- Added by the " + pluginId + " plugin and removed with it. Change the key",
      "-- with \"keybind\" in its entry in ~/.config/omarchy/shell.json.",
      bind,
      "-- END " + pluginId
    ].join("\n")
    // $1 file, $2 id, $3 block, $4 bind line, $5 mask, $6 key. Only check for
    // a clash when our block doesn't already hold this key, since Hyprland
    // lists our own binding too.
    Quickshell.execDetached(["sh", "-c",
      bindingsGuard +
      "[ \"$(sed -n \"/^-- BEGIN $2\\$/,/^-- END $2\\$/p\" \"$1\")\" = \"$3\" ] && exit 0; " +
      "if ! grep -qxF -e \"$4\" \"$1\" && hyprctl binds -j 2>/dev/null | jq -e --argjson m \"$5\" --arg k \"$6\" " +
      "'any(.[]; .modmask == $m and (.key | ascii_downcase) == ($k | ascii_downcase))' >/dev/null; then " +
      "  (" + removeBindingsBlock + "); exit 0; fi; " +
      "{ sed \"/^-- BEGIN $2\\$/,/^-- END $2\\$/d\" \"$1\" | sed -e :a -e '/^\\n*$/{$d;N;ba' -e '}'; " +
      "echo; printf '%s\\n' \"$3\"; } | { " + bindingsReplace + "}",
      "sh", bindingsFile, pluginId, block, bind, String(parsed.mask), parsed.key])
  }

  // The shell destroys this object on reloads and restarts too, so only act
  // if, a few seconds later, the plugin is really gone from shell.json. Then
  // hand back everything the island took over and remove its keybinding.
  // The shell can be mid-reload right then, so re-enabling is retried, and a
  // marker goes once its plugin is no longer listed as disabled.
  Component.onDestruction: Quickshell.execDetached(["sh", "-c",
    "sleep 4; c=\"$HOME/.config/omarchy/shell.json\"; " +
    "jq -e --arg id \"$1\" '.plugins[]? | select(.id == $id)' \"$c\" >/dev/null 2>&1 && exit 0; " +
    "for t in notifications osd; do " +
    "  [ -f \"$2/$t-takeover\" ] || continue; " +
    "  for try in 1 2 3; do \"$OMARCHY_PATH/bin/omarchy-plugin-enable\" \"omarchy.$t\" >/dev/null 2>&1 && break; sleep 2; done; " +
    "  sleep 1; jq -e --arg p \"omarchy.$t\" '(.disabledPlugins // []) | index($p)' \"$c\" >/dev/null 2>&1 " +
    "    || rm -f \"$2/$t-takeover\"; " +
    "done; " +
    "set -- \"$3\" \"$1\"; " + removeBindingsBlock,
    "sh", pluginId, stateDir, bindingsFile])

  // Omarchy's `omarchy osd` and every script that calls it land here while
  // the island owns the OSD. Volume comes from PipeWire already, so its
  // popups are dropped; the rest show as island HUDs.
  function showOsd(payloadJson) {
    var payload
    try { payload = JSON.parse(payloadJson || "{}") } catch (e) { return }
    var next = Model.osdHud(payload, { volume: showVolume && !sink, brightness: showBrightness })
    if (!next) return
    next.color = next.dim ? fgDim : fg
    showHud(next)
  }

  IpcHandler {
    target: "osd"
    enabled: root.osdReady
    function show(payloadJson: string): string { root.showOsd(payloadJson); return "ok" }
    function close(): string {
      if (root.hud && ["osd", "volume", "brightness"].indexOf(root.hud.key) !== -1) root.hud = null
      return "ok"
    }
    function state(): string { return root.hud ? "open" : "closed" }
    function ping(): string { return "ok" }
  }

  Notifications {
    id: notifications
    island: root
    active: root.notificationsReady
  }

  // Omarchy's reminders, asked for only while the side panel is out.
  Reminders {
    id: reminderSource
    active: root.sideOut
  }
  readonly property var reminders: reminderSource.list
  function refreshReminders() { reminderSource.refresh() }

  readonly property var notification: notifications.current
  readonly property int notificationsPending: notifications.pending
  readonly property var inbox: notifications.inbox
  readonly property bool showInbox: setting("inbox", true) !== false
  // The inbox as rows: apps with several notifications waiting are stacked
  // until opened.
  readonly property bool groupNotifications: setting("groupNotifications", true) !== false
  property var inboxExpanded: ({})
  readonly property var inboxRows: Model.inboxRows(inbox, groupNotifications, inboxExpanded)

  function toggleGroup(app) {
    var next = {}
    var open = Object.keys(inboxExpanded)
    for (var i = 0; i < open.length; i++) next[open[i]] = true
    if (Object.prototype.hasOwnProperty.call(next, app)) delete next[app]
    else next[app] = true
    inboxExpanded = next
  }

  // Do Not Disturb and muted apps, for the inbox header and the settings.
  readonly property bool doNotDisturb: notifications.doNotDisturb
  readonly property string dndMode: notifications.dndMode
  readonly property double dndUntil: notifications.dndUntil
  readonly property var mutedApps: notifications.muted
  function setDnd(mode) { notifications.setDndMode(mode) }
  function muteApp(app, mode) { notifications.mute(app, mode) }
  function unmuteApp(app) { notifications.unmute(app) }
  function notificationDismissApp(app) {
    notifications.dismissApp(app)
    if (inboxOpen && inbox.length === 0) collapse()
  }
  // Banners keep what they say to themselves while the screen is shared.
  readonly property bool previewsHidden: Model.previewsHidden(
    Model.previewsSetting(String(setting("previews", "always")), mode), recordingActivity)

  function notificationOpen(key) {
    notifications.open(key)
    if (inboxOpen && inbox.length === 0) collapse()
  }

  function notificationDismiss(key) {
    notifications.dismiss(key)
    if (inboxOpen && inbox.length === 0) collapse()
  }
  // Put aside for a while ("snoozeMinutes"), then back in the list.
  readonly property var snoozed: notifications.snoozed
  function notificationSnooze(key) {
    notifications.snooze(key, setting("snoozeMinutes", 60))
    if (inboxOpen && inbox.length === 0) collapse()
  }
  function notificationSnoozeApp(app) {
    notifications.snoozeApp(app, setting("snoozeMinutes", 60))
    if (inboxOpen && inbox.length === 0) collapse()
  }
  function wakeSnoozed() { notifications.wakeSnoozed(true) }

  function notificationAction(key, id) { notifications.invokeAction(key, id) }

  function notificationClearAll() {
    notifications.clearAll()
    collapse()
  }

  // Opens the list of waiting notifications (bell click, or Omarchy's
  // notification-history keybind).
  function openInbox() {
    hud = null
    settingsOpen = false
    inboxOpen = true
    userExpanded = true
    if (!hovered) {
      collapseTimer.interval = 8000
      collapseTimer.restart()
    }
  }

  // An icon URL that will actually load, or "" for the glyph fallback.
  // Quickshell hands appIcon over as image://icon/<name> even when the theme
  // has no such icon (which renders as a magenta checkerboard), so theme
  // names are checked before use.
  function themedIcon(name) {
    var n = String(name || "")
    if (!n) return ""
    if (n.charAt(0) === "/") return "file://" + n
    return Quickshell.iconPath(n, true) || ""
  }

  function notificationIcon(entry) {
    if (!entry || entry.glyph) return ""
    var image = String(entry.image || "")
    if (image) {
      if (image.charAt(0) === "/") return "file://" + image
      if (image.indexOf("image://icon/") === 0) return themedIcon(image.substring(13))
      return image
    }
    var icon = String(entry.appIcon || "")
    if (icon.indexOf("image://icon/") === 0) icon = icon.substring(13)
    if (icon.indexOf("file://") === 0 || (icon.indexOf("://") !== -1 && icon.indexOf("image://icon/") !== 0)) return icon
    var themed = themedIcon(icon)
    if (themed) return themed
    var desktop = entry.desktopEntry ? DesktopEntries.byId(entry.desktopEntry) : null
    if (!desktop && entry.app) desktop = DesktopEntries.heuristicLookup(entry.app)
    return desktop && desktop.icon ? themedIcon(desktop.icon) : ""
  }

  // ------------------------------------------------------------------
  // Timer, stopwatch, Bluetooth devices, calendar, script activities
  // ------------------------------------------------------------------
  Clocks { id: clockSource; island: root }
  Devices { island: root }
  Calendar { id: calendarSource; island: root }
  Activities { id: activitySource; island: root }

  readonly property var clocks: clockSource
  readonly property var calendar: calendarSource
  readonly property var activity: activitySource.current

  function endActivity(id) { activitySource.end(id, "") }

  // ---- calendar view
  property bool calendarOpen: false
  // The "add calendar" field. Kept here (not in the view) so the keyboard
  // grab below is derived from it and can never get out of step with it.
  property bool calendarAdding: false
  readonly property bool calendarTyping: calendarAdding && view === "calendar-expanded"

  function openCalendar() {
    hud = null
    settingsOpen = false
    inboxOpen = false
    outputsOpen = false
    calendarOpen = true
    userExpanded = true
    // No calendars yet: open straight into the field.
    calendarAdding = calendarSource.sources.length === 0
    if (!hovered) {
      collapseTimer.interval = 10000
      collapseTimer.restart()
    }
  }

  // Calendar links can also live in this plugin's shell.json entry
  // ("calendars"); the settings watcher picks the change up.
  function editCalendars(op, link) {
    var url = String(link)
    var list = (Array.isArray(settings.calendars) ? settings.calendars : []).filter(function(x) { return x !== url })
    if (op === "add") list.push(url)
    saveSettings({ calendars: list })
  }

  function addCalendar(link) {
    var l = String(link || "").trim()
    if (!l) return
    // Saved in the island's own file; the result (event count, or what went
    // wrong) is reported once the new link has actually been fetched.
    calendarSource.add(l)
  }

  function removeCalendar(link) { calendarSource.remove(link) }

  // "Paste" button: add whatever link is on the clipboard.
  Process {
    id: clipboardRead
    // Only the first 4 KiB: a link, not whatever else is on the clipboard.
    command: ["sh", "-c", "wl-paste --no-newline --type text 2>/dev/null | head -c 4096"]
    stdout: StdioCollector {
      onStreamFinished: {
        var link = String(text || "").trim().split(/\s+/)[0] || ""
        if (/^(https?|webcal):\/\//i.test(link) || /\.ics$/i.test(link)) {
          root.addCalendar(link)
          root.calendarAdding = false
        } else {
          root.showHud({ key: "calendar", layout: "label", label: "No calendar link copied", icon: "󰃭",
                         valueText: "", color: root.orangeColor, duration: 2200 })
        }
      }
    }
  }

  function addCalendarFromClipboard() {
    if (!clipboardRead.running) clipboardRead.running = true
  }

  function openLink(url) {
    Quickshell.execDetached(["xdg-open", String(url)])
    collapse()
  }

  // ------------------------------------------------------------------
  // Camera in use: any process holding a /dev/video* device open.
  // ------------------------------------------------------------------
  property bool cameraActive: false

  Process {
    id: cameraProbe
    command: ["sh", "-c", "find /proc/[0-9]*/fd -maxdepth 1 -lname '/dev/video*' -print -quit 2>/dev/null"]
    stdout: StdioCollector {
      onStreamFinished: {
        if (root.demo && root.demo.camera !== undefined) return
        root.cameraActive = String(text || "").trim() !== ""
      }
    }
  }

  Timer {
    interval: 3000
    repeat: true
    running: root.setting("camera", true) !== false
    triggeredOnStart: true
    onTriggered: if (!cameraProbe.running) cameraProbe.running = true
  }

  // ------------------------------------------------------------------
  // Media tint: the theme accent, or (visualizerColor: "artwork") the most
  // vivid color of the cover, like iOS. It colors the equalizer and glow.
  // ------------------------------------------------------------------
  ColorQuantizer {
    id: quantizer
    source: root.artworkTint && root.mediaArt ? root.mediaArt : ""
    depth: 3
    rescaleSize: 64
  }

  readonly property color mediaTint: {
    if (!artworkTint) return accentColor
    var best = null
    var bestScore = 0
    var colors = quantizer.colors || []
    for (var i = 0; i < colors.length; i++) {
      var c = colors[i]
      if (c.hsvValue < 0.35) continue
      var score = c.hsvSaturation * c.hsvValue
      if (score > bestScore) { best = c; bestScore = score }
    }
    return best && bestScore > 0.12 ? Qt.hsva(best.hsvHue, Math.max(0.45, best.hsvSaturation), Math.max(0.75, best.hsvValue), 1) : accentColor
  }

  // ------------------------------------------------------------------
  // Audio outputs ("Play on")
  // ------------------------------------------------------------------
  readonly property var audioOutputs: pwNodes.filter(function(n) { return n && n.isSink && !n.isStream && n.audio })
  property bool outputsOpen: false

  function openOutputs() { outputsOpen = true; userExpanded = true }
  function closeOutputs() { outputsOpen = false }

  function outputGlyph(node) {
    if (!node) return "󰓃"
    var id = (String(node.name || "") + " " + String(node.description || "")).toLowerCase()
    if (id.indexOf("bluez") !== -1 || id.indexOf("headphone") !== -1 || id.indexOf("headset") !== -1) return "󰋋"
    if (id.indexOf("hdmi") !== -1 || id.indexOf("displayport") !== -1) return "󰡁"
    return "󰓃"
  }

  // Output names usually share a long card prefix ("Raptor Lake-P/U/H cAVS
  // Speaker", "... HDMI / DisplayPort 1 Output"); drop the shared words.
  function outputLabel(node) {
    var name = String(node && (node.description || node.nickname || node.name) || "")
    var first = name.split(" ")[0]
    // Compare only against outputs from the same card (same first word), so
    // a Bluetooth headset in the list doesn't stop the trimming.
    var group = audioOutputs.map(function(n) { return String(n.description || n.nickname || n.name || "") })
      .filter(function(a) { return a.split(" ")[0] === first })
    if (group.length < 2) return name
    var words = name.split(" ")
    var common = 0
    while (common < words.length - 1 && group.every(function(a) {
      var w = a.split(" ")
      return w.length > common + 1 && w[common] === words[common]
    })) common++
    return words.slice(common).join(" ") || name
  }

  function selectOutput(node) {
    if (!node) return
    Pipewire.preferredDefaultAudioSink = node
    closeOutputs()
    showHud({
      key: "output", layout: "label",
      label: outputLabel(node),
      icon: outputGlyph(node), valueText: "Playing on", color: accentColor, duration: 1800
    })
  }

  // ------------------------------------------------------------------
  // Idle face: the glance ticker on the resting island.
  // ------------------------------------------------------------------
  SystemClock {
    id: idleClock
    precision: SystemClock.Minutes
  }

  // What the pill may show: the "idleShow" setting.
  readonly property var idleShow: Model.idleShow(setting("idleShow", undefined), idleFace)
  readonly property var alertCounts: Model.alertCounts(inbox)

  function toneColor(tone) {
    if (tone === "accent") return accentColor
    if (tone === "orange") return orangeColor
    if (tone === "urgent") return urgentColor
    if (tone === "green") return greenColor
    if (tone === "dim") return fgDim
    return ""
  }

  readonly property var idleItems: {
    var now = idleClock.date.getTime()
    var ampm = clockFormat.indexOf("AP") !== -1
    // Qt only gives 12-hour "h" when AM/PM is in the same format, so format
    // with it and drop the suffix: "10:57", not "22:57".
    var time = ampm ? Qt.formatDateTime(idleClock.date, "h:mm AP").replace(/\s*[AaPp][Mm]$/, "")
                    : Qt.formatDateTime(idleClock.date, "HH:mm")
    var next = calendar.next
    var festivals = calendar.todayAllDay
    var items = Model.idleItems(idleShow, {
      time: time,
      date: Qt.formatDateTime(idleClock.date, "ddd d"),
      battery: hasBattery ? { text: Model.batteryIcon(batteryLevel, charging) + " " + Model.percentText(batteryLevel),
                              tone: charging ? "green" : (batteryLevel <= 0.2 ? "urgent" : "") } : null,
      event: next && next.start - now < 12 * 3600000 && next.start > now ? Model.untilText(next.start, now) : "",
      festival: festivals.length > 0 ? festivals[0] : "",
      alerts: alertCounts,
      snoozed: notifications.doNotDisturb,
      mode: modeInfo
    })
    return items.map(function(item) {
      return { key: item.key, text: item.text, color: item.color || toneColor(item.tone),
               tail: item.tail || "", tailColor: toneColor(item.tailTone) }
    })
  }

  property int idleIndex: 0
  readonly property var idleItem: idleItems.length > 0 ? idleItems[idleIndex % idleItems.length] : null

  // Flip to the next glance every few seconds, but only while the island
  // is actually resting (no point animating under a live activity).
  Timer {
    interval: 5000
    repeat: true
    running: (root.view === "idle" || root.view === "idle-hover") && !root.slim && root.idleItems.length > 1
    onTriggered: root.idleIndex = (root.idleIndex + 1) % root.idleItems.length
  }

  TextMetrics {
    id: idleMetrics
    font.family: root.fontFamily
    font.pixelSize: root.f(12)
    font.bold: true
    text: root.idleItem ? root.idleItem.text + (root.idleItem.tail ? "   " + root.idleItem.tail : "") : ""
  }

  // ------------------------------------------------------------------
  // Edge light: what the lip of the island says about the current state.
  // ------------------------------------------------------------------
  readonly property var edgeState: {
    var v = view
    if (v === "hud-progress" && hud)
      return { tone: hud.color || fg, level: 0.95, progress: Math.max(0, Math.min(1, Number(hud.value) || 0)) }
    if (v === "timer" || (v === "clock-expanded" && clockSource.timerActive))
      return { tone: orangeColor, level: clockSource.timerPaused ? 0.35 : 0.95, progress: 1 - clockSource.timerProgress }
    if (v === "stopwatch" || v === "clock-expanded")
      return { tone: accentColor, level: clockSource.stopwatchRunning ? 0.8 : 0.3, pulse: clockSource.stopwatchRunning, period: 2000 }
    if (v.indexOf("recording") === 0)
      return { tone: urgentColor, level: 0.95, pulse: true, period: 1600 }
    if ((v === "activity" || v === "activity-expanded") && activity && activity.progress >= 0)
      return { tone: toneFor(activity.color), level: 0.95, progress: activity.progress }
    if (v === "activity" || v === "activity-expanded")
      return { tone: activity ? toneFor(activity.color) : accentColor, level: 0.8, pulse: true, period: 1800 }
    if (v === "media" || v === "hud-track" || v === "media-expanded")
      return { tone: mediaTint, level: mediaPlaying ? (v === "media-expanded" ? 0.6 : 0.9) : 0.25, pulse: mediaPlaying, period: 900 }
    if (v === "notification" || v === "notification-actions")
      return { tone: notification && notification.critical ? urgentColor : accentColor, level: 0.55 }
    if (v === "hud-label" && hud)
      return { tone: hud.color || accentColor, level: 0.85 }
    if (v === "mic")
      return { tone: cameraActive ? greenColor : orangeColor, level: 0.85, pulse: true, period: 2400 }
    if (v === "calendar")
      return { tone: accentColor, level: 0.85, pulse: true, period: 2400 }
    if (v === "inbox")
      return { tone: alertCounts.urgent > 0 ? urgentColor : accentColor, level: slim ? 0.9 : 0.6,
               pulse: slim, period: 2600 }
    if (v === "idle" || v === "idle-hover")
      return { tone: notifications.doNotDisturb && slim ? orangeColor : accentColor,
               level: v === "idle-hover" ? 0.6 : (slim ? 0.5 : 0.32) }
    return { tone: accentColor, level: 0.2 }
  }
  property int edgeSweep: 0

  // A bead of light runs along the lip when something arrives.
  onNotificationChanged: if (notification) edgeSweep++

  // ------------------------------------------------------------------
  // State
  // ------------------------------------------------------------------
  readonly property bool recordingActivity: showRecording
    && (demo && demo.recording !== undefined ? demo.recording === true : recording)
  readonly property bool mediaActivity: hasMedia && (mediaPlaying || mediaLinger || (demoMedia !== null))
  readonly property bool micActivity: showMic && (demo && demo.mic !== undefined ? demo.mic === true : micActive)
  readonly property bool inboxActivity: showInbox && inbox.length > 0
  readonly property bool timerActivity: clockSource.timerActive
  readonly property bool stopwatchActivity: clockSource.stopwatchActive
  readonly property bool scriptActivity: activitySource.current !== null
  readonly property bool calendarActivity: setting("calendar", true) !== false && calendarSource.soon

  readonly property var activityList: Model.activities({
    recording: recordingActivity,
    media: mediaActivity,
    mic: micActivity || (setting("camera", true) !== false && cameraActive),
    inbox: inboxActivity,
    timer: timerActivity,
    stopwatch: stopwatchActivity,
    activity: scriptActivity,
    calendar: calendarActivity
  })
  readonly property string primary: activityList.length > 0 ? activityList[0] : ""
  readonly property string secondary: activityList.length > 1 ? activityList[1] : ""

  property bool userExpanded: false
  property bool inboxOpen: false
  // The settings panel: the cog in an opened island's corner slides whatever
  // was showing out to the left and the panel in from the right.
  property bool settingsOpen: false
  // Just closed: the view coming back slides in from the left.
  property bool settingsLeaving: false
  Timer { id: settingsLeave; interval: 700; onTriggered: root.settingsLeaving = false }

  function openSettings() {
    hud = null
    settingsLeave.stop()
    settingsLeaving = false
    settingsOpen = true
    userExpanded = true
    if (!hovered) {
      collapseTimer.interval = 15000
      collapseTimer.restart()
    }
  }

  function closeSettings() {
    if (!settingsOpen) return
    settingsOpen = false
    settingsLeaving = true
    settingsLeave.restart()
  }

  function toggleSettings() {
    if (settingsOpen) closeSettings()
    else openSettings()
  }
  // ---- side panel: the island popped out and docked on the right edge.
  // It stays where it is put (the choice is saved), so it is a setting.
  // Docked, it is either out (showing, with the windows making room for it)
  // or tucked away at the screen edge, where the pointer brings it back.
  readonly property bool sideOpen: setting("sideOpen", false) === true
  readonly property bool sideTucked: setting("sideTucked", false) === true
  readonly property string sideState: Model.sideState(sideOpen, sideTucked)
  readonly property bool sideOut: sideState === "out"
  readonly property bool sideEdge: setting("sideEdge", true) !== false
  readonly property int sideWidth: Model.sideWidth(setting("sideWidth", undefined))
  readonly property bool sidePush: setting("sidePush", true) !== false
  readonly property string sideClock: Model.clockFace(setting("sideClock", "modern"))
  readonly property bool sideSeconds: setting("sideSeconds", true) !== false
  readonly property bool sideCalendar: setting("sideCalendar", true) !== false
  readonly property bool sideGame: setting("sideGame", true) !== false

  // open | hide | close | toggle | dock (see Model.sideNext).
  function sideDo(action) {
    var next = Model.sideNext(sideOpen, sideTucked, action)
    if (next.state === "out" && !sideOut) collapse()
    if (next.open !== sideOpen) changeSetting("sideOpen", next.open)
    if (next.tucked !== sideTucked) changeSetting("sideTucked", next.tucked)
  }
  function openSide() { sideDo("open") }
  function tuckSide() { sideDo("hide") }
  function closeSide() { sideDo("close") }
  function toggleSide() { sideDo("toggle") }

  // Which activity an opened island is about (the bubble's, when the
  // bubble was clicked).
  property string openFocus: ""
  property var hud: null
  readonly property bool hovered: islandHover.hovered
  // A control in the settings panel is being dragged: hold the island open
  // even if the pointer strays off it.
  property bool adjusting: false
  onAdjustingChanged: if (!adjusting && !hovered && userExpanded) {
    collapseTimer.interval = 1400
    collapseTimer.restart()
  }

  readonly property string view: Model.viewFor({
    userExpanded: userExpanded,
    settingsOpen: settingsOpen,
    inboxOpen: inboxOpen,
    outputsOpen: outputsOpen,
    calendarOpen: calendarOpen,
    focus: openFocus,
    hasMedia: hasMedia,
    recording: recordingActivity,
    hud: hud,
    notification: notification !== null,
    notificationActions: notification !== null && notification.actions.length > 0,
    primary: primary,
    idleHidden: idleHidden,
    hovered: hovered
  })
  // How tall the settings page showing wants the panel (SettingsView says).
  property real settingsHeight: 0
  readonly property var viewCounts: ({
    inbox: inbox.length,
    inboxHeight: Model.inboxListHeight(inboxRows),
    outputs: audioOutputs.length,
    settingsHeight: settingsHeight
  })
  // The view's size at full thickness, and what it is drawn at: a line
  // while the island is thin and the pointer is elsewhere.
  readonly property var viewSize: Model.restingSize(fullSize, view, thickness, near || userExpanded, restWidth)
  readonly property var fullSize: {
    // The resting pill grows to fit what the ticker is showing, so the
    // island breathes a little as the glances change.
    var unit = Style.spacing.scale * scaleFactor
    var text = idleFace === "ticker" || idleFace === "clock" ? idleMetrics.advanceWidth / unit : 0
    return Model.collapsedSize(Model.sizeFor(view, viewCounts, notchSize), view, restWidth, text)
  }
  function slotSize(name) {
    return Model.collapsedSize(Model.sizeFor(name, viewCounts, notchSize), name, restWidth, 0)
  }
  readonly property bool showBubble: secondary !== "" && !userExpanded && hud === null

  function showHud(next) {
    hud = next
    hudTimer.interval = Math.max(600, Number(next.duration) || 1600)
    hudTimer.restart()
  }

  Timer { id: hudTimer; onTriggered: root.hud = null }

  function expand() {
    hud = null
    userExpanded = true
    // Opened without the pointer on it (IPC, keybind): close on its own.
    if (!hovered) {
      collapseTimer.interval = 6000
      collapseTimer.restart()
    }
  }

  function collapse() {
    userExpanded = false
    settingsOpen = false
    settingsLeaving = false
    inboxOpen = false
    outputsOpen = false
    calendarOpen = false
    calendarAdding = false
    openFocus = ""
    collapseTimer.stop()
  }

  function toggleExpanded() {
    if (userExpanded) collapse()
    else expand()
  }

  // Leaving an opened island closes it, the way a notch shelf does.
  Timer {
    id: collapseTimer
    interval: 500
    onTriggered: if (!root.hovered && !root.calendarTyping && !root.adjusting) root.collapse()
  }

  Timer {
    id: hoverExpandTimer
    interval: 380
    onTriggered: if (root.hovered && !root.userExpanded) root.expand()
  }

  onHoveredChanged: {
    if (hovered) {
      collapseTimer.stop()
      if (expandOnHover) hoverExpandTimer.restart()
    } else {
      hoverExpandTimer.stop()
      if (userExpanded) {
        // Settings are easy to slip off while reaching for a control.
        collapseTimer.interval = settingsOpen ? 1400 : 500
        collapseTimer.restart()
      }
    }
  }

  function islandClicked(button) {
    if (button === Qt.MiddleButton) {
      if (hasMedia) mediaToggle()
      return
    }
    // The bell owns the pill when nothing else is live: open the inbox.
    if (!userExpanded && primary === "inbox") {
      openInbox()
      return
    }
    toggleExpanded()
  }

  // ------------------------------------------------------------------
  // Shell contract + IPC
  // ------------------------------------------------------------------
  readonly property bool opened: userExpanded

  function open(payloadJson) {
    var payload = {}
    try { payload = JSON.parse(payloadJson || "{}") } catch (e) {}
    if (payload && payload.title) toast(payload)
    else expand()
  }

  function close() { collapse() }
  function toggle() { toggleExpanded() }

  function toneFor(name) {
    var n = String(name || "")
    if (n === "" || n === "accent") return accentColor
    if (n === "green" || n === "success") return greenColor
    if (n === "orange" || n === "yellow" || n === "warning") return orangeColor
    if (n === "red" || n === "urgent" || n === "error") return urgentColor
    if (n === "foreground") return fg
    return n
  }

  function toast(payload) {
    showHud({
      key: "toast",
      layout: "toast",
      title: String(payload.title || ""),
      body: String(payload.body || ""),
      icon: String(payload.icon || ""),
      color: toneFor(payload.color),
      duration: Number(payload.duration) || 4000
    })
  }

  readonly property string demoCoverPath: Quickshell.env("HOME") + "/.local/state/omarchy/dynamic-island/demo-cover.png"
  property bool demoCoverReady: false
  Process {
    running: true
    command: ["test", "-f", root.demoCoverPath]
    onExited: function(code) { root.demoCoverReady = code === 0 }
  }

  function runDemo(kind) {
    // Switching demo data swaps the "current track"; that is not a real track
    // change, so mark it as already shown before the debounce looks at it.
    Qt.callLater(function() { root.shownTrack = root.trackSignature })
    // A demo cover if one has been made (the showcase does), else the
    // current wallpaper stands in for album art.
    var art = demoCoverReady ? demoCoverPath : Quickshell.env("HOME") + "/.local/state/omarchy/current/background"
    var media = { playing: true, title: "Midnight City", artist: "M83", art: "file://" + art, length: 243 }
    if (kind === "reminders") {
      reminderSource.showSample(true)
    } else if (kind === "off") {
      reminderSource.showSample(false)
      demo = null; hud = null; collapse(); recordingProbe.running = true; cameraProbe.running = true
      clocks.cancelTimer(); clocks.resetStopwatch(); activitySource.end("demo", ""); calendarSource.refresh()
    } else if (kind === "media") {
      demo = { media: media }; mediaPosition = 71
    } else if (kind === "paused") {
      media.playing = false; demo = { media: media }; mediaPosition = 71
    } else if (kind === "recording") {
      demo = { recording: true }; recordingElapsed = 42
    } else if (kind === "mic") {
      demo = { mic: true }
    } else if (kind === "split") {
      demo = { media: media, recording: true }; recordingElapsed = 42; mediaPosition = 71
    } else if (kind === "expanded") {
      demo = { media: media }; mediaPosition = 71; expand()
    } else if (kind === "recording-expanded") {
      demo = { media: media, recording: true }; recordingElapsed = 42; mediaPosition = 71; expand()
    } else if (kind === "idle-expanded") {
      demo = { media: null, recording: false, mic: false }; expand()
    } else if (kind === "settings") {
      openSettings()
    } else if (kind === "volume" || kind.indexOf("volume:") === 0) {
      var vol = kind.indexOf(":") > 0 ? Math.max(0, Math.min(100, parseInt(kind.split(":")[1], 10) || 0)) / 100 : 0.62
      showHud({ layout: "progress", icon: Model.volumeIcon(vol, false), value: vol, valueText: Math.round(vol * 100) + "%", color: fg, duration: 1600 })
    } else if (kind === "brightness") {
      showHud({ layout: "progress", icon: Model.brightnessIcon(0.8), value: 0.8, valueText: "80%", color: fg, duration: 2500 })
    } else if (kind === "charging") {
      showHud({ layout: "label", label: "Charging", icon: Model.batteryIcon(0.8, true), valueText: "80%", color: greenColor, duration: 3000 })
    } else if (kind === "lowbattery") {
      showHud({ layout: "label", label: "Low Battery", icon: Model.batteryIcon(0.1, false), valueText: "10%", color: urgentColor, duration: 3000 })
    } else if (kind === "track") {
      demo = { media: media }; mediaPosition = 0; showHud({ layout: "track", duration: 3200 })
    } else if (kind === "notification" || kind === "notification-actions") {
      notifications.inject({
        app: "Slack", appIcon: "slack", summary: "Design review",
        body: "Can you share the island screenshots before standup?",
        actions: kind === "notification-actions" ? [{ id: "reply", text: "Reply" }, { id: "read", text: "Mark as Read" }] : []
      })
    } else if (kind === "inbox") {
      var samples = [
        { app: "Slack", appIcon: "slack", summary: "Standup", body: "Moved to 10:30 today" },
        { app: "Chromium", appIcon: "chromium", summary: "GitHub", body: "Pull request #42 was merged" },
        { app: "omarchy-update", glyph: "󰚰", summary: "Update available", body: "Omarchy 4.0.5 is ready to install" },
        { app: "Slack", appIcon: "slack", summary: "Design review", body: "Can you share the island screenshots?" }
      ]
      for (var i = 0; i < samples.length; i++) {
        notifications.inject(samples[i])
        notifications.retire(notifications.current.key)
      }
      openInbox()
    } else if (kind === "timer") {
      clocks.startTimer(272, "Tea")
    } else if (kind === "stopwatch") {
      clocks.resetStopwatch(); clocks.toggleStopwatch()
    } else if (kind === "activity") {
      activitySource.update("demo", { title: "Building omarchy-dynamic-island", subtitle: "Compiling views · 14 of 22", icon: "󰏗", progress: 0.64, color: "green", ttl: 60 })
    } else if (kind === "calendar") {
      calendarSource.demo()
    } else if (kind === "calendar-view") {
      calendarSource.demo(); openCalendar()
    } else if (kind === "camera") {
      demo = { camera: true }; cameraActive = true
    } else if (kind === "device") {
      showHud({ key: "device", layout: "label", label: "WH-1000XM5", icon: Model.deviceGlyph("audio-headset"), valueText: "82%", color: greenColor, duration: 3000 })
    } else if (kind === "outputs") {
      demo = { media: media }; mediaPosition = 71; openOutputs()
    } else if (kind === "toast") {
      toast({ title: "Build finished", body: "omarchy-dynamic-island · 0 errors", icon: "󰄬", color: "green" })
    } else {
      return "unknown demo: " + kind
    }
    return "ok"
  }

  // Save "reserveSpace" in this plugin's shell.json entry; the settings
  // watcher above applies it.
  function setReserveSpace(next) {
    saveSettings({ reserveSpace: next })
    showHud({
      key: "reserveSpace", layout: "label",
      label: next ? "Space kept for the island" : "Windows fill the top",
      icon: next ? "󰊔" : "󰊓", valueText: "", color: fg, duration: 1600
    })
  }

  // Park the island somewhere along the top of the screen and remember it.
  function setPosition(fraction) {
    var value = Model.positionSetting(fraction)
    if (value === setting("position", "center")) {
      dragPosition = -1
      return
    }
    dragPosition = Model.positionFraction(value)
    saveSettings({ position: value })
  }

  IpcHandler {
    target: "dynamic-island"

    function expand(): string { root.expand(); return "ok" }
    // on | off | toggle: keep a strip free for the island, or let windows
    // fill the top of the screen under it.
    function reserveSpace(mode: string): string {
      if (["on", "off", "toggle"].indexOf(mode) === -1) return "usage: reserveSpace on|off|toggle"
      var next = mode === "toggle" ? !root.reserveSpace : mode === "on"
      root.setReserveSpace(next)
      return next ? "on" : "off"
    }
    // left | center | right, or 0-100: how far across the screen it sits.
    function position(where: string): string {
      var fraction = Model.parsePosition(where)
      if (fraction === null) return "usage: position left|center|right|0-100"
      root.setPosition(fraction)
      return String(Model.positionSetting(fraction))
    }
    function collapse(): string { root.collapse(); return "ok" }
    function toggle(): string { root.toggleExpanded(); return "ok" }
    // The settings panel (also behind the cog of an opened island).
    function settings(): string { root.openSettings(); return "ok" }
    // The side panel: open it, hide it at the screen edge, or close
    // (undock) it; toggle goes between out and hidden. Says where it is
    // left: out | tucked | off.
    function side(action: string): string {
      var a = String(action || "toggle")
      if (Model.sideActions.indexOf(a) === -1) return "usage: side toggle|open|hide|close"
      root.sideDo(a)
      return root.sideState
    }
    // Change one setting, as the panel does: `value` is read as JSON when
    // it is JSON (true, 85, "island") and as plain text otherwise.
    function set(key: string, value: string): string {
      if (!Model.isSetting(key)) return "unknown setting: " + key
      var v
      try { v = JSON.parse(value) } catch (e) { v = value }
      root.changeSetting(key, v)
      return "ok"
    }
    function toast(title: string, body: string, icon: string, color: string): string {
      root.toast({ title: title, body: body, icon: icon, color: color })
      return "ok"
    }
    function show(payloadJson: string): string { root.open(payloadJson); return "ok" }
    function demo(kind: string): string { return root.runDemo(kind) }

    // Timer: "25m", "90s", "1h30m", "10:00", or plain minutes.
    function timer(duration: string, label: string): string {
      var seconds = Model.parseDuration(duration)
      if (seconds <= 0) return "bad duration: " + duration
      root.clocks.startTimer(seconds, label)
      return "ok"
    }
    function timerToggle(): string { root.clocks.toggleTimer(); return "ok" }
    function timerCancel(): string { root.clocks.cancelTimer(); return "ok" }
    // Stopwatch: start | pause | toggle | reset
    function stopwatch(action: string): string {
      var a = String(action || "toggle")
      if (a === "reset") root.clocks.resetStopwatch()
      else if (a === "start" && !root.clocks.stopwatchRunning) root.clocks.toggleStopwatch()
      else if (a === "pause" && root.clocks.stopwatchRunning) root.clocks.toggleStopwatch()
      else if (a === "toggle") root.clocks.toggleStopwatch()
      return "ok"
    }
    // Live activity for scripts; payload is JSON (see Activities.qml).
    function activity(id: string, payloadJson: string): string {
      var payload = {}
      try { payload = JSON.parse(payloadJson || "{}") } catch (e) { return "bad json" }
      return activitySource.update(id, payload)
    }
    function endActivity(id: string, message: string): string { return activitySource.end(id, message) }
    function activities(): string { return JSON.stringify(activitySource.list()) }
    function refreshCalendar(): string { calendarSource.refresh(); return "ok" }
    function calendar(): string { root.openCalendar(); return "ok" }
    function addCalendar(link: string): string { root.addCalendar(link); return "ok" }
    function removeCalendar(link: string): string { root.removeCalendar(link); return "ok" }
    function addCalendarFromClipboard(): string { root.addCalendarFromClipboard(); return "ok" }
    function state(): string {
      return JSON.stringify({
        view: root.view,
        primary: root.primary,
        secondary: root.secondary,
        expanded: root.userExpanded,
        settings: root.settingsOpen,
        side: { state: root.sideState, open: root.sideOpen, tucked: root.sideTucked, edge: root.sideEdge,
                width: root.sideWidth, push: root.sidePush, clock: root.sideClock,
                seconds: root.sideSeconds, calendar: root.sideCalendar, game: root.sideGame,
                reminders: reminderSource.count,
                top: Math.round(sideDock.islandReach), shown: Math.round(sideDock.shown * 100) / 100 },
        style: root.notch ? "notch" : "island",
        opacity: Math.round(root.bodyAlpha * 100),
        corners: root.roundness,
        thickness: root.thickness,
        collapsedWidth: root.restWidth,
        size: { w: root.viewSize.w, h: root.viewSize.h },
        slim: root.slim,
        near: root.near,
        mode: root.mode,
        flashing: flashAnim.running,
        previewsHidden: root.previewsHidden,
        lastDelivery: notifications.lastDelivery,
        pill: root.idleItems.map(function(item) { return item.text + (item.tail ? " " + item.tail : "") }),
        hud: root.hud ? root.hud.layout : null,
        media: { has: root.hasMedia, playing: root.mediaPlaying, title: root.mediaTitle },
        recording: root.recordingActivity,
        mic: root.micActivity,
        battery: root.hasBattery ? Math.round(root.batteryLevel * 100) : null,
        brightness: root.brightness,
        timer: root.clocks.timerActive ? Math.ceil(root.clocks.timerLeft / 1000) : null,
        stopwatch: root.clocks.stopwatchActive ? Math.round(root.clocks.stopwatchElapsed / 100) / 10 : null,
        activity: root.activity ? root.activity.id : null,
        nextEvent: root.calendar.next ? root.calendar.next.title : null,
        camera: root.cameraActive,
        outputs: root.audioOutputs.length,
        calendarTyping: root.calendarTyping,
        calendar: {
          sources: root.calendar.sources.length,
          status: root.calendar.sources.map(function(l) { return root.calendar.statusOf(l) || "pending" }),
          upcoming: root.calendar.events.length,
          justAdded: root.calendar.justAdded !== ""
        },
        notifications: {
          serving: root.notificationsReady,
          omarchyDisabled: root.omarchyNotificationsOff,
          showing: root.notification ? root.notification.summary : null,
          pending: root.notificationsPending,
          snoozed: notifications.snoozed.length,
          inbox: root.inbox.length,
          dnd: notifications.doNotDisturb,
          dndMode: notifications.dndMode,
          muted: Object.keys(notifications.muted)
        },
        position: Model.positionSetting(root.islandPosition),
        screen: win.screen ? win.screen.name : null
      })
    }
    function ping(): string { return "ok" }
  }

  // ------------------------------------------------------------------
  // Window
  // ------------------------------------------------------------------
  readonly property var targetScreen: {
    // Qt supplies an unnamed placeholder when the last output disappears;
    // Hyprland can also briefly expose its FALLBACK output during reconnect.
    var screens = Quickshell.screens.filter(function(screen) {
      return screen.name !== "" && screen.name !== "FALLBACK"
    })
    if (screens.length === 0) return null
    var wanted = monitorSetting
    if (wanted === "focused" && Hyprland.focusedMonitor) wanted = Hyprland.focusedMonitor.name
    for (var i = 0; i < screens.length; i++)
      if (screens[i].name === wanted) return screens[i]
    return screens[0]
  }

  SideDock {
    id: sideDock
    island: root
    screen: root.targetScreen
    ready: screenRecovery.ready
    // The island's body, in the dock's own coordinates: both hang under
    // the bar, and the dock also under the strip the island reserves.
    islandReach: {
      if (island.x + island.width < stage.width - sideDock.reach - root.s(8)) return 0
      return island.y + island.height - (root.reserveSpace ? win.exclusiveZone : 0)
    }
  }

  PanelWindow {
    id: win

    screen: root.targetScreen
    visible: screenRecovery.ready

    ScreenRecovery {
      id: screenRecovery
      window: win
      targetScreen: root.targetScreen
    }
    anchors { top: true; left: true; right: true }
    // Tall enough for the biggest view (a full inbox or output list); only
    // the island itself takes input, the rest of the strip is click-through.
    implicitHeight: root.s(360) + root.topMargin
    color: "transparent"

    WlrLayershell.namespace: "dynamic-island"
    WlrLayershell.layer: root.setting("layer", "top") === "overlay" ? WlrLayer.Overlay : WlrLayer.Top
    // Keyboard only while the calendar's link field is up (typing and
    // Ctrl+V go straight in; Esc hands it back). Otherwise the island never
    // takes focus from the app you're in.
    WlrLayershell.keyboardFocus: root.calendarTyping ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: root.reserveSpace ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: root.reserveSpace ? root.s(root.thin ? Model.thinHeight(root.thickness) : 32) + root.topMargin : 0

    // Esc always hands the keyboard back, wherever focus is inside.
    Shortcut {
      sequence: "Escape"
      enabled: root.calendarTyping
      onActivated: root.calendarAdding = false
    }

    mask: Region {
      item: island
      Region { item: bubble; intersection: Intersection.Combine }
      Region { item: sensor; intersection: Intersection.Combine }
    }

    Item {
      id: stage
      anchors.fill: parent

      // The spring: each dimension chases the current view's target with a
      // little overshoot, which is most of what makes it feel like iOS.
      property real w: root.s(root.viewSize.w)
      property real h: root.s(root.viewSize.h)
      property real r: root.s(100 * Model.cornerRadius(root.viewSize.r, root.viewSize.h, root.roundness)) / 100

      Behavior on w { SpringAnimation { spring: 3.4; damping: 0.28; mass: 1.0; epsilon: 0.25 } }
      Behavior on h { SpringAnimation { spring: 3.4; damping: 0.32; mass: 1.0; epsilon: 0.25 } }
      Behavior on r { SpringAnimation { spring: 3.4; damping: 0.32; mass: 1.0; epsilon: 0.25 } }

      // One scaled pixel, for the outline's own measurements.
      readonly property real unit: root.s(100) / 100
      // The notch's shoulders: the sweeps that carry the top edge down into
      // the body. None in the floating style.
      readonly property var ear: root.notch ? Model.shoulder(root.flare, island.height, unit) : ({ w: 0, h: 0 })
      // Clear of the screen edge: room for a shoulder, or a small gap.
      readonly property real edgeMargin: root.notch ? ear.w : root.s(8)
      // Parked against a side of the screen, the island settles into that
      // corner (0 free, 1 settled): it lies flush with the screen edge and
      // sweeps into it. The notch gives up its shoulder on that side; the
      // floating island becomes a tab growing out of the edge.
      property real dockLeft: place <= 0.0005 ? 1 : 0
      property real dockRight: place >= 0.9995 ? 1 : 0
      // Those sweeps, for the floating island (the notch uses its shoulders).
      readonly property var sweep: Model.shoulder(Math.max(root.flare, 50), island.height, unit)

      // Liquid: `trail` is a sprung copy of where the island has been put,
      // so while it is slid the body leans back from the motion, then
      // swings past and settles.
      readonly property real lead: place * width
      property real trail: lead
      Behavior on trail {
        enabled: root.liquid && root.configLoaded
        SpringAnimation { spring: 4.6; damping: 0.15; mass: 1.0; epsilon: 0.05 }
      }
      readonly property real lean: root.liquid ? Model.leanFor(trail, lead, root.s(8)) : 0

      // Thin: the strip around the resting island that counts as near it.
      // It is the full-thickness pill's own footprint and a little more, so
      // nothing is taken from the windows below that the pill would not
      // take anyway. Coming into it thickens the island; a click in it is a
      // click on the island.
      Item {
        id: sensor
        readonly property bool live: root.thin && !root.userExpanded && Model.thinViews.indexOf(root.view) !== -1
        readonly property real span: root.s(root.fullSize.w) + root.s(28)
        x: live ? Model.islandLeft(stage.width, span, stage.place, 0, 0) : 0
        width: live ? span : 0
        height: live ? island.y + root.s(root.fullSize.h) + root.s(12) : 0

        HoverHandler { id: sensorHover }
        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
          onClicked: function(mouse) { root.islandClicked(mouse.button) }
        }
      }
      Behavior on dockLeft {
        enabled: root.configLoaded
        NumberAnimation { duration: Style.duration(240); easing.type: Easing.OutCubic }
      }
      Behavior on dockRight {
        enabled: root.configLoaded
        NumberAnimation { duration: Style.duration(240); easing.type: Easing.OutCubic }
      }

      // The island's place across the screen. It follows the pointer while
      // being dragged and glides there when the position changes any other
      // way (IPC, an edit to shell.json), but not on the first load.
      property real place: root.islandPosition
      Behavior on place {
        enabled: root.configLoaded && !slide.active
        NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutCubic }
      }

      // What falls on the desktop under the island: one soft shadow, so the
      // body reads as a thing above the windows whatever is behind it.
      Rectangle {
        id: shadow
        visible: root.shadowEnabled && island.width > 4 && island.opacity > 0
        x: island.x + root.s(8)
        y: island.y + root.s(10)
        width: Math.max(0, island.width - root.s(16))
        height: Math.max(0, island.height - root.s(6))
        radius: island.radius
        color: "#000000"
        // Fainter under a see-through body, which it would otherwise darken
        // (and so that Hyprland's blur stops at the body's edge).
        opacity: root.translucent ? 0.26 : (root.lightBody ? 0.22 : 0.42)

        layer.enabled: visible
        layer.effect: MultiEffect {
          blurEnabled: true
          blur: 1.0
          blurMax: 40
          autoPaddingEnabled: true
        }
      }

      // Notch style: the body and its shoulders (the sweeps that blend it
      // into the edge above) are one continuous outline, so there is no seam
      // where separate pieces would meet. IslandModel.js draws the outline;
      // every corner eases into its turn instead of starting abruptly.
      Shape {
        id: notchShape
        visible: root.notch && island.width > 4
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        readonly property var outline: Model.notchOutline({
          x0: island.x, x1: island.x + island.width, h: island.height, r: island.radius,
          ear: stage.ear, dockLeft: stage.dockLeft, dockRight: stage.dockRight, lean: stage.lean
        })

        ShapePath {
          strokeColor: "transparent"
          fillGradient: LinearGradient {
            x1: 0; y1: 0; x2: 0; y2: Math.max(1, island.height)
            GradientStop { position: 0; color: root.bodyTop }
            GradientStop { position: 1; color: root.bodyBottom }
          }
          PathSvg { path: notchShape.outline.fill }
        }

        // Rim: the sides and lip catch a hairline of light; the edges the
        // island hangs from stay open.
        ShapePath {
          fillColor: "transparent"
          strokeColor: root.rim
          strokeWidth: 1
          PathSvg { path: notchShape.outline.rim }
        }
      }

      // Floating style: the same body as a capsule, rim all the way round;
      // against a side of the screen it grows out of that edge instead.
      Shape {
        id: capsule
        visible: !root.notch && island.width > 4
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        // Half a pixel in, so the rim is a crisp line; not on a side that
        // lies on the screen edge.
        readonly property real inL: 0.5 * (1 - stage.dockLeft)
        readonly property real inR: 0.5 * (1 - stage.dockRight)
        readonly property var outline: Model.capsuleShape(
          island.x + inL, island.y + 0.5,
          Math.max(0, island.width - inL - inR), Math.max(0, island.height - 1),
          Math.max(0, island.radius - 0.5),
          { lean: stage.lean, dockLeft: stage.dockLeft, dockRight: stage.dockRight,
            sweep: stage.sweep, rise: island.y })

        ShapePath {
          strokeColor: "transparent"
          fillGradient: LinearGradient {
            x1: 0; y1: island.y; x2: 0; y2: island.y + Math.max(1, island.height)
            GradientStop { position: 0; color: root.bodyTop }
            GradientStop { position: 1; color: root.bodyBottom }
          }
          PathSvg { path: capsule.outline.fill }
        }

        ShapePath {
          fillColor: "transparent"
          strokeColor: root.rim
          strokeWidth: 1
          PathSvg { path: capsule.outline.rim }
        }
      }

      // The flash: the island's light spills out around it for a moment.
      Rectangle {
        x: island.x - root.s(6)
        y: island.y - root.s(2)
        width: island.width + root.s(12)
        height: island.height + root.s(8)
        radius: height / 2
        color: root.flashTone
        opacity: root.flashLevel * 0.75
        visible: opacity > 0.01

        layer.enabled: visible
        layer.effect: MultiEffect {
          blurEnabled: true
          blur: 1.0
          blurMax: 32
          autoPaddingEnabled: true
        }
      }

      // A soft light behind the island in the music's color while something
      // plays. Only this glow goes through a blur layer; the island itself
      // is never layered, so its content stays sharp.
      Rectangle {
        id: glow
        readonly property bool lit: root.glowEnabled && root.mediaPlaying
          && (root.view === "media" || root.view === "media-expanded" || root.view === "hud-track")
        x: island.x - root.s(4)
        y: island.y + root.s(2)
        width: island.width + root.s(8)
        height: island.height + root.s(2)
        radius: island.radius
        color: root.mediaTint
        opacity: lit ? breath : 0
        visible: opacity > 0.01
        property real breath: 0.5

        Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.InOutSine } }

        SequentialAnimation on breath {
          running: glow.lit
          loops: Animation.Infinite
          NumberAnimation { to: 0.28; duration: 1600; easing.type: Easing.InOutSine }
          NumberAnimation { to: 0.55; duration: 1600; easing.type: Easing.InOutSine }
        }

        layer.enabled: visible
        layer.effect: MultiEffect {
          blurEnabled: true
          blur: 1.0
          blurMax: 40
          autoPaddingEnabled: true
        }
      }

      // A plain Rectangle with scissor clipping on purpose: clipping through
      // an offscreen layer blurs everything inside at fractional scaling.
      Rectangle {
        id: island

        // Snapped to device pixels: at fractional scaling an edge between
        // pixels is drawn as a soft, lighter line.
        x: root.snap(Model.islandLeft(stage.width, width, stage.place,
                                      stage.edgeMargin * (1 - stage.dockLeft),
                                      stage.edgeMargin * (1 - stage.dockRight)))
        y: root.snap(root.topMargin)
        width: root.snap(Math.max(0, stage.w))
        height: root.snap(Math.max(0, stage.h))
        radius: Math.max(0, Math.min(stage.r, height / 2, width / 2))
        // The shapes above paint the body; this only clips and hosts content.
        color: "transparent"
        clip: true
        opacity: width < 4 ? 0 : 1
        scale: islandPress.pressed || slide.active ? 0.965 : 1
        transformOrigin: Item.Top

        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
        Behavior on opacity { NumberAnimation { duration: 160 } }

        HoverHandler { id: islandHover }

        // Grab it anywhere and slide it along the top of the screen.
        SlideHandler {
          id: slide
          // The settings panel has sliders of its own to drag.
          enabled: !root.settingsOpen
          center: island.x + island.width / 2
          onMoved: function(center) {
            root.dragPosition = Model.slidePosition(center, stage.width, island.width,
                                                    stage.edgeMargin, root.s(16))
          }
          onDropped: if (root.dragPosition >= 0) root.setPosition(root.dragPosition)
        }

        Item {
          id: content
          // ViewSlots read this to put themselves on the pixel grid.
          readonly property real dpr: root.dpr
          // And this: where a view rests while it is not the one showing.
          // Opening the settings sends the others off to the left.
          readonly property real slideOut: root.settingsOpen || root.settingsLeaving ? -root.s(72) : 0
          // A hanging body leans from its top edge: what is in it goes
          // along with its middle.
          x: root.notch ? stage.lean * (1 - stage.dockLeft) * (1 - stage.dockRight) / 2 : 0
          width: island.width
          height: island.height

          MouseArea {
            id: islandPress
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) { root.islandClicked(mouse.button) }
            onWheel: function(wheel) { root.adjustVolume(wheel.angleDelta.y) }
          }

          // Status light along the lip, kept clear of the rounded corners.
          // A thin island is all light: the line fills it.
          EdgeLight {
            readonly property real inset: root.slim ? Math.max(root.s(5), island.height / 2)
                                                    : Math.min(island.radius, island.height / 2) * 0.85 + root.s(6)
            x: root.snap(inset)
            width: Math.max(0, island.width - inset * 2)
            height: Math.max(2, root.snap(root.slim ? island.height * 0.5 : root.s(2)))
            y: root.slim ? root.snap((island.height - height) / 2) : root.snap(island.height - height - root.s(2))
            tone: root.flashLevel > 0.01 ? root.flashTone : root.edgeState.tone
            level: Math.max(root.edgeState.level, root.flashLevel)
            progress: root.edgeState.progress === undefined ? -1 : root.edgeState.progress
            pulse: root.edgeState.pulse === true
            pulsePeriod: root.edgeState.period || 1400
            sweepKey: root.edgeSweep
          }

          // The resting face follows the island's own size (it never waits
          // for the shape to settle, since the shape resizes to fit it).
          ViewSlot {
            active: (root.view === "idle" || root.view === "idle-hover") && !root.slim
            width: island.width; height: island.height
            IdleFace { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("media")
            width: root.s(root.slotSize("media").w); height: root.s(root.slotSize("media").h)
            MediaCompact { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("recording")
            width: root.s(root.slotSize("recording").w); height: root.s(root.slotSize("recording").h)
            RecordingCompact { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("mic")
            width: root.s(root.slotSize("mic").w); height: root.s(root.slotSize("mic").h)
            MicCompact { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("hud-progress")
            width: root.s(root.slotSize("hud-progress").w); height: root.s(root.slotSize("hud-progress").h)
            HudProgress { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("hud-label")
            width: root.s(root.slotSize("hud-label").w); height: root.s(root.slotSize("hud-label").h)
            HudLabel { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("hud-track")
            width: root.s(root.slotSize("hud-track").w); height: root.s(root.slotSize("hud-track").h)
            TrackHud { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("hud-toast")
            width: root.s(root.slotSize("hud-toast").w); height: root.s(root.slotSize("hud-toast").h)
            ToastHud { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("media-expanded")
            width: root.s(root.slotSize("media-expanded").w); height: root.s(root.slotSize("media-expanded").h)
            MediaExpanded { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("recording-expanded")
            width: root.s(root.slotSize("recording-expanded").w); height: root.s(root.slotSize("recording-expanded").h)
            RecordingExpanded { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("recording-media-expanded")
            width: root.s(root.slotSize("recording-media-expanded").w); height: root.s(root.slotSize("recording-media-expanded").h)
            RecordingExpanded { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("notification")
            width: root.s(root.slotSize("notification").w); height: root.s(root.slotSize("notification").h)
            NotificationView { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("notification-actions")
            width: root.s(root.slotSize("notification-actions").w); height: root.s(root.slotSize("notification-actions").h)
            NotificationView { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("inbox")
            width: root.s(root.slotSize("inbox").w); height: root.s(root.slotSize("inbox").h)
            InboxCompact { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.holding("inbox-expanded")
            // Its header stays where it is while the shape shortens under it.
            hang: true
            width: root.s(root.slotSize("inbox-expanded").w); height: root.s(root.slotSize("inbox-expanded").h)
            InboxView { anchors.fill: parent; island: root; cogRoom: root.s(13 + 26 + 4 + 26 + 6) }
          }

          ViewSlot {
            active: root.showing("timer")
            width: root.s(root.slotSize("timer").w); height: root.s(root.slotSize("timer").h)
            ClockCompact { anchors.fill: parent; island: root; mode: "timer" }
          }

          ViewSlot {
            active: root.showing("stopwatch")
            width: root.s(root.slotSize("stopwatch").w); height: root.s(root.slotSize("stopwatch").h)
            ClockCompact { anchors.fill: parent; island: root; mode: "stopwatch" }
          }

          ViewSlot {
            active: root.showing("activity")
            width: root.s(root.slotSize("activity").w); height: root.s(root.slotSize("activity").h)
            ActivityCompact { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("calendar")
            width: root.s(root.slotSize("calendar").w); height: root.s(root.slotSize("calendar").h)
            CalendarCompact { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("clock-expanded")
            width: root.s(root.slotSize("clock-expanded").w); height: root.s(root.slotSize("clock-expanded").h)
            ClockExpanded { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("activity-expanded")
            width: root.s(root.slotSize("activity-expanded").w); height: root.s(root.slotSize("activity-expanded").h)
            ActivityExpanded { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("outputs-expanded")
            width: root.s(root.slotSize("outputs-expanded").w); height: root.s(root.slotSize("outputs-expanded").h)
            OutputsView { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("calendar-expanded")
            width: root.s(root.slotSize("calendar-expanded").w); height: root.s(root.slotSize("calendar-expanded").h)
            CalendarView { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("idle-expanded")
            width: root.s(root.slotSize("idle-expanded").w); height: root.s(root.slotSize("idle-expanded").h)
            IdleExpanded { anchors.fill: parent; island: root }
          }

          ViewSlot {
            active: root.showing("settings")
            shift: root.s(72)
            width: root.s(root.slotSize("settings").w); height: root.s(root.slotSize("settings").h)
            SettingsView { anchors.fill: parent; island: root }
          }

          // The cog, in the corner of every opened island: into the settings
          // and, from there, back out.
          IconButton {
            id: cog
            // Waits for the island to finish opening, but stays put while
            // the panel and the view behind it trade places.
            readonly property bool shown: root.userExpanded && Model.cogViews.indexOf(root.view) !== -1
              && (root.shapeHeld || root.settingsOpen || root.settingsLeaving)
            x: root.snap(island.width - width - root.s(13))
            y: root.snap(root.s(11))
            implicitWidth: root.s(26)
            glyph: "󰒓"
            glyphSize: root.f(14)
            color: root.settingsOpen ? root.accentColor : root.fg
            fontFamily: root.fontFamily
            held: root.settingsOpen
            opacity: shown ? (hovered || root.settingsOpen ? 1 : 0.5) : 0
            visible: opacity > 0.01
            enabled: shown
            rotation: root.settingsOpen ? 90 : 0
            onClicked: root.toggleSettings()

            Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
            Behavior on rotation { NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutCubic } }
          }

          // Beside it, the way out: pop the island out into the side panel
          // docked on the right edge of the screen (and back again).
          IconButton {
            readonly property bool shown: root.userExpanded && !root.settingsOpen && !root.settingsLeaving
              && Model.dockViews.indexOf(root.view) !== -1 && root.shapeHeld
            x: root.snap(cog.x - width - root.s(4))
            y: cog.y
            implicitWidth: root.s(26)
            glyph: "󱂫"
            glyphSize: root.f(14)
            color: root.sideOut ? root.accentColor : root.fg
            fontFamily: root.fontFamily
            held: root.sideOut
            opacity: shown ? (hovered || root.sideOut ? 1 : 0.5) : 0
            visible: opacity > 0.01
            enabled: shown
            onClicked: root.sideDo("dock")

            Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
          }
        }
      }

      // Split island: the second live activity in its own circle.
      Rectangle {
        id: bubble

        readonly property real d: root.s(32)
        // On the side facing the middle of the screen, so it never runs off
        // the edge an island parked to the right sits against.
        readonly property bool leftSide: stage.place > 0.5
        readonly property real restX: leftSide ? island.x - root.s(8) - d
                                               : island.x + island.width + root.s(8)

        width: d
        height: d
        radius: d / 2
        y: root.notch ? root.s(4) : root.topMargin
        x: root.showBubble ? restX : (leftSide ? island.x : island.x + island.width - d)
        gradient: Gradient {
          GradientStop { position: 0; color: root.bodyTop }
          GradientStop { position: 1; color: root.bodyBottom }
        }
        border.width: 1
        border.color: root.rim
        opacity: root.showBubble ? 1 : 0
        scale: root.showBubble ? 1 : 0.4
        visible: opacity > 0.01
        clip: true

        Behavior on x { SpringAnimation { spring: 3.4; damping: 0.3; epsilon: 0.25 } }
        Behavior on opacity { NumberAnimation { duration: 200 } }
        Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutBack } }

        BubbleContent {
          anchors.fill: parent
          island: root
          kind: root.secondary
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            if (root.secondary === "inbox") { root.openInbox(); return }
            root.openFocus = root.secondary
            root.expand()
          }
        }
      }
    }
  }
}
