import QtQuick
import Quickshell
import Quickshell.Io
import "IslandModel.js" as Model

// Omarchy's reminders (`omarchy reminder 30 "Check the oven"`), for the side
// panel to count down.
//
// They are systemd timers, so there is nothing to watch: the list is asked
// for when the panel comes out, when a notification arrives (setting, firing
// and clearing a reminder each send one), when the next one falls due, and
// now and then besides. Nothing runs while the panel is away.
Item {
  id: service

  property bool active: false
  // Soonest first: { id, label, at, span }. See Model.reminderList.
  property var list: []
  readonly property int count: list.length
  // Stand-ins for the demo; null for the real ones.
  property var sample: null

  function refresh() {
    if (active && sample === null) settle.restart()
  }
  function showSample(on) {
    sample = on ? Model.sampleReminders(Date.now()) : null
    if (sample !== null) list = sample
    else { list = []; refresh() }
  }
  function apply(raw) {
    if (sample !== null) return
    list = Model.remindersAhead(Model.reminderList(String(raw || "")), Date.now())
  }

  onActiveChanged: if (active) refresh()
  onListChanged: {
    due.stop()
    var wait = active ? Model.reminderWait(list, Date.now()) : 0
    if (wait > 0) { due.interval = wait; due.start() }
  }

  // A burst of notifications asks once.
  Timer {
    id: settle
    interval: 350
    onTriggered: {
      if (ask.running) settle.restart()
      else ask.running = true
    }
  }

  Timer {
    interval: 60000
    repeat: true
    running: service.active && service.sample === null
    onTriggered: service.refresh()
  }

  // The next one is due: it leaves the list, and the rest are asked for.
  Timer {
    id: due
    onTriggered: {
      service.list = Model.remindersAhead(service.list, Date.now())
      service.refresh()
    }
  }

  Process {
    id: ask
    command: ["omarchy-reminder", "show", "--json"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: service.apply(text)
    }
    // No such command, or it failed: nothing to show.
    onExited: function(exitCode) { if (exitCode !== 0 && service.sample === null) service.list = [] }
  }
}
