# Dynamic Island for Omarchy

An Apple-style Dynamic Island for [Omarchy](https://omarchy.org). A pill sits at
the top of the screen and springs open into live activities: now playing,
screen recording, microphone in use, volume, brightness, charging, and custom
messages. It is drawn in your current Omarchy theme's colors and font, and
re-colors itself when you switch themes.

It is a native Omarchy shell plugin (Quickshell QML running inside
`omarchy-shell`), so it adds no extra process, and every data source is live:
MPRIS, PipeWire and UPower through Quickshell's services, sysfs for the
backlight, and `gpu-screen-recorder` for recording.

![The island's states: player, notifications, inbox, calendar, recording, timer, script activity, output picker, and the resting pills](assets/overview.webp)

## What it shows

| State | Looks like |
|---|---|
| Idle | A glance ticker: every few seconds the next of the time, date, battery, next meeting, today's festival or "Snoozed" flips in like a split-flap board, and the pill resizes to fit |
| Music playing | Cover art on the left, the song and artist scrolling through the middle, a live equalizer on the right. When paused it stays on the same player, with the text stopped and dimmed |
| Screen recording | Pulsing record dot, `REC`, and the running time |
| Microphone / camera in use | Mic glyph and an orange dot; for the camera, a camera glyph and a green dot |
| Timer | A ring that fills as time runs out, and the time left. At zero a message and an alarm sound |
| Stopwatch | The running time. It keeps going across restarts |
| Next meeting | 15 minutes before an event: the title scrolling past and a countdown, then a "Starting now" message |
| Script activities | Any script can put a live activity in the island: glyph, progress ring, value, title |
| Bluetooth devices | Headphones, speakers, keyboards, mice, controllers: the device's name and battery when it connects, and a message when it disconnects |
| Two at once | The second activity splits off into its own bubble. Click the bubble to open that one |
| Play on | The speaker button in the player lists every audio output (speakers, headphones, Bluetooth, HDMI) to switch to |
| Volume / brightness | The island stretches into a slim level bar |
| Plugged in / low battery | `Charging 80%` or `Low Battery 10%` |
| Track change | A short now-playing card |
| Click (idle) | The time, date, next meeting and battery, plus one-tap 5, 15 and 25 minute timers and a stopwatch |
| Click | Expands into a full player (seekable progress, prev/play/next). While recording it shows the recording with a Stop button, with the player underneath if music is on. With nothing live it shows the time, date and battery |

Mouse:

* **Left click**: expand or collapse. The island also closes when the pointer leaves it.
* **Middle click**: play/pause.
* **Scroll**: change the volume.

| | | |
|---|---|---|
| ![The full player, washed in the album cover](assets/player.webp) | ![Clicking the resting island: time, battery and one-tap timers](assets/quick-actions.webp) | ![A script reporting build progress in the island](assets/live-activity.webp) |
| The full player | Quick timers and a stopwatch | Live progress from your own scripts |

## Look

The island is drawn as a piece of dark glass in your theme's colors: a body
shaded slightly from top to bottom with a hairline rim, words set in iA
Writer Quattro (Omarchy ships it) with numbers and icons in your theme's
monospace. A thin light along its lower edge shows what it's doing: a faint
accent line when idle, pulsing in the music's color while something plays,
draining orange as a timer runs down, red while recording, filling as a
script reports progress, and a bead of light running across when a
notification arrives or the charger goes in. The expanded player shows a
soft wash of the album cover behind it.

It sits in the middle of the screen until you move it: grab the island
anywhere and drag it sideways to slide it along the top. It stays where you
let go and catches on the middle as it passes. Slid all the way into a
corner it conforms to it: the notch lies flush in the corner, and the
floating island becomes a tab growing out of the screen edge. A plain click
still opens it.

Its shape is yours to set (see the settings panel below):

* **Corners** run from crisp to a full pill. The default is in between:
  clearly rounded, never a blob.
* **Shoulders** are the sweeps that carry the top edge down into a notch,
  from none to wide.
* **Width**: how wide the island rests, from a stub to a long bar. It still
  grows to fit what it has to say.
* **Thickness**: *Regular* is the pill; *Thin* and *Hairline* rest as a line
  of light instead. The line thickens into the pill as the pointer comes
  near, so it is as easy to click as ever, takes the color of what is going
  on (accent while notifications wait, red while recording, a timer draining
  along it), and flashes when something arrives.
* **Liquid motion**: slid along the edge, the body leans back from the
  motion, swings past and settles.
* **Color, accent and opacity**: follow the theme or pick your own. A
  see-through body blurs what is behind it on Hyprland.

The cards inside (inbox rows, settings rows, the side panel's widgets) follow
the same corners dial as the body, so a crisp island is crisp all through.

## The side panel

The island has three sizes, two clicks apart: the **sliver** resting at the
top, the **modal** it opens into, and the **side panel**, where it pops out
and docks against the right edge of the screen like macOS's Notification
Center. Open the island and click the dock button beside the cog (󱂫). It
stays docked until you undock it (the same button, or Settings → Side),
across restarts too.

Docked, the panel takes its room like a window: the others stop at it
instead of running underneath. The arrow in its corner tucks it away, and
the windows take the room back. All that is left is a sliver of light on
the screen edge; rest the pointer on that edge (or click the sliver) and the
panel comes back out, with a wiggle as it arrives. The sliver takes the
accent color while notifications wait.

Top to bottom it holds:

* **Notifications**, as in the inbox: stacks by app, the bell to mute an
  app, snooze, Clear, Do Not Disturb, and the mode switch under the header
  (hover a mode to read what it does).
* **What is playing**, while something is: the cover, the track, previous,
  play or pause, next, and a hairline for how far through it is.
* **Reminders**, while any are pending (`omarchy reminder 30 "Check the
  oven"`): soonest first, each with how long is left in the unit that suits
  it (`42 sec`, `12 min`, `7 hr 12 min`, `2 days 5 hr`) and a ring that
  empties as it comes due. The last five minutes take the accent color.
  Point at one to read when it is due instead.
* **The month**: today filled, a dot under days with something on, and
  each day darker the more of it is booked: its events' hours against an
  eight-hour day, so a full day is the darkest. Two meetings at once count
  once, and all-day events and ones your calendar shows as free book no
  hours. Click a day to see what it holds and how long that comes to
  (`5 hr 30 min booked`), an event to open its link, the month's name to
  come back to today.
* **The clock** at the foot, in one of four faces. Click it to move on to the
  next, or hover it and pick from the dots:
  * **Modern**: the time set large and light, with a hairline that fills as
    the minute goes by.
  * **Analog**: a dial with a ticking second hand.
  * **Retro**: a bedside LED clock, lit segments glowing over the ghosts of
    the ones that are off, the colon blinking.
  * **Flip**: split-flap cards whose leaves fall as the numbers change.

A short screen keeps the notifications and gives up the day's events first,
then all but the soonest reminder, then the month, then that last reminder,
then the clock.

With nothing waiting, the empty list has a **minefield** to play: dim until
the pointer comes to it. Click a tile to dig (the first dig is always safe),
right click to flag a mine, click a number that has all its flags to dig the
rest around it. Clear every tile that hides nothing. Settings → Side turns
it off.

While the panel is out, a new notification lands straight in its list and
the island's light flashes, instead of a banner dropping over your work;
time-sensitive ones still show as banners. The pill carries on above it as
usual, and if the island is parked on the right and opens, the panel moves
down out of its way.

In the notch style the panel hangs from the screen edge the way the notch
hangs from the top, and grows out of it; in the island style it is a
floating card. Tiled windows make room for it; *Under* (Settings → Side)
lets it lie over them instead. Floating windows go where you put them.

## The settings panel

Open the island and click the cog in its top right corner: whatever was
showing slides away and the settings slide in. Five pages, each applied as
you touch it and saved to `shell.json`:

| Page | What is on it |
|---|---|
| **Shape** | Notch or island, corners, shoulders, thickness, width, size, position |
| **Look** | Body color, accent, opacity, blur, shadow, music glow, liquid motion |
| **Pill** | What the resting pill shows, its face, 12/24-hour clock, open on hover, keep windows below, hide when idle, which changes it announces |
| **Alerts** | Mode, Do Not Disturb, banners or a flash, how long banners stay, previews, stacking, sound, muted apps |
| **Side** | Dock or undock the side panel, whether the screen edge brings a hidden one back, its clock face, seconds, the month, its width, whether windows make room for it, and the minefield |

The pill shows whichever of these you pick, flipping through them: the
**time**, the **date**, **alerts** (how many notifications wait, the
time-sensitive ones counted apart), **status** (snoozed or active), the
**mode** you are in, the **battery**, and the next **event**. A pick with
nothing to report right now (no alerts, not snoozed, no mode) steps aside for
the others, and shows only when it is all you picked.

## Notifications

The island is also your notification daemon. On first run it disables
Omarchy's own `omarchy.notifications` service (only one program can receive
notifications), and it answers the same `omarchy-shell notifications ...`
commands, so Omarchy's keybinds and scripts keep working:

| | |
|---|---|
| ![A notification banner with Reply and Mark as Read buttons](assets/notification.webp) | ![The inbox with three missed notifications and Clear all](assets/inbox.webp) |
| A notification with its actions | Everything you missed, in the inbox |

* **New notification**: it drops out of the island as a banner with the app
  icon, title and body, plus the sender's buttons if it has any. Hovering
  keeps it up.
* **Click a notification**: runs the sender's action and focuses the app's
  window. Right-click or the × clears it without opening it.
* **Not clicked**: when the banner's time runs out the notification is not
  lost. It waits in the inbox, shown as a bell with a count, in the pill or as
  a bubble next to what's playing. The inbox survives shell restarts.
* **Inbox**: click the bell (or press `SUPER+SHIFT+ALT+,`) to see everything
  waiting. Click a row to open that app, × on a row to clear it, or
  **Clear** in the header for the lot. A cleared row turns to dust where it
  stood and the rows under it close up.
* **Snooze**: hover a row and click the moon (󰒲). It leaves the list for an
  hour, then comes back at the top with a flash of the island's light. The
  header counts the snoozed ones; click the count to have them back now.
  Snoozed notifications survive a restart.
* **Do not disturb** (`SUPER+CTRL+,`): nothing pops up, and everything still
  goes to the inbox. From the settings panel or the bell in the inbox it can
  also be timed: for an hour, or until 8 tomorrow morning.
* **Stacks**: several notifications from one app fold into a stack under the
  newest. Click it to spread them out, × to clear the app's lot.
* **Mute an app**: hover a notification in the inbox and use its bell: for
  an hour, for today, always, or only while the current mode is on. A muted
  app still lands in the inbox; it just shows no banner.
* **Modes**: say what you are doing and notifications behave to suit. Hover
  a mode in the settings (or in the side panel) to read what it does:
  * **Work**, heads down: banners shrink to a flash of the island's light
    and wait in the inbox, and previews are hidden while your screen is
    recorded.
  * **Personal**, off the clock: notifications arrive as you have set them,
    except from the apps you silence for Personal (work chat, mail).
  * **Play**, do not interrupt: nothing pops up, flashes or chimes; it all
    waits in the inbox.

  Time-sensitive notifications show in every mode. Each mode also keeps its
  own list of apps to hold back (the bell on a notification, *In Work*), and
  the pill can show the mode you are in.
* **Flash only**: instead of a banner the island's light flashes and the
  notification waits in the inbox. Time-sensitive (critical) ones still show.
* **Previews** can be hidden always, or only while the screen is being
  recorded. **Sound** plays a chime on arrival.
* `SUPER+,` clears the newest, `SUPER+SHIFT+,` clears everything,
  `SUPER+ALT+,` opens the newest.

Omarchy's own quick feedback toasts ("Theme changed" and similar) show as
banners but don't pile up in the inbox.

To go back to Omarchy's notifications, set `"notifications": false` in the
island's settings. Disabling or removing the plugin also hands
notifications back automatically.

## Install

```bash
omarchy plugin add https://github.com/Arjun010011/omarchy-dynamic-island --enable
```

Or from a checkout:

```bash
./dev-install.sh
omarchy-shell shell rescanPlugins
omarchy plugin enable omarchy-dynamic-island
```

## Settings

Settings live in the plugin's entry in `~/.config/omarchy/shell.json`. On
first start the island fills that entry with every setting below at its
default, so you only change values; any you set yourself are kept. Changes
apply as soon as you save the file.

```json
"plugins": [
  { "id": "omarchy-dynamic-island", "style": "island", "scale": 1.1 }
]
```

| Key | Default | Meaning |
|---|---|---|
| `style` | `"notch"` | `"notch"` is attached to the top edge like a MacBook notch; `"island"` floats just below it |
| `corners` | `50` | How round the corners are, from `0` (crisp) to `100` (a full pill) |
| `flare` | `60` | How wide the notch's shoulders are, from `0` (none) to `100` |
| `collapsedWidth` | `126` | How wide the resting island is, from `40` to `400`; it still grows to fit its text |
| `thickness` | `"regular"` | `"thin"` or `"hairline"`: the resting island is a line of light that thickens as the pointer comes near |
| `liquid` | `true` | Lean and settle like a liquid when slid along the edge |
| `background` | `"theme"` | `"theme"` uses the theme background; `"black"` is true black like the hardware island; or a hex color like `"#0f172a"` |
| `accent` | `"theme"` | `"theme"` or a hex color for the highlights |
| `opacity` | `100` | How solid the body is, from `30` to `100` |
| `blur` | `true` | Blur what is behind a see-through body (Hyprland; a rule is added to the running compositor, nothing is written to its config) |
| `shadow` | `true` | A soft shadow under the island |
| `idleShow` | `["time", "date", "battery", "event", "status"]` | What the pill flips through: any of `"time"`, `"date"`, `"alerts"`, `"status"`, `"mode"`, `"battery"`, `"event"` |
| `banners` | `"show"` | `"flash"` flashes the island's light instead of showing a banner (time-sensitive ones still show) |
| `bannerSeconds` | `6` | How long a banner stays |
| `previews` | `"always"` | `"private"` hides a banner's text while the screen is recorded; `"never"` always hides it |
| `groupNotifications` | `true` | Stack the inbox by app |
| `notificationSound` | `false` | Play a chime when a notification arrives |
| `snoozeMinutes` | `60` | How long a snoozed notification stays away |
| `sideOpen` | `false` | The side panel is docked on the right edge |
| `sideTucked` | `false` | The docked panel is tucked away at the screen edge |
| `sideEdge` | `true` | Resting the pointer on the screen edge brings a tucked panel back; `false` leaves that to a click on the sliver |
| `sideClock` | `"modern"` | The panel's clock face: `"modern"`, `"analog"`, `"retro"` or `"flip"` |
| `sideSeconds` | `true` | Show seconds on the panel's clock (the second hand, the blinking colon, the seconds card) |
| `sideCalendar` | `true` | Show the month in the panel |
| `sideWidth` | `360` | How wide the panel is, from `300` to `520` |
| `sidePush` | `true` | Windows make room for the panel; `false` lets it lie over them |
| `sideGame` | `true` | A minefield to play in the panel when no notifications wait |
| `idle` | `"pill"` | `"hidden"` removes the pill when nothing is live |
| `idleFace` | `"ticker"` | What the resting pill shows: `"ticker"`, `"clock"`, `"lens"` (a camera lens, like the hardware island) or `"none"` |
| `scale` | `1` | Size multiplier (0.6–2) |
| `topMargin` | `6` | Gap above the island in `island` style |
| `reserveSpace` | `true` | Keep a strip free across the top for the island. `false` lets windows fill the top of the screen and the island/notch sits over them, so no empty band is left beside it |
| `keybind` | `"SUPER + ALT + I"` | Key that toggles `reserveSpace`. The island adds it to `~/.config/hypr/bindings.lua` (skipped if the key is already taken) and removes it on uninstall; `false` for none |
| `monitor` | `"primary"` | `"primary"`, `"focused"`, or a monitor name like `"eDP-1"` |
| `position` | `"center"` | Where it sits across the top: `"left"`, `"center"`, `"right"`, or a number from `0` to `100` (percent across the screen). Dragging the island sideways sets this |
| `layer` | `"top"` | `"overlay"` keeps it above fullscreen windows |
| `expandOnHover` | `false` | Open on hover instead of on click |
| `clockFormat` | `"h:mm AP"` | Qt date format for the expanded clock |
| `mediaLingerSeconds` | `30` | How long a paused track stays in the island |
| `notchWidth`, `notchHeight`, `notchRadius` | `0` | Fit a real display cutout: see below |
| `visualizerColor` | `"accent"` | `"artwork"` colors the equalizer and glow from the album cover |
| `textFont` | `"iA Writer Quattro V"` | Font for words; `"theme"` uses your theme font everywhere |
| `glow` | `false` | Soft light behind the island in the music's color |
| `calendars` | `[]` | iCalendar links or files for the next-meeting activity, e.g. `["https://…/basic.ics", "~/cal.ics"]` |
| `calendarLeadMinutes` | `15` | How early a meeting appears |
| `holidays` | `"auto"` | Public holidays: `"auto"` (from the timezone), `"off"`, or a country code |
| `timerSound` | `true` | Play the alarm sound when a timer ends |
| `bluetooth`, `camera`, `calendar` | `true` | Turn those activities off |
| `notifications` | `true` | Show notifications in the island (replaces Omarchy's notification popups) |
| `inbox` | `true` | Show the bell for notifications waiting in the inbox |
| `osd` | `true` | Show Omarchy's on-screen popups (volume, brightness, mic, …) in the island instead of at the bottom |
| `volume`, `brightness`, `charging`, `trackChange`, `recording`, `mic` | `true` | Turn individual activities off |

The island also replaces Omarchy's on-screen display: the popups at the
bottom of the screen for volume, brightness, microphone mute, keyboard
backlight, audio output, touchpad, power actions and downloads. It turns off
Omarchy's `omarchy.osd` plugin and answers the same `omarchy osd` calls, so
every key and script that popped the OSD now shows in the island. Set
`"osd": false` to go back to Omarchy's popups.

## Uninstalling

Disabling or removing the plugin gives back everything it took over: Omarchy's
notifications and on-screen display are switched back on, and its keybinding
is removed from `bindings.lua`. The plugin checks a
few seconds after it unloads, so a shell restart doesn't trigger this.

## Calendar

Open it by clicking the island when nothing is playing and then the date
(or the 󰃭 button), by clicking a meeting in the island, or with
`omarchy-shell dynamic-island calendar` (bind it to a key if you like).

![The calendar: a month view with event dots and the selected day's meetings](assets/calendar.webp)

It shows the month with today highlighted and a dot on every day that has
something on it; click a day to see its events, and click an event to open
its meeting link (Meet, Zoom, Teams). Press **+** to paste a calendar link (they are kept in
`~/.config/omarchy/dynamic-island/calendars.json`);
each added calendar has an × to remove it. Scripts can do the same with
`omarchy-shell dynamic-island addCalendar <link>` / `removeCalendar <link>`.

**Holidays** are on out of the box: the island picks your country from the
system timezone and shows its public holidays and festivals (from Google's
holiday calendars) as all-day entries, with today's festival next to the
date. In the calendar's **+** panel, tap **Holidays** to choose another
country (24 are available) or turn them off. The `"holidays"` setting does the
same: `"auto"`, `"off"`, or a country code like `"IN"`.

Any calendar that can give you an `.ics` link works:

* **Google Calendar**: Settings → your calendar → Integrate calendar → **"Secret
  address in iCal format"**. The "Public address" only works if the calendar
  is public (otherwise Google answers 404). Each calendar, and each Google
  account (personal, work), has its own secret address. Google refreshes these
  feeds on its own schedule, so a brand-new event can take a few hours to appear
* **iCloud**: share the calendar as a public calendar (a `webcal://` link works)
* **Outlook**: Settings → Shared calendars → Publish a calendar → ICS link
* **Nextcloud and Fastmail**: the calendar's export or subscription link

Local `.ics` files also work. Feeds are re-read every 15 minutes. Daily,
weekly, monthly and yearly repeats (birthdays) are understood; times with a
time zone are read as local time. The island takes keyboard input only while
the link field is open.

## MacBook notch

On a MacBook with a notch, keep the default `"style": "notch"` and set the island to the
size of the notch so it looks like the notch itself coming alive:

```json
{ "id": "omarchy-dynamic-island", "style": "notch",
  "background": "black", "notchWidth": 200, "notchHeight": 32, "notchRadius": 10 }
```

`notchWidth` and `notchHeight` are in the same pixels as the rest of the
island. Adjust them until the idle island exactly covers the cutout; the
settings apply as soon as you save. Live activities then grow out to both
sides of the camera, like on an iPhone. This hasn't been tried on Apple
Silicon hardware yet. If your notch area is hidden by the kernel (the
default on Asahi Linux), the island simply sits in the black band there.

## Scripting

```bash
omarchy-shell dynamic-island toast "Build finished" "0 errors" "󰄬" green
omarchy-shell dynamic-island toggle        # bind it to a key in hyprland.conf
omarchy-shell dynamic-island reserveSpace toggle   # on | off | toggle: windows below the island or under it
omarchy-shell dynamic-island position right        # left | center | right | 0-100: slide it along the top
omarchy-shell dynamic-island settings      # open the settings panel
omarchy-shell dynamic-island side toggle   # toggle | open | hide | close: the side panel (toggle: out or tucked at the edge)
omarchy-shell dynamic-island set opacity 80        # change any setting from the table above
omarchy-shell dynamic-island state         # JSON snapshot
omarchy-shell notifications dnd hour       # off | on | hour | tomorrow
omarchy-shell notifications mode work      # work | personal | play | off
omarchy-shell notifications mute Slack today       # hour | today | always; `unmute Slack` undoes it
omarchy-shell notifications modeMute play Slack    # keep an app quiet while a mode is on
omarchy-shell notifications snooze "Standup" 30    # snooze the ones with that in the title (minutes; an hour if left out)
omarchy-shell notifications wake           # bring every snoozed one back now
omarchy-shell dynamic-island demo media    # preview: media paused split recording mic recording-expanded
                                           # volume brightness charging lowbattery notification
                                           # notification-actions inbox reminders calendar (off ends it)
                                           # track toast expanded idle-expanded timer stopwatch
                                           # activity calendar camera device outputs off
```

Timers, the stopwatch, and live activities for your own scripts:

```bash
omarchy-shell dynamic-island timer 25m "Focus"     # also 90s, 1h30m, 10:00, or plain minutes
omarchy-shell dynamic-island timerToggle           # pause / resume
omarchy-shell dynamic-island timerCancel
omarchy-shell dynamic-island stopwatch toggle      # start | pause | toggle | reset

# Start or update a live activity (all fields optional):
omarchy-shell dynamic-island activity backup \
  '{"title":"Backing up","subtitle":"~/Projects","icon":"󰁯","progress":0.4,"value":"4/10","color":"green","ttl":600}'
# End it, optionally with a closing message:
omarchy-shell dynamic-island endActivity backup "Backup complete"
```

`ttl` (seconds) ends an activity by itself if the script dies without ending
it.

A toast's color can be `accent`, `green`, `orange`, `red`, `foreground` or a hex
value.

For example, to have a long command tell you when it's done:

```bash
make && omarchy-shell dynamic-island toast "make" "done" "󰄬" green \
     || omarchy-shell dynamic-island toast "make" "failed" "󰅚" red
```

## Development

`dev-install.sh` copies the working tree into
`~/.config/omarchy/plugins/omarchy-dynamic-island` and validates it. The
shell does not always pick up a changed entry file for a keep-loaded panel on
hot reload, so run `omarchy restart shell` after editing `Island.qml`.

Tests (the model's rules, the drag, the settings controls, the flip card,
the minefield and the dust) run without the shell:

```bash
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -import tests/stubs -input tests/
```

Files:

* `Island.qml`: state machine, data sources, window and IPC
* `IslandModel.js`: pure logic (sizes, priorities, formatting, player choice,
  position, the outline, colors, the pill's glances, modes and mutes,
  snoozing, the side panel's states and what it has room for, the clock's
  hands and LED segments, the minefield's rules, the grains of the dust,
  the wording of a countdown, how booked a day is)
* `Notifications.qml`: the notification server, inbox, Do Not Disturb, mutes and modes
* `Reminders.qml`: Omarchy's pending reminders, asked for while the side
  panel is out
* `SlideHandler.qml`: the drag that slides the island along the top
* `SideDock.qml`: the side panel's own layer on the right edge of the screen;
  `views/SidePanel.qml` is what it holds, with `SideMedia.qml`,
  `SideReminders.qml`, `SideCalendar.qml`, `Minefield.qml` and the clock faces (`ClockModern`,
  `ClockAnalog`, `ClockRetro` with `SevenSegment`, `ClockFlip` with
  `FlipCard`)
* `views/Dust.qml`: a cleared notification turning to dust (a canvas fed a
  picture of the row; no shaders to build)
* `views/`: one file per island state, plus shared pieces; `SettingsView.qml`
  and its controls (`Segmented`, `SliderBar`, `Toggle`, `Swatches`, `Chips`,
  `SettingRow`) are the settings panel
* `tests/stubs/`: stand-ins for the shell's `Util` and `Style`, for the tests only

## License

MIT
