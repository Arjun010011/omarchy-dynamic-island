import QtQuick
import qs.Commons
import "../IslandModel.js" as Model

// Something to do in an empty side panel: a minefield. Some of the tiles
// hide a mine. Dig a tile (click) and it shows how many mines touch it;
// flag the ones you have worked out (right click); click a number that has
// all its flags to dig the rest around it. Clear every tile that hides
// nothing to win. The first dig is always safe.
//
// It keeps quiet until the pointer comes to it: dim, no motion of its own.
// The rules are in IslandModel.js (mines*).
Item {
  id: field

  property var island: null
  // What the empty list would have said, kept above the board.
  property string caption: "No notifications"

  readonly property real unit: Math.max(0.01, island.s(1000) / 1000)
  readonly property var grid: Model.minesGrid(width / unit, height / unit)
  // Too little room for a board worth playing: the list says its piece alone.
  readonly property bool playable: grid !== null
  property var game: null
  property int seconds: 0
  readonly property string status: game ? game.status : "ready"
  readonly property bool over: status === "won" || status === "lost"
  readonly property int tile: island.s(Model.minesTile)
  readonly property int gap: island.s(Model.minesGap)
  readonly property bool awake: hover.hovered || status === "playing"
  // The wave that runs over the flags of a cleared field.
  property real cheer: 0

  function fresh() {
    game = grid ? Model.minesNew(grid.cols, grid.rows, grid.mines) : null
    seconds = 0
    cheer = 0
  }

  onGridChanged: if (!grid || !game || game.cols !== grid.cols || game.rows !== grid.rows) fresh()
  Component.onCompleted: fresh()

  onStatusChanged: {
    if (status === "lost") shake.restart()
    else if (status === "won") wave.restart()
  }

  Timer {
    interval: 1000
    repeat: true
    running: field.visible && field.status === "playing"
    onTriggered: field.seconds += 1
  }

  HoverHandler { id: hover }

  Column {
    visible: field.playable && field.game !== null
    anchors.centerIn: parent
    width: board.width
    opacity: field.awake ? 1 : 0.62

    Behavior on opacity { NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }

    // ------------------------------------------------------------ above
    Item {
      width: parent.width
      height: island.s(Model.minesHead)

      Text {
        anchors.left: parent.left
        anchors.right: tally.left
        anchors.rightMargin: island.s(8)
        anchors.verticalCenter: parent.verticalCenter
        text: field.caption
        textFormat: Text.PlainText
        renderType: Text.NativeRendering
        elide: Text.ElideRight
        font.family: island.textFamily
        font.pixelSize: island.f(12)
        color: island.fgDim
      }

      Row {
        id: tally
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: island.s(6)

        // Mines not flagged yet.
        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: "󰈻"
          textFormat: Text.PlainText
          font.family: island.fontFamily
          font.pixelSize: island.f(11)
          color: island.accentColor
        }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: String(Model.minesLeft(field.game))
          textFormat: Text.PlainText
          renderType: Text.NativeRendering
          font.family: island.fontFamily
          font.pixelSize: island.f(11)
          color: island.fgDim
        }
        Text {
          visible: field.status !== "ready"
          anchors.verticalCenter: parent.verticalCenter
          text: Model.minesClock(field.seconds)
          textFormat: Text.PlainText
          renderType: Text.NativeRendering
          font.family: island.fontFamily
          font.pixelSize: island.f(11)
          color: island.fgDim
        }
        // A new field.
        IconButton {
          visible: field.status !== "ready"
          anchors.verticalCenter: parent.verticalCenter
          implicitWidth: island.s(22)
          glyph: "󰑐"
          glyphSize: island.f(12)
          color: island.fg
          fontFamily: island.fontFamily
          opacity: hovered ? 1 : 0.6
          onClicked: field.fresh()
        }
      }
    }

    // ------------------------------------------------------------ board
    Item {
      id: board
      width: field.game ? field.game.cols * (field.tile + field.gap) - field.gap : 0
      height: field.game ? field.game.rows * (field.tile + field.gap) - field.gap : 0

      property real jolt: 0
      transform: Translate { x: board.jolt }

      // A mine went off.
      SequentialAnimation {
        id: shake
        NumberAnimation { target: board; property: "jolt"; to: -island.s(5); duration: Style.duration(45) }
        NumberAnimation { target: board; property: "jolt"; to: island.s(5); duration: Style.duration(70) }
        NumberAnimation { target: board; property: "jolt"; to: -island.s(3); duration: Style.duration(60) }
        NumberAnimation { target: board; property: "jolt"; to: 0; duration: Style.duration(80); easing.type: Easing.OutCubic }
      }
      // The field is clear.
      NumberAnimation {
        id: wave
        target: field
        property: "cheer"
        from: 0; to: 1
        duration: Style.duration(900)
      }

      Repeater {
        model: field.game ? field.game.cols * field.game.rows : 0

        Item {
          id: cell
          required property int index
          readonly property var g: field.game
          readonly property bool open: g !== null && g.open[index] === true
          readonly property bool flagged: g !== null && g.flags[index] === true
          readonly property bool mine: g !== null && g.mines !== null && g.mines[index] === true
          readonly property int near: g !== null && g.near !== null ? g.near[index] : 0
          readonly property bool lost: g !== null && g.status === "lost"
          readonly property bool hit: g !== null && g.hit === index
          // On a loss the mines show, and a flag on a clear tile is wrong.
          readonly property bool bare: open || (lost && mine && !flagged)
          readonly property bool wrong: lost && flagged && !mine
          readonly property real away: Model.minesDistance(g, index)
          readonly property real bump: field.status === "won" && flagged
            ? Math.max(0, 1 - Math.abs(field.cheer * 18 - 1.5 - away) / 1.5) : 0

          x: g ? (index % g.cols) * (field.tile + field.gap) : 0
          y: g ? Math.floor(index / g.cols) * (field.tile + field.gap) : 0
          width: field.tile
          height: field.tile

          // The lid: it lifts in a ripple spreading from where the move was.
          property real lid: bare ? 0 : 1
          Behavior on lid {
            SequentialAnimation {
              PauseAnimation { duration: Style.duration(Math.round(cell.away * 24)) }
              NumberAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic }
            }
          }

          // What is under it.
          Rectangle {
            anchors.fill: parent
            visible: cell.lid < 1
            radius: island.innerRadius * 0.6
            color: cell.hit ? Util.alpha(island.urgentColor, 0.32) : Util.alpha(island.fg, 0.028)
          }
          Text {
            visible: cell.open && cell.near > 0
            anchors.centerIn: parent
            opacity: 1 - cell.lid
            text: String(cell.near)
            textFormat: Text.PlainText
            renderType: Text.NativeRendering
            font.family: island.fontFamily
            font.pixelSize: island.f(12)
            font.weight: Font.DemiBold
            color: cell.near === 1 ? Util.alpha(island.fg, 0.78)
              : (cell.near === 2 ? island.accentColor
              : (cell.near === 3 ? island.greenColor
              : (cell.near === 4 ? island.orangeColor : island.urgentColor)))
          }
          Rectangle {
            visible: cell.mine && cell.lost && !cell.flagged
            anchors.centerIn: parent
            opacity: 1 - cell.lid
            width: Math.round(field.tile * 0.36)
            height: width
            radius: width / 2
            color: cell.hit ? island.urgentColor : Util.alpha(island.fg, 0.7)
          }

          Rectangle {
            anchors.fill: parent
            visible: cell.lid > 0.01
            opacity: cell.lid
            scale: (0.84 + 0.16 * cell.lid) * (1 + 0.22 * cell.bump)
            radius: island.innerRadius * 0.6
            color: cell.bump > 0.02 ? Util.alpha(island.accentColor, 0.1 + 0.3 * cell.bump)
              : Util.alpha(island.fg, mouse.containsMouse && !field.over ? 0.17 : 0.085)

            Text {
              visible: cell.flagged
              anchors.centerIn: parent
              text: "󰈻"
              textFormat: Text.PlainText
              font.family: island.fontFamily
              font.pixelSize: island.f(13)
              color: cell.wrong ? Util.alpha(island.fg, 0.35) : island.accentColor
            }
          }

          MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(event) {
              if (field.over) { field.fresh(); return }
              if (event.button === Qt.RightButton) field.game = Model.minesFlag(field.game, cell.index)
              else if (event.button === Qt.MiddleButton || cell.open) field.game = Model.minesChord(field.game, cell.index)
              else field.game = Model.minesDig(field.game, cell.index)
            }
          }
        }
      }
    }

    // ------------------------------------------------------------ below
    Item {
      width: parent.width
      height: island.s(Model.minesFoot)

      Text {
        anchors.centerIn: parent
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: field.status === "won" ? "Field cleared in " + Model.minesClock(field.seconds) + "  ·  click for another"
          : (field.status === "lost" ? "That was a mine  ·  click to try again"
          : (field.status === "ready" ? "Click to dig  ·  right click to flag" : ""))
        textFormat: Text.PlainText
        renderType: Text.NativeRendering
        elide: Text.ElideRight
        font.family: island.textFamily
        font.pixelSize: island.f(10)
        color: field.status === "won" ? island.accentColor : island.fgDim
        opacity: field.awake || field.over ? 1 : 0

        Behavior on opacity { NumberAnimation { duration: Style.duration(200) } }
      }
    }
  }
}
