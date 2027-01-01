import QtQuick
import qs.Commons
import qs.Commons as Commons
import "../IslandModel.js" as Model

// The island's own settings, behind the cog in an opened island's corner.
// Five pages: its shape, its look, what the resting pill does, how
// notifications arrive, and the side panel. The panel is as tall as the
// page showing.
// Every control writes one key of the plugin's entry in shell.json through
// the island (changeSetting), which applies it at once.
Item {
  id: view

  property var island: null
  property int page: 0
  readonly property int pad: island.s(14)
  readonly property int rowGap: island.s(5)

  // Ticks while the panel is up, so "43 min left" counts down.
  property double now: Date.now()
  Timer {
    interval: 20000
    repeat: true
    running: view.visible
    triggeredOnStart: true
    onTriggered: view.now = Date.now()
  }

  // A place to work in: a click on the panel never closes the island, and
  // the wheel does not change the volume here.
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.AllButtons
    onWheel: function(wheel) { wheel.accepted = true }
  }

  // ---------------------------------------------------------------- header
  IconButton {
    id: back
    x: island.s(11)
    y: island.s(11)
    implicitWidth: island.s(26)
    glyph: "󰅁"
    glyphSize: island.f(17)
    color: island.fg
    fontFamily: island.fontFamily
    onClicked: island.closeSettings()
  }

  Text {
    anchors.left: back.right
    anchors.leftMargin: island.s(3)
    anchors.verticalCenter: back.verticalCenter
    text: "Settings"
    textFormat: Text.PlainText
    renderType: Text.NativeRendering
    font.family: island.textFamily
    font.pixelSize: island.f(14)
    font.weight: Font.DemiBold
    color: island.fg
  }

  Segmented {
    // Left of the cog, which sits in the corner above every view.
    x: parent.width - width - island.s(13 + 26 + 9)
    anchors.verticalCenter: back.verticalCenter
    island: view.island
    options: [
      { label: "Shape", value: 0 },
      { label: "Look", value: 1 },
      { label: "Pill", value: 2 },
      { label: "Alerts", value: 3 },
      { label: "Side", value: 4 }
    ]
    value: view.page
    onPicked: function(value) { view.page = value }
  }

  // ----------------------------------------------------------------- pages
  component Caption: Text {
    anchors.verticalCenter: parent.verticalCenter
    textFormat: Text.PlainText
    renderType: Text.NativeRendering
    font.family: view.island.textFamily
    font.pixelSize: view.island.f(11)
    color: view.island.fgDim
  }

  // The island is told how tall this page is and grows or shrinks to it.
  readonly property var pages: [shapePage, lookPage, pillPage, alertsPage, sidePage]
  readonly property real wanted: (frame.y + pages[page].implicitHeight + pad) * 1000 / Math.max(1, island.s(1000))
  Binding { target: view.island; property: "settingsHeight"; value: view.wanted }

  Item {
    id: frame
    x: view.pad
    y: island.s(48)
    width: parent.width - view.pad * 2
    height: parent.height - y - view.pad
    clip: true

    Row {
      id: strip
      x: -view.page * (frame.width + spacing)
      spacing: island.s(24)

      Behavior on x {
        NumberAnimation {
          duration: Style.duration(260)
          easing.type: Easing.Bezier
          easing.bezierCurve: Style.easeOut
        }
      }

      // ----------------------------------------------------------- Shape
      Column {
        id: shapePage
        width: frame.width
        spacing: view.rowGap
        enabled: view.page === 0

        SettingRow {
          island: view.island
          label: "Style"
          Segmented {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            options: [{ label: "Notch", value: "notch" }, { label: "Island", value: "island" }]
            value: view.island.notch ? "notch" : "island"
            onPicked: function(value) { view.island.changeSetting("style", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Corners"
          SliderBar {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            from: 0; to: 100; step: 5
            value: view.island.roundness
            reading: value <= 0 ? "Crisp" : (value >= 100 ? "Round" : Math.round(value) + "%")
            onMoved: function(value) { view.island.changeSetting("corners", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Shoulders"
          available: view.island.notch
          SliderBar {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            from: 0; to: 100; step: 5
            value: view.island.flare
            reading: value <= 0 ? "Off" : Math.round(value) + "%"
            onMoved: function(value) { view.island.changeSetting("flare", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Thickness"
          Caption { text: "thickens near the pointer"; visible: view.island.thin }
          Segmented {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            options: [
              { label: "Regular", value: "regular" }, { label: "Thin", value: "thin" },
              { label: "Hairline", value: "hairline" }
            ]
            value: view.island.thickness
            onPicked: function(value) { view.island.changeSetting("thickness", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Width"
          available: view.island.restWidth > 0
          // The collapsed island in miniature: this wide, as thick and as
          // round as it is set, since it cannot be seen while this is open.
          Item {
            anchors.verticalCenter: parent.verticalCenter
            width: island.s(84)
            height: island.s(20)

            Rectangle {
              readonly property real tall: view.island.thin ? Model.thinHeight(view.island.thickness) : 32
              anchors.centerIn: parent
              width: Math.max(height, Math.round(island.s(widthSlider.value) * 0.2))
              height: Math.max(1, Math.round(island.s(tall) * 0.5))
              radius: Math.min(height / 2, island.s(100 * Model.cornerRadius(tall / 2, tall, view.island.roundness)) / 200)
              color: Util.alpha(island.fg, 0.3)
            }
          }
          SliderBar {
            id: widthSlider
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            from: Model.collapsedWidthRange.min; to: Model.collapsedWidthRange.max; step: 2
            value: view.island.restWidth > 0 ? view.island.restWidth : Model.sizes["idle"].w
            suffix: " px"
            onMoved: function(value) { view.island.changeSetting("collapsedWidth", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Size"
          Segmented {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            options: [
              { label: "Small", value: 0.85 }, { label: "Medium", value: 1 },
              { label: "Large", value: 1.15 }, { label: "Huge", value: 1.3 }
            ]
            value: Model.nearest([0.85, 1, 1.15, 1.3], view.island.scaleFactor)
            onPicked: function(value) { view.island.changeSetting("scale", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Position"
          Caption { text: "or drag it" }
          Segmented {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            options: [
              { label: "Left", value: "left" }, { label: "Center", value: "center" },
              { label: "Right", value: "right" }
            ]
            value: Model.positionSetting(view.island.islandPosition)
            onPicked: function(value) { view.island.setPosition(Model.positionFraction(value)) }
          }
        }
      }

      // ------------------------------------------------------------ Look
      Column {
        id: lookPage
        width: frame.width
        spacing: view.rowGap
        enabled: view.page === 1

        SettingRow {
          island: view.island
          label: "Color"
          Swatches {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            options: Model.bodySwatches
            value: view.island.blackBackground ? "black" : (view.island.pickedBody || "theme")
            themeColor: Commons.Color.background
            onPicked: function(value) { view.island.changeSetting("background", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Accent"
          Swatches {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            options: Model.accentSwatches
            value: view.island.pickedAccent || "theme"
            themeColor: Commons.Color.accent
            onPicked: function(value) { view.island.changeSetting("accent", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Opacity"
          SliderBar {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            from: 30; to: 100; step: 1
            value: Math.round(view.island.bodyAlpha * 100)
            onMoved: function(value) { view.island.changeSetting("opacity", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Effects"
          Caption { text: "Blur"; opacity: view.island.translucent ? 1 : 0.45 }
          Toggle {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            enabled: view.island.translucent
            opacity: enabled ? 1 : 0.45
            checked: view.island.setting("blur", true) !== false
            onToggled: function(value) { view.island.changeSetting("blur", value) }
          }
          Caption { text: "Shadow" }
          Toggle {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            checked: view.island.shadowEnabled
            onToggled: function(value) { view.island.changeSetting("shadow", value) }
          }
          Caption { text: "Music glow" }
          Toggle {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            checked: view.island.glowEnabled
            onToggled: function(value) { view.island.changeSetting("glow", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Liquid motion"
          Caption { text: "it leans and settles as you slide it" }
          Toggle {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            checked: view.island.setting("liquid", true) !== false
            onToggled: function(value) { view.island.changeSetting("liquid", value) }
          }
        }
      }

      // ------------------------------------------------------------ Pill
      Column {
        id: pillPage
        width: frame.width
        spacing: view.rowGap
        enabled: view.page === 2

        SettingRow {
          island: view.island
          label: "Shows"
          available: !view.island.idleHidden && view.island.idleFace !== "lens" && view.island.idleFace !== "none"
          Chips {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            options: Model.idleChoices
            values: view.island.idleShow
            onToggled: function(value, on) {
              var next = Model.toggleIdleShow(view.island.idleShow, value, on)
              // Picking glances by hand ends the old "just the clock" face.
              if (view.island.idleFace === "clock") view.island.changeSetting("idleFace", "ticker")
              view.island.changeSetting("idleShow", next)
            }
          }
        }

        SettingRow {
          island: view.island
          label: "Face"
          available: !view.island.idleHidden
          Segmented {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            options: [
              { label: "Glances", value: "ticker" }, { label: "Lens", value: "lens" },
              { label: "Plain", value: "none" }
            ]
            value: view.island.idleFace === "clock" ? "ticker" : view.island.idleFace
            onPicked: function(value) { view.island.changeSetting("idleFace", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Clock"
          Segmented {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            options: [{ label: "12-hour", value: "h:mm AP" }, { label: "24-hour", value: "HH:mm" }]
            value: view.island.clockFormat.indexOf("AP") !== -1 ? "h:mm AP" : "HH:mm"
            onPicked: function(value) { view.island.changeSetting("clockFormat", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Open when the pointer rests on it"
          Toggle {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            checked: view.island.expandOnHover
            onToggled: function(value) { view.island.changeSetting("expandOnHover", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Keep windows below it"
          Toggle {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            checked: view.island.reserveSpace
            onToggled: function(value) { view.island.changeSetting("reserveSpace", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Hide when nothing is happening"
          Toggle {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            checked: view.island.idleHidden
            onToggled: function(value) { view.island.changeSetting("idle", value ? "hidden" : "pill") }
          }
        }

        SettingRow {
          island: view.island
          label: "Announce"
          Caption { text: "Volume" }
          Toggle {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            checked: view.island.showVolume
            onToggled: function(value) { view.island.changeSetting("volume", value) }
          }
          Caption { text: "Brightness" }
          Toggle {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            checked: view.island.showBrightness
            onToggled: function(value) { view.island.changeSetting("brightness", value) }
          }
          Caption { text: "New track" }
          Toggle {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            checked: view.island.showTrackChange
            onToggled: function(value) { view.island.changeSetting("trackChange", value) }
          }
        }
      }

      // ---------------------------------------------------------- Alerts
      Column {
        id: alertsPage
        width: frame.width
        spacing: view.rowGap
        enabled: view.page === 3

        SettingRow {
          id: modeRow
          island: view.island
          label: "Mode"
          Caption { text: "hover one to see what it does"; visible: view.island.mode === "" }
          Segmented {
            id: modeSeg
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            options: [{ label: "Off", value: "" }].concat(Model.modes.map(function(m) {
              return { label: m.glyph + "  " + m.label, value: m.value }
            }))
            value: view.island.mode
            onPicked: function(value) { view.island.setMode(value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Do Not Disturb"
          Segmented {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            options: [
              { label: "Off", value: "off" }, { label: "1 hour", value: "hour" },
              { label: "Until tomorrow", value: "tomorrow" }, { label: "On", value: "on" }
            ]
            value: view.island.dndMode
            onPicked: function(value) { view.island.setDnd(value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Banners"
          Caption { text: "time-sensitive ones still show"; visible: String(view.island.setting("banners", "show")) === "flash" }
          Segmented {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            options: [{ label: "Show", value: "show" }, { label: "Flash only", value: "flash" }]
            value: String(view.island.setting("banners", "show")) === "flash" ? "flash" : "show"
            onPicked: function(value) { view.island.changeSetting("banners", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Banners stay for"
          SliderBar {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            from: 2; to: 15; step: 1
            value: Math.max(2, Math.min(15, Number(view.island.setting("bannerSeconds", 6)) || 6))
            suffix: " s"
            onMoved: function(value) { view.island.changeSetting("bannerSeconds", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Previews"
          Segmented {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            options: [
              { label: "Show", value: "always" }, { label: "Hide while recording", value: "private" },
              { label: "Hide", value: "never" }
            ]
            value: {
              var v = String(view.island.setting("previews", "always"))
              return v === "private" || v === "never" ? v : "always"
            }
            onPicked: function(value) { view.island.changeSetting("previews", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Stack by app"
          Toggle {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            checked: view.island.groupNotifications
            onToggled: function(value) { view.island.changeSetting("groupNotifications", value) }
          }
          Caption { text: "Sound" }
          Toggle {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            checked: view.island.setting("notificationSound", false) === true
            onToggled: function(value) { view.island.changeSetting("notificationSound", value) }
          }
        }

        // Muted apps: the timed and standing mutes, and each mode's own.
        Rectangle {
          id: mutedCard
          readonly property var entries: {
            var out = []
            Object.keys(view.island.mutedApps).sort().forEach(function(app) {
              out.push({ app: app, mode: "", until: Number(view.island.mutedApps[app]) || 0 })
            })
            Model.modes.forEach(function(m) {
              Object.keys(view.island.modeMuted[m.value] || {}).sort().forEach(function(app) {
                out.push({ app: app, mode: m.value, label: m.label, until: 0 })
              })
            })
            return out
          }
          width: parent.width
          height: mutedTitle.y + mutedTitle.height + island.s(6)
                  + (entries.length === 0 ? mutedNone.height : mutedFlow.height) + island.s(9)
          radius: island.innerRadius
          color: Util.alpha(island.fg, 0.05)
          clip: true

          Text {
            id: mutedTitle
            x: island.s(12)
            y: island.s(8)
            text: "Muted apps"
            textFormat: Text.PlainText
            renderType: Text.NativeRendering
            font.family: island.textFamily
            font.pixelSize: island.f(12)
            color: island.fg
          }

          Text {
            id: mutedNone
            visible: mutedCard.entries.length === 0
            x: island.s(12)
            anchors.top: mutedTitle.bottom
            anchors.topMargin: island.s(4)
            width: parent.width - island.s(24)
            wrapMode: Text.WordWrap
            text: "None. To mute one, open the inbox and use the bell on its notification."
            textFormat: Text.PlainText
            renderType: Text.NativeRendering
            font.family: island.textFamily
            font.pixelSize: island.f(11)
            color: island.fgDim
          }

          Flow {
            id: mutedFlow
            visible: mutedCard.entries.length > 0
            x: island.s(10)
            anchors.top: mutedTitle.bottom
            anchors.topMargin: island.s(6)
            width: parent.width - island.s(20)
            spacing: island.s(6)

            Repeater {
              model: mutedCard.entries

              Rectangle {
                id: chip
                required property var modelData
                height: island.s(22)
                width: chipText.implicitWidth + island.s(34)
                radius: height / 2
                color: Util.alpha(island.fg, chipMouse.containsMouse ? 0.16 : 0.09)

                Behavior on color { ColorAnimation { duration: Style.duration(120) } }

                Text {
                  id: chipText
                  x: island.s(10)
                  anchors.verticalCenter: parent.verticalCenter
                  text: chip.modelData.app + (chip.modelData.mode !== "" ? "  ·  in " + chip.modelData.label
                    : (chip.modelData.until > 0 ? "  ·  " + Model.untilLabel(chip.modelData.until, view.now) : ""))
                  textFormat: Text.PlainText
                  renderType: Text.NativeRendering
                  font.family: island.textFamily
                  font.pixelSize: island.f(11)
                  color: island.fg
                }

                Text {
                  anchors.right: parent.right
                  anchors.rightMargin: island.s(9)
                  anchors.verticalCenter: parent.verticalCenter
                  text: "󰅖"
                  textFormat: Text.PlainText
                  renderType: Text.NativeRendering
                  font.family: island.fontFamily
                  font.pixelSize: island.f(10)
                  color: island.fgDim
                }

                MouseArea {
                  id: chipMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    if (chip.modelData.mode !== "") view.island.unmuteInMode(chip.modelData.mode, chip.modelData.app)
                    else view.island.unmuteApp(chip.modelData.app)
                  }
                }
              }
            }
          }
        }
      }

      // ------------------------------------------------------------ Side
      Column {
        id: sidePage
        width: frame.width
        spacing: view.rowGap
        enabled: view.page === 4

        SettingRow {
          island: view.island
          label: "Side panel"
          Caption {
            text: view.island.sideState === "out" ? "docked on the right edge"
              : (view.island.sideState === "tucked" ? "tucked away at the edge" : "the island, popped out and docked")
          }
          Toggle {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            checked: view.island.sideOpen
            onToggled: function(value) { view.island.sideDo(value ? "open" : "close") }
          }
        }

        // Tucked away (the arrow in its corner), what brings it back.
        SettingRow {
          island: view.island
          label: "Edge"
          Caption { text: view.island.sideEdge ? "touch it to bring a hidden panel back" : "click the sliver to bring it back" }
          Toggle {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            checked: view.island.sideEdge
            onToggled: function(value) { view.island.changeSetting("sideEdge", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Clock"
          Segmented {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            options: Model.clockFaces
            value: view.island.sideClock
            onPicked: function(value) { view.island.changeSetting("sideClock", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Show"
          Caption { text: "Seconds" }
          Toggle {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            checked: view.island.sideSeconds
            onToggled: function(value) { view.island.changeSetting("sideSeconds", value) }
          }
          Caption { text: "Calendar" }
          Toggle {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            checked: view.island.sideCalendar
            onToggled: function(value) { view.island.changeSetting("sideCalendar", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Width"
          SliderBar {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            from: Model.sideWidthRange.min; to: Model.sideWidthRange.max; step: 10
            value: view.island.sideWidth
            suffix: " px"
            onMoved: function(value) { view.island.changeSetting("sideWidth", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "Windows"
          Caption { text: view.island.sidePush ? "stop at it" : "it lies over them" }
          Segmented {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            options: [{ label: "Make room", value: true }, { label: "Under", value: false }]
            value: view.island.sidePush
            onPicked: function(value) { view.island.changeSetting("sidePush", value) }
          }
        }

        SettingRow {
          island: view.island
          label: "When empty"
          Caption { text: view.island.sideGame ? "a minefield to play" : "" }
          Segmented {
            anchors.verticalCenter: parent.verticalCenter
            island: view.island
            options: [{ label: "Minefield", value: true }, { label: "Nothing", value: false }]
            value: view.island.sideGame
            onPicked: function(value) { view.island.changeSetting("sideGame", value) }
          }
        }
      }
    }
  }

  // What a mode means, while the pointer is on it.
  ModeTip {
    island: view.island
    over: view.page === 3 ? modeSeg.hoverIndex : -1
    x: frame.x
    y: frame.y + modeRow.height + island.s(4)
    width: frame.width
  }
}
