pragma Singleton
import QtQuick

// Stand-in for the shell's Util, so the island's own controls can be
// loaded by the tests without the shell.
QtObject {
  function alpha(color, a) {
    var c = Qt.darker(color, 1.0)
    return Qt.rgba(c.r, c.g, c.b, a)
  }
}
