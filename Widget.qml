import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// Spectrum analyser for the Omarchy bar, driven by diva-state's unix socket.
// Bars jump to DIVA's voice while she speaks, to the mic while she listens,
// sweep side to side like a scanner while she thinks, and idle into a slow
// sine ripple the rest of the time.
BarWidget {
  id: root
  moduleName: "jwh.diva-eq"

  readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") || ("/run/user/" + Quickshell.env("UID"))
  readonly property string socketPath: runtimeDir + "/diva/state.sock"

  readonly property int barCount: Math.max(3, Math.min(32, Number(setting("barCount", 13))))
  // Overall size multiplier (1.1 = 10% bigger): bar width, gaps and height.
  readonly property real scale: Math.max(0.5, Math.min(2, Number(setting("scale", 1))))
  readonly property real barW: Math.max(1, Number(setting("barWidth", 2))) * scale
  readonly property real barGap: Math.max(0, Number(setting("barGap", 2))) * scale
  // Tallest a bar may get; never taller than the bar itself allows.
  readonly property real maxBarH: Math.min(barSize - 4, (barSize - 10) * scale)
  readonly property string idleMode: String(setting("idleMode", "pulse"))

  property string divaState: "offline"
  property string speaker: ""        // Hermes profile last heard speaking
  property real level: 0
  property var bands: []
  property real phase: 0

  readonly property bool live: divaState === "speaking" || divaState === "listening"
  readonly property bool dimmed: divaState === "offline"
  readonly property bool thinking: divaState === "thinking"

  // Not readonly: it carries a ColorAnimation Behavior so theme/state changes fade.
  property color tint: divaState === "listening" ? Color.accent
                     : divaState === "speaking" ? Color.accent
                     : divaState === "thinking" ? Color.accent
                     : divaState === "offline" ? Color.muted
                     : Color.foreground

  // Height 0..1 for one bar, whatever the current state.
  function barValue(i) {
    if (live && bands.length > 0) {
      // Map our visual bar index onto however many bands the publisher sends.
      var src = Math.min(bands.length - 1, Math.round(i * (bands.length - 1) / Math.max(1, barCount - 1)))
      return Math.max(0, Math.min(1, bands[src]))
    }
    if (thinking) {
      // Scanner sweep: a soft bump eases back and forth, ~1.4 s per pass.
      var pos = (1 - Math.cos(phase * 0.7)) / 2 * (barCount - 1)
      var d = i - pos
      return 0.08 + 0.84 * Math.exp(-d * d / 2.4)
    }
    if (dimmed || idleMode === "flat") return 0.06
    if (idleMode === "hide") return 0
    // Idle ripple: a slow travelling wave so she looks alive but calm.
    var t = phase + i * 0.55
    var wave = (Math.sin(t) + Math.sin(t * 0.37 + 1.3)) / 2
    return 0.08 + 0.10 * (wave * 0.5 + 0.5)
  }

  visible: !(idleMode === "hide" && !live && !thinking)

  implicitWidth: vertical ? barSize : Math.round(barCount * barW + (barCount - 1) * barGap + 8)
  implicitHeight: vertical ? Math.round(barCount * barW + (barCount - 1) * barGap + 8) : barSize

  // Drives the idle ripple and the thinking sweep; stopped entirely while the
  // real spectrum is live so we're not burning frames for nothing.
  Timer {
    interval: 50
    repeat: true
    running: root.visible && !root.live && !root.dimmed && (root.idleMode === "pulse" || root.thinking)
    onTriggered: root.phase += 0.16
  }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: root.barGap
    rotation: root.vertical ? -90 : 0

    Repeater {
      model: root.barCount

      // Full-height cell: positioners manage x only, so the bar centres
      // itself inside its own cell rather than anchoring into the Row.
      Item {
        id: cell
        readonly property real v: root.barValue(index)
        width: root.barW
        height: root.barSize - 4

        Rectangle {
          anchors.centerIn: parent
          width: root.barW
          height: Math.min(root.barSize - 4, Math.max(root.barW, Math.round(root.maxBarH * cell.v) + root.barW))
          radius: root.barW / 2
          color: root.tint
          opacity: root.dimmed ? 0.28 : (0.45 + 0.55 * cell.v)

          Behavior on height {
            NumberAnimation { duration: root.live || root.thinking ? 55 : 220; easing.type: Easing.OutQuad }
          }
          Behavior on opacity {
            NumberAnimation { duration: root.live || root.thinking ? 55 : 220 }
          }
        }
      }
    }
  }

  Behavior on tint { ColorAnimation { duration: 350 } }

  Socket {
    id: sock
    path: root.socketPath
    connected: true
    parser: SplitParser {
      onRead: function (line) {
        try {
          var m = JSON.parse(line)
          if (m.state !== undefined) root.divaState = m.state
          if (m.speaker !== undefined) root.speaker = m.speaker
          if (m.level !== undefined) root.level = m.level
          if (m.bands !== undefined) root.bands = m.bands
        } catch (e) {}
      }
    }
    onConnectionStateChanged: {
      if (!sock.connected) {
        root.divaState = "offline"
        root.level = 0
        root.bands = []
      }
    }
  }

  // diva-state may restart (or not be running yet); keep knocking.
  Timer {
    interval: 3000
    repeat: true
    running: !sock.connected
    onTriggered: sock.connected = true
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton
    onEntered: if (root.bar) root.bar.showTooltip(root,
      (root.divaState === "speaking" && root.speaker ? root.speaker : "Hermes") + ": " + root.divaState)
    onExited: if (root.bar) root.bar.hideTooltip(root)
    onClicked: if (root.bar) root.bar.run("omarchy-launch-or-focus-tui diva")
  }
}
