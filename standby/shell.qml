import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
  id: root

  settings.watchFiles: false

  // Live system telemetry (privacy-safe: no IP address or SSID)
  property int prevCpuTotal: 0
  property int prevCpuIdle: 0
  property int cpuPct: 10
  property var cpuHistory: [10, 12, 11, 14, 12, 15, 13, 12, 14, 11, 13, 15, 12, 11, 13, 14, 12, 11, 13, 12, 14, 12, 11, 10]
  property int memPct: 0
  property string memUsedGb: "0.0"
  property string memTotalGb: "0.0"
  property string diskFree: "0"
  property int diskPct: 0
  property int tempC: 0
  property int batPct: 100
  property string batStatus: "AC"
  property string uptimeStr: "0h 0m"
  property string netState: "ONLINE"
  property string netType: "Wi-Fi"
  property int agy5h: -1
  property int agyWk: -1
  property int codex5h: -1
  property int codexWk: -1
  property string osVersion: "Omarchy"

  // Live 12-hour clock + full date (explicit 1-12 conversion; Qt "h:mm" without AP is 24h)
  function formatClock12(now) {
    var h = now.getHours() % 12
    if (h === 0) h = 12
    var m = String(now.getMinutes()).padStart(2, "0")
    return h + ":" + m
  }
  function formatAp(now) {
    return now.getHours() >= 12 ? "PM" : "AM"
  }
  property string clockMain: formatClock12(new Date())
  property string clockSec: Qt.formatTime(new Date(), "ss")
  property string clockAp: formatAp(new Date())
  property string clockDay: Qt.formatDate(new Date(), "dddd").toUpperCase()
  property string clockDate: Qt.formatDate(new Date(), "MMMM dd, yyyy").toUpperCase()

  function fmtAi(p5, pwk) {
    if (p5 < 0 && pwk < 0) return "—"
    if (pwk < 0) return p5 + "% 5h"
    return p5 + "% 5h  ·  " + pwk + "% wk"
  }

  // 5 Panoramic Side-Scrolling Scenes (28s hold + 1.8s smooth horizontal slide)
  readonly property var sceneLabels: [
    "01 · SCHEMATIC",
    "02 · ORBITAL",
    "03 · NEURAL",
    "04 · MOLECULAR",
    "05 · SIGNAL"
  ]
  readonly property int sceneCount: 5
  readonly property real sceneHoldSec: 28.0
  readonly property real sceneSlideSec: 1.8
  readonly property int startSceneOffset: {
    var raw = Number(Quickshell.env("STANDBY_START_SCENE"))
    return (!isNaN(raw) && raw >= 0 && raw < 5) ? Math.floor(raw) : 0
  }
  readonly property string telemetryScript: decodeURIComponent(Qt.resolvedUrl("telemetry.sh").toString().replace(/^file:\/\//, ""))

  // Calm sci-fi computation log for Scene 05
  property int scifiStep: 0
  readonly property var scifiOps: [
    "0x4F2A  TENSOR.SOLVE    [OK]",
    "0x7B19  SYNAPSE.ROUTE   99.4%",
    "0x2C8E  VECTOR.ALIGN    Δ0.002",
    "0x9E04  SPECTRAL.LOCK   142.8Hz",
    "0x5A31  PHASE.COHERENCE 0.998",
    "0x1D6F  MESH.TOPOLOGY   SYNC",
    "0x8C42  QUANTUM.HASH    PASS",
    "0x3F90  HEURISTIC.OPT   CONVERG"
  ]
  Timer {
    interval: 2800
    running: true
    repeat: true
    onTriggered: root.scifiStep = (root.scifiStep + 1) % root.scifiOps.length
  }

  // Graceful dismissal arming
  property bool armed: false
  Timer {
    interval: 650
    running: true
    repeat: false
    onTriggered: root.armed = true
  }

  function dismiss() {
    if (!root.armed) return
    Qt.quit()
  }

  // Clock tick (1 Hz)
  Timer {
    interval: 1000
    running: true
    repeat: true
    onTriggered: {
      var now = new Date()
      root.clockMain = root.formatClock12(now)
      root.clockSec = Qt.formatTime(now, "ss")
      root.clockAp = root.formatAp(now)
      root.clockDay = Qt.formatDate(now, "dddd").toUpperCase()
      root.clockDate = Qt.formatDate(now, "MMMM dd, yyyy").toUpperCase()
    }
  }

  // Live telemetry poll (every 2s)
  Process {
    id: telemetryProc
    command: ["bash", root.telemetryScript]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var line = text.trim()
        if (!line) return
        try {
          var d = JSON.parse(line)
          if (root.prevCpuTotal > 0 && d.cpuTotal > root.prevCpuTotal) {
            var dt = d.cpuTotal - root.prevCpuTotal
            var di = d.cpuIdle - root.prevCpuIdle
            var pct = Math.max(0, Math.min(100, Math.round(((dt - di) * 100) / dt)))
            root.cpuPct = pct
            var hist = root.cpuHistory.slice(1)
            hist.push(pct)
            root.cpuHistory = hist
          }
          root.prevCpuTotal = d.cpuTotal
          root.prevCpuIdle = d.cpuIdle
          root.memPct = d.memPct
          root.memUsedGb = d.memUsedGb
          root.memTotalGb = d.memTotalGb
          root.diskFree = d.diskFree
          root.diskPct = d.diskPct
          root.tempC = d.tempC
          root.batPct = d.batPct
          root.batStatus = d.batStatus
          root.uptimeStr = d.uptime
          root.netState = d.netState
          root.netType = d.netType
          root.agy5h = d.agy5h
          root.agyWk = d.agyWk
          root.codex5h = d.codex5h
          root.codexWk = d.codexWk
          root.osVersion = String(d.osVer || "Omarchy")
        } catch (e) {}
      }
    }
  }

  Timer {
    interval: 2000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: if (!telemetryProc.running) telemetryProc.running = true
  }

  // Smooth ~22 FPS animation clock (silky holographic motion, noticeably cooler on CPU/iGPU)
  property real elapsed: 0.0
  Timer {
    interval: 45
    running: true
    repeat: true
    onTriggered: root.elapsed += 0.045
  }

  // Holographic Palette (Ice-Cyan + Molten Amber + Bio-Teal)
  readonly property color bgVoid: "#010409"
  readonly property color cyanHot: "#e2fdff"
  readonly property color cyanBright: "#3eeeff"
  readonly property color cyanMain: "#00c8f0"
  readonly property color cyanMid: "#0c5e78"
  readonly property color cyanDark: "#062332"
  readonly property color goldBright: "#ffbe48"
  readonly property color goldMain: "#ff9214"
  readonly property color tealBright: "#2ef2c4"
  readonly property color alertRed: "#ff4d3d"
  readonly property color textBright: "#e8fdff"
  readonly property color textSoft: "#76bfd2"
  readonly property color textDim: "#40778a"

  // Precomputed 3D Neural Sphere (28 nodes)
  readonly property var neuralMesh: {
    var nodes = []
    var n = 28
    var golden = Math.PI * (3.0 - Math.sqrt(5.0))
    for (var i = 0; i < n; i++) {
      var y = 1.0 - (i / (n - 1)) * 2.0
      var rad = Math.sqrt(Math.max(0, 1.0 - y * y))
      var theta = golden * i
      nodes.push({ x: Math.cos(theta) * rad, y: y, z: Math.sin(theta) * rad })
    }
    var edges = []
    for (var a = 0; a < n; a++) {
      for (var b = a + 1; b < n; b++) {
        var dx = nodes[a].x - nodes[b].x
        var dy = nodes[a].y - nodes[b].y
        var dz = nodes[a].z - nodes[b].z
        if (dx * dx + dy * dy + dz * dz < 0.76) {
          edges.push({ a: a, b: b, gold: ((a + b) % 4 === 0) })
        }
      }
    }
    return { nodes: nodes, edges: edges }
  }

  // Detailed Dual-Shell 3D Turbine / Reactor Blueprint Wireframe (outer cowling + inner core + radial struts)
  readonly property var cadMesh: {
    var outerProf = [
      { y: -0.92, r: 0.34 },
      { y: -0.66, r: 0.64 },
      { y: -0.32, r: 0.90 },
      { y:  0.00, r: 0.98 },
      { y:  0.32, r: 0.88 },
      { y:  0.66, r: 0.58 },
      { y:  0.92, r: 0.30 }
    ]
    var segs = 16
    var verts = []
    var edges = []
    // Outer shell vertices
    for (var ri = 0; ri < outerProf.length; ri++) {
      var p = outerProf[ri]
      for (var si = 0; si < segs; si++) {
        var ang = (si / segs) * Math.PI * 2
        verts.push({ x: Math.cos(ang) * p.r, y: p.y, z: Math.sin(ang) * p.r, core: false })
      }
    }
    for (var r1 = 0; r1 < outerProf.length; r1++) {
      for (var s1 = 0; s1 < segs; s1++) {
        var cur = r1 * segs + s1
        var nxt = r1 * segs + ((s1 + 1) % segs)
        edges.push({ a: cur, b: nxt, major: (r1 === 2 || r1 === 3 || r1 === 4), core: false })
      }
    }
    for (var r2 = 0; r2 < outerProf.length - 1; r2++) {
      for (var s2 = 0; s2 < segs; s2 += 2) {
        edges.push({ a: r2 * segs + s2, b: (r2 + 1) * segs + s2, major: (s2 % 4 === 0), core: false })
      }
    }
    // Inner glowing cylindrical energy core + radial turbine struts
    var baseIdx = verts.length
    var coreY = [-0.55, 0.0, 0.55]
    var coreSegs = 8
    for (var ci = 0; ci < coreY.length; ci++) {
      for (var cs = 0; cs < coreSegs; cs++) {
        var ca = (cs / coreSegs) * Math.PI * 2
        verts.push({ x: Math.cos(ca) * 0.34, y: coreY[ci], z: Math.sin(ca) * 0.34, core: true })
      }
    }
    for (var c1 = 0; c1 < coreY.length; c1++) {
      for (var cs1 = 0; cs1 < coreSegs; cs1++) {
        var cCur = baseIdx + c1 * coreSegs + cs1
        var cNxt = baseIdx + c1 * coreSegs + ((cs1 + 1) % coreSegs)
        edges.push({ a: cCur, b: cNxt, major: true, core: true })
        if (c1 < coreY.length - 1) {
          edges.push({ a: cCur, b: cCur + coreSegs, major: false, core: true })
        }
      }
    }
    // Radial struts connecting center core ring to outer equator ring
    for (var st = 0; st < coreSegs; st++) {
      var coreMid = baseIdx + coreSegs + st
      var outerMid = 3 * segs + st * 2
      edges.push({ a: coreMid, b: outerMid, major: true, core: true })
    }
    return { verts: verts, edges: edges }
  }

  // Ambient drifting dust particles
  readonly property var particles: {
    var arr = []
    for (var i = 0; i < 28; i++) {
      var s1 = Math.sin(i * 12.9898) * 43758.5453
      var s2 = Math.sin(i * 78.233) * 43758.5453
      var s3 = Math.sin(i * 45.164) * 43758.5453
      var r1 = s1 - Math.floor(s1)
      var r2 = s2 - Math.floor(s2)
      var r3 = s3 - Math.floor(s3)
      arr.push({
        x: r1,
        y: r2 * 0.54,
        vx: (0.004 + r3 * 0.007) * (i % 2 === 0 ? 1 : -1),
        size: 1.0 + r3 * 1.5,
        gold: (i % 4 === 0),
        phase: r2 * Math.PI * 2
      })
    }
    return arr
  }

  // Reusable Segmented Holographic Meter
  component SegBar: Row {
    property real value: 0.0
    property color activeColor: root.cyanBright
    property int segments: 16
    spacing: 3
    height: 7

    Repeater {
      model: segments
      Rectangle {
        readonly property real threshold: (index + 0.5) / segments
        readonly property bool lit: value >= threshold
        width: Math.max(4, (parent.width - (segments - 1) * parent.spacing) / segments)
        height: parent.height
        radius: 1
        color: lit ? activeColor : root.cyanDark
        opacity: lit ? (0.76 + 0.24 * (index / segments)) : 0.55
      }
    }
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: win
      required property var modelData
      screen: modelData

      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: "omarchy-standby"
      color: root.bgVoid

      readonly property real uiScale: Math.min(width / 1366, height / 768)
      readonly property string monoFont: "JetBrainsMono Nerd Font"
      readonly property real splitY: height * 0.59

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
          event.accepted = true
          root.dismiss()
        }
      }

      Item {
        id: scene
        anchors.fill: parent
        opacity: 0.0
        Component.onCompleted: opacity = 1.0
        Behavior on opacity { NumberAnimation { duration: 750; easing.type: Easing.OutCubic } }

        // =====================================================================
        // PANORAMIC SIDE-SCROLLING HOLOGRAM CANVAS + BOTTOM HUD FRAMES
        // =====================================================================
        Canvas {
          id: hudCanvas
          anchors.fill: parent
          antialiasing: true

          Connections {
            target: root
            function onElapsedChanged() { hudCanvas.requestPaint() }
          }

          function easeInOutCubic(x) {
            return x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2
          }

          function glowArc(ctx, x, y, rad, a0, a1, lw, rgb, alpha) {
            ctx.save()
            ctx.lineCap = "butt"
            ctx.strokeStyle = "rgba(" + rgb + "," + (alpha * 0.18).toFixed(3) + ")"
            ctx.lineWidth = lw + 8
            ctx.beginPath(); ctx.arc(x, y, rad, a0, a1); ctx.stroke()
            ctx.strokeStyle = "rgba(" + rgb + "," + (alpha * 0.44).toFixed(3) + ")"
            ctx.lineWidth = lw + 2.5
            ctx.beginPath(); ctx.arc(x, y, rad, a0, a1); ctx.stroke()
            ctx.strokeStyle = "rgba(" + rgb + "," + alpha.toFixed(3) + ")"
            ctx.lineWidth = lw
            ctx.beginPath(); ctx.arc(x, y, rad, a0, a1); ctx.stroke()
            ctx.restore()
          }

          function drawLeaderBeam(ctx, x1, y1, mx, my, x2, y2, rgb, pulseT) {
            ctx.save()
            ctx.strokeStyle = "rgba(" + rgb + ", 0.34)"
            ctx.lineWidth = 1.2
            ctx.beginPath()
            ctx.moveTo(x1, y1); ctx.lineTo(mx, my); ctx.lineTo(x2, y2)
            ctx.stroke()
            ctx.fillStyle = "rgba(" + rgb + ", 0.88)"
            ctx.beginPath(); ctx.arc(x1, y1, 2.6, 0, Math.PI * 2); ctx.fill()
            ctx.beginPath(); ctx.arc(x2, y2, 2.4, 0, Math.PI * 2); ctx.fill()

            var px, py
            if (pulseT < 0.5) {
              var f = pulseT * 2.0
              px = x1 + (mx - x1) * f; py = y1 + (my - y1) * f
            } else {
              var f2 = (pulseT - 0.5) * 2.0
              px = mx + (x2 - mx) * f2; py = my + (y2 - my) * f2
            }
            ctx.fillStyle = "rgba(235, 254, 255, 0.95)"
            ctx.beginPath(); ctx.arc(px, py, 2.3, 0, Math.PI * 2); ctx.fill()
            ctx.restore()
          }

          function drawMiniPanel(ctx, x, y, w, h, cut, accentRgb) {
            ctx.save()
            ctx.beginPath()
            ctx.moveTo(x + cut, y); ctx.lineTo(x + w, y); ctx.lineTo(x + w, y + h - cut)
            ctx.lineTo(x + w - cut, y + h); ctx.lineTo(x, y + h); ctx.lineTo(x, y + cut)
            ctx.closePath()
            ctx.fillStyle = "rgba(4, 22, 36, 0.42)"
            ctx.fill()
            ctx.strokeStyle = "rgba(" + accentRgb + ", 0.25)"
            ctx.lineWidth = 1.0
            ctx.stroke()
            ctx.strokeStyle = "rgba(" + accentRgb + ", 0.82)"
            ctx.lineWidth = 1.8
            ctx.beginPath()
            ctx.moveTo(x, y + cut + 14); ctx.lineTo(x, y + cut); ctx.lineTo(x + cut, y); ctx.lineTo(x + cut + 38, y)
            ctx.stroke()
            ctx.restore()
          }

          function drawChamferCard(ctx, x, y, w, h, cut, accentRgb) {
            ctx.save()
            ctx.beginPath()
            ctx.moveTo(x + cut, y)
            ctx.lineTo(x + w, y)
            ctx.lineTo(x + w, y + h - cut)
            ctx.lineTo(x + w - cut, y + h)
            ctx.lineTo(x, y + h)
            ctx.lineTo(x, y + cut)
            ctx.closePath()
            var g = ctx.createLinearGradient(x, y, x, y + h)
            g.addColorStop(0.0, "rgba(5, 24, 38, 0.58)")
            g.addColorStop(1.0, "rgba(2, 10, 18, 0.36)")
            ctx.fillStyle = g
            ctx.fill()
            ctx.strokeStyle = "rgba(0, 200, 240, 0.22)"
            ctx.lineWidth = 1.0
            ctx.stroke()

            ctx.strokeStyle = "rgba(" + accentRgb + ", 0.88)"
            ctx.lineWidth = 2.0
            ctx.beginPath()
            ctx.moveTo(x, y + cut + 18)
            ctx.lineTo(x, y + cut)
            ctx.lineTo(x + cut, y)
            ctx.lineTo(x + cut + 58, y)
            ctx.stroke()
            ctx.restore()
          }

          // -------------------------------------------------------------------
          // SCENE 0: WIDESCREEN 3D CAD BLUEPRINT LAB (Dual-Core Turbine + Laser)
          // -------------------------------------------------------------------
          function drawSceneCad(ctx, w, sy, sc, t, alpha) {
            ctx.save()
            ctx.globalAlpha = alpha
            var cx = w * 0.5
            var cy = sy * 0.455
            var r = Math.min(w * 0.132, sy * 0.325)
            var pulseT = (t * 0.45) % 1.0

            // Luminous blueprint backdrop glow
            var g = ctx.createRadialGradient(cx, cy, r * 0.1, cx, cy, r * 2.5)
            g.addColorStop(0.0, "rgba(0, 205, 255, 0.19)")
            g.addColorStop(0.45, "rgba(0, 85, 165, 0.07)")
            g.addColorStop(1.0, "rgba(1, 4, 9, 0.0)")
            ctx.fillStyle = g
            ctx.fillRect(0, 0, w, sy)

            // LEFT WING: Structural Radial Gauges + Live Stress Spectrum Panel
            var lpw = Math.round(270 * sc), lph = Math.round(255 * sc)
            var lpx = Math.round(52 * sc), lpy = cy - lph * 0.48
            drawMiniPanel(ctx, lpx, lpy, lpw, lph, 14 * sc, "0, 212, 255")

            ctx.font = Math.max(9, Math.round(10 * sc)) + "px 'JetBrainsMono Nerd Font'"
            ctx.textAlign = "left"
            ctx.fillStyle = "rgba(62, 238, 255, 0.92)"
            ctx.fillText("CAD // STRUCTURAL ANALYSIS", lpx + 16 * sc, lpy + 24 * sc)

            // 3 Concentric Radial Gauge Arcs inside left panel
            var gcx = lpx + 66 * sc, gcy = lpy + 96 * sc, gcr = 44 * sc
            var gVals = [0.84 + 0.05 * Math.sin(t * 0.8), 0.72 + 0.06 * Math.cos(t * 0.6), 0.92]
            var gCols = ["62, 238, 255", "255, 180, 52", "46, 242, 196"]
            for (var gi = 0; gi < 3; gi++) {
              var gr = gcr - gi * (11 * sc)
              ctx.strokeStyle = "rgba(0, 190, 240, 0.15)"
              ctx.lineWidth = 4.5 * sc
              ctx.beginPath(); ctx.arc(gcx, gcy, gr, 0, Math.PI * 2); ctx.stroke()
              glowArc(ctx, gcx, gcy, gr, -Math.PI * 0.5, -Math.PI * 0.5 + Math.PI * 2 * gVals[gi], 4.0 * sc, gCols[gi], 0.85)
            }
            ctx.textAlign = "left"
            ctx.fillStyle = "rgba(118, 191, 210, 0.82)"
            ctx.fillText("Ø 248.4 mm", lpx + 126 * sc, lpy + 72 * sc)
            ctx.fillText("TOL ±0.002", lpx + 126 * sc, lpy + 92 * sc)
            ctx.fillStyle = "rgba(255, 195, 78, 0.92)"
            ctx.fillText("STRESS 0.14%", lpx + 126 * sc, lpy + 112 * sc)
            ctx.fillStyle = "rgba(46, 242, 196, 0.90)"
            ctx.fillText("INTG  99.8%", lpx + 126 * sc, lpy + 132 * sc)

            // Live Animated 14-Bar Harmonic Load Distribution Spectrum in bottom of left panel
            var bx0 = lpx + 18 * sc, by0 = lpy + lph - 22 * sc, bw = lpw - 36 * sc, bh = 58 * sc
            ctx.strokeStyle = "rgba(0, 200, 240, 0.18)"
            ctx.beginPath(); ctx.moveTo(bx0, by0); ctx.lineTo(bx0 + bw, by0); ctx.stroke()
            for (var bi = 0; bi < 16; bi++) {
              var bFrac = 0.25 + 0.72 * Math.pow(0.5 + 0.5 * Math.sin(t * 1.9 + bi * 0.55), 2)
              var barW = (bw / 16) - 4 * sc
              var barH = bh * bFrac
              ctx.fillStyle = (bi === 7 || bi === 8) ? "rgba(255, 185, 65, 0.88)" : "rgba(62, 238, 255, 0.72)"
              ctx.fillRect(bx0 + bi * (bw / 16), by0 - barH, barW, barH)
            }
            ctx.fillStyle = "rgba(118, 191, 210, 0.68)"
            ctx.fillText("AXIAL LOAD DISTRIBUTION", bx0, by0 - bh - 8 * sc)

            // Angled leader beams linking Left & Right panels to central CAD schematic
            drawLeaderBeam(ctx, lpx + lpw + 4, cy - 34 * sc, cx - r * 1.38, cy - 34 * sc, cx - r * 1.18, cy - 16 * sc, "0, 216, 255", pulseT)
            drawLeaderBeam(ctx, lpx + lpw + 4, cy + 46 * sc, cx - r * 1.35, cy + 46 * sc, cx - r * 1.16, cy + 28 * sc, "255, 175, 45", (pulseT + 0.5) % 1.0)

            // CENTERPIECE: Precision Concentric Blueprint Framing + Dual-Shell 3D Turbine
            ctx.strokeStyle = "rgba(62, 238, 255, 0.20)"
            ctx.lineWidth = 1.0
            ctx.beginPath(); ctx.arc(cx, cy, r * 1.16, 0, Math.PI * 2); ctx.stroke()
            ctx.beginPath(); ctx.arc(cx, cy, r * 1.02, 0, Math.PI * 2); ctx.stroke()
            // Blueprint drafting dimension brackets flanking the turbine
            ctx.strokeStyle = "rgba(62, 238, 255, 0.35)"
            ctx.beginPath()
            ctx.moveTo(cx - r * 1.12, cy - r * 0.92); ctx.lineTo(cx - r * 1.20, cy - r * 0.92)
            ctx.lineTo(cx - r * 1.20, cy + r * 0.92); ctx.lineTo(cx - r * 1.12, cy + r * 0.92)
            ctx.stroke()

            ctx.save()
            ctx.translate(cx, cy)
            ctx.rotate(t * 0.12)
            glowArc(ctx, 0, 0, r * 1.09, 0.10, 1.32, 6.5 * sc, "0, 212, 255", 0.78)
            glowArc(ctx, 0, 0, r * 1.09, 2.15, 3.55, 6.5 * sc, "0, 212, 255", 0.78)
            glowArc(ctx, 0, 0, r * 1.09, 4.35, 5.45, 5.0 * sc, "255, 165, 38", 0.88)
            ctx.restore()

            // Rotating Dual-Shell 3D Turbine Wireframe with depth shading + laser scan slice
            var rotY = t * 0.38
            var rotX = 0.30 + Math.sin(t * 0.22) * 0.14
            var cosY = Math.cos(rotY), sinY = Math.sin(rotY)
            var cosX = Math.cos(rotX), sinX = Math.sin(rotX)
            var scaleR = r * 0.86
            var scanY = Math.sin(t * 0.95) * 0.90

            var proj = []
            for (var i = 0; i < root.cadMesh.verts.length; i++) {
              var v = root.cadMesh.verts[i]
              var x1 = v.x * cosY - v.z * sinY
              var z1 = v.x * sinY + v.z * cosY
              var y2 = v.y * cosX - z1 * sinX
              var z2 = v.y * sinX + z1 * cosX
              var p = 2.8 / (2.8 - z2 * 0.75)
              var nearScan = Math.max(0, 1.0 - Math.abs(v.y - scanY) / 0.22)
              proj.push({ x: cx + x1 * scaleR * p, y: cy + y2 * scaleR * p, z: z2, hot: nearScan, core: v.core })
            }
            for (var ei = 0; ei < root.cadMesh.edges.length; ei++) {
              var ed = root.cadMesh.edges[ei]
              var A = proj[ed.a], B = proj[ed.b]
              var hot = Math.max(A.hot, B.hot)
              var zf = (A.z + B.z) * 0.25 + 0.5
              if (hot > 0.22) {
                ctx.strokeStyle = "rgba(255, 215, 100, " + (0.48 + 0.52 * hot).toFixed(3) + ")"
                ctx.lineWidth = 1.8 + hot * 1.2
              } else if (ed.core) {
                ctx.strokeStyle = "rgba(255, 170, 45, " + (0.26 + 0.48 * zf).toFixed(3) + ")"
                ctx.lineWidth = 1.25
              } else {
                ctx.strokeStyle = ed.major
                  ? ("rgba(78, 243, 255, " + (0.28 + 0.55 * zf).toFixed(3) + ")")
                  : ("rgba(0, 180, 240, " + (0.14 + 0.30 * zf).toFixed(3) + ")")
                ctx.lineWidth = ed.major ? 1.35 : 0.85
              }
              ctx.beginPath(); ctx.moveTo(A.x, A.y); ctx.lineTo(B.x, B.y); ctx.stroke()
            }

            // Bright dual-pass sweeping horizontal laser plane
            var scanScreenY = cy + scanY * scaleR * Math.cos(rotX)
            var sGrad = ctx.createLinearGradient(cx - r, scanScreenY, cx + r, scanScreenY)
            sGrad.addColorStop(0.0, "rgba(255, 185, 65, 0.0)")
            sGrad.addColorStop(0.5, "rgba(255, 220, 120, 0.92)")
            sGrad.addColorStop(1.0, "rgba(255, 185, 65, 0.0)")
            ctx.strokeStyle = sGrad
            ctx.lineWidth = 2.2
            ctx.beginPath(); ctx.moveTo(cx - r * 1.02, scanScreenY); ctx.lineTo(cx + r * 1.02, scanScreenY); ctx.stroke()

            // RIGHT WING: Multi-Layer Cross-Section Rotor + Live Resonance Waveform Panel
            var rpx = w - Math.round(52 * sc) - lpw
            drawMiniPanel(ctx, rpx, lpy, lpw, lph, 14 * sc, "255, 175, 45")
            drawLeaderBeam(ctx, rpx - 4, cy - 34 * sc, cx + r * 1.38, cy - 34 * sc, cx + r * 1.18, cy - 16 * sc, "255, 175, 45", (pulseT + 0.25) % 1.0)
            drawLeaderBeam(ctx, rpx - 4, cy + 46 * sc, cx + r * 1.35, cy + 46 * sc, cx + r * 1.16, cy + 28 * sc, "0, 216, 255", (pulseT + 0.75) % 1.0)

            ctx.textAlign = "left"
            ctx.fillStyle = "rgba(255, 195, 78, 0.92)"
            ctx.fillText("ROTOR CROSS-SECTION", rpx + 16 * sc, lpy + 24 * sc)

            var rcx = rpx + lpw * 0.5, rcy = lpy + 102 * sc, rr = 52 * sc
            ctx.strokeStyle = "rgba(62, 238, 255, 0.26)"
            ctx.lineWidth = 1.0
            ctx.beginPath(); ctx.arc(rcx, rcy, rr, 0, Math.PI * 2); ctx.stroke()
            ctx.beginPath(); ctx.arc(rcx, rcy, rr * 0.58, 0, Math.PI * 2); ctx.stroke()
            ctx.beginPath(); ctx.arc(rcx, rcy, rr * 0.24, 0, Math.PI * 2); ctx.stroke()
            for (var k = 0; k < 12; k++) {
              var ka = (k / 12) * Math.PI * 2 + t * 0.45
              ctx.strokeStyle = (k % 3 === 0) ? "rgba(255, 190, 72, 0.85)" : "rgba(62, 238, 255, 0.55)"
              ctx.lineWidth = (k % 3 === 0) ? 2.2 : 1.1
              ctx.beginPath()
              ctx.moveTo(rcx + Math.cos(ka) * rr * 0.26, rcy + Math.sin(ka) * rr * 0.26)
              ctx.lineTo(rcx + Math.cos(ka) * rr * 0.96, rcy + Math.sin(ka) * rr * 0.96)
              ctx.stroke()
            }
            glowArc(ctx, rcx, rcy, rr * 1.08, t * 0.4, t * 0.4 + 1.5, 3.0 * sc, "62, 238, 255", 0.78)
            glowArc(ctx, rcx, rcy, rr * 1.08, t * 0.4 + 3.1, t * 0.4 + 4.3, 3.0 * sc, "255, 175, 45", 0.82)

            // Oscillating Structural Resonance Curve in bottom of right panel
            var rwx = rpx + 18 * sc, rwy = lpy + lph - 44 * sc, rww = lpw - 36 * sc, rwh = 32 * sc
            ctx.strokeStyle = "rgba(62, 238, 255, 0.78)"
            ctx.lineWidth = 1.5
            ctx.beginPath()
            for (var rxi = 0; rxi <= 40; rxi++) {
              var rf = rxi / 40.0
              var renv = Math.sin(rf * Math.PI)
              var rvy = rwy + Math.sin(rf * Math.PI * 6 + t * 2.6) * (rwh * 0.65) * renv
              if (rxi === 0) ctx.moveTo(rwx + rf * rww, rvy)
              else ctx.lineTo(rwx + rf * rww, rvy)
            }
            ctx.stroke()
            ctx.fillStyle = "rgba(118, 191, 210, 0.75)"
            ctx.fillText("SLICE Z " + (scanY * 120).toFixed(1) + " mm", rwx, lpy + lph - 12 * sc)
            ctx.textAlign = "right"
            ctx.fillStyle = "rgba(255, 195, 78, 0.85)"
            ctx.fillText("RESONANCE OK", rwx + rww, lpy + lph - 12 * sc)
            ctx.restore()
          }

          // -------------------------------------------------------------------
          // SCENE 1: WIDESCREEN 3D ORBITAL COMMAND (Depth-Shaded Globe + Map + Sky Plot)
          // -------------------------------------------------------------------
          function drawSceneOrbital(ctx, w, sy, sc, t, alpha) {
            ctx.save()
            ctx.globalAlpha = alpha
            var cx = w * 0.5
            var cy = sy * 0.455
            var r = Math.min(w * 0.125, sy * 0.305)
            var pulseT = (t * 0.40) % 1.0

            var g = ctx.createRadialGradient(cx, cy, r * 0.1, cx, cy, r * 2.5)
            g.addColorStop(0.0, "rgba(0, 185, 255, 0.18)")
            g.addColorStop(0.50, "rgba(255, 160, 35, 0.05)")
            g.addColorStop(1.0, "rgba(1, 4, 9, 0.0)")
            ctx.fillStyle = g
            ctx.fillRect(0, 0, w, sy)

            // LEFT WING: Live Ground-Track Mercator Projection Map
            var lpw = Math.round(280 * sc), lph = Math.round(248 * sc)
            var lpx = Math.round(50 * sc), lpy = cy - lph * 0.48
            drawMiniPanel(ctx, lpx, lpy, lpw, lph, 14 * sc, "0, 212, 255")

            ctx.font = Math.max(9, Math.round(10 * sc)) + "px 'JetBrainsMono Nerd Font'"
            ctx.textAlign = "left"
            ctx.fillStyle = "rgba(62, 238, 255, 0.92)"
            ctx.fillText("GROUND TRACK PROJECTION", lpx + 16 * sc, lpy + 24 * sc)

            var mx = lpx + 16 * sc, my = lpy + 40 * sc, mw = lpw - 32 * sc, mh = 118 * sc
            // Grid lines
            ctx.strokeStyle = "rgba(0, 200, 240, 0.14)"
            ctx.lineWidth = 0.9
            ctx.strokeRect(mx, my, mw, mh)
            for (var gx = 1; gx < 6; gx++) {
              ctx.beginPath(); ctx.moveTo(mx + (mw * gx) / 6, my); ctx.lineTo(mx + (mw * gx) / 6, my + mh); ctx.stroke()
            }
            for (var gy = 1; gy < 4; gy++) {
              ctx.beginPath(); ctx.moveTo(mx, my + (mh * gy) / 4); ctx.lineTo(mx + mw, my + (mh * gy) / 4); ctx.stroke()
            }
            // Dual Sinusoidal Satellite Ground Tracks + Live Moving Satellite Dot with Footprint Ring
            var trackColors = ["255, 185, 65", "46, 242, 196"]
            for (var tr = 0; tr < 2; tr++) {
              ctx.strokeStyle = "rgba(" + trackColors[tr] + ", 0.72)"
              ctx.lineWidth = 1.5
              ctx.beginPath()
              for (var s = 0; s <= 48; s++) {
                var f = s / 48.0
                var ty = my + mh * 0.5 - Math.sin(f * Math.PI * 2 + tr * 1.9 + t * 0.18) * (mh * 0.36)
                if (s === 0) ctx.moveTo(mx + f * mw, ty)
                else ctx.lineTo(mx + f * mw, ty)
              }
              ctx.stroke()
              // Live satellite position traveling along the track
              var sf = ((t * (0.08 + tr * 0.03) + tr * 0.45) % 1.0)
              var sxp = mx + sf * mw
              var syp = my + mh * 0.5 - Math.sin(sf * Math.PI * 2 + tr * 1.9 + t * 0.18) * (mh * 0.36)
              ctx.strokeStyle = "rgba(" + trackColors[tr] + ", 0.45)"
              ctx.beginPath(); ctx.arc(sxp, syp, 11 * sc, 0, Math.PI * 2); ctx.stroke()
              ctx.fillStyle = "rgba(235, 254, 255, 0.95)"
              ctx.beginPath(); ctx.arc(sxp, syp, 2.8, 0, Math.PI * 2); ctx.fill()
            }

            // Telemetry numbers below map
            ctx.fillStyle = "rgba(118, 191, 210, 0.85)"
            ctx.fillText("ALTITUDE     418.4 km", mx, my + mh + 26 * sc)
            ctx.fillText("VELOCITY     7.66 km/s", mx, my + mh + 44 * sc)
            ctx.fillStyle = "rgba(255, 195, 78, 0.90)"
            ctx.fillText("INCLINATION  51.64°", mx, my + mh + 62 * sc)

            drawLeaderBeam(ctx, lpx + lpw + 4, cy - 26 * sc, cx - r * 1.62, cy - 26 * sc, cx - r * 1.28, cy - 10 * sc, "0, 216, 255", pulseT)

            // CENTERPIECE: Depth-Shaded 3D Globe (front bright, back faint!) + Orbit Trails
            var spin = t * 0.24
            var tilt = 0.32
            var cosT = Math.cos(tilt), sinT = Math.sin(tilt)

            // Outer atmosphere glow & thick partial orbit frame
            glowArc(ctx, cx, cy, r * 1.01, 0, Math.PI * 2, 1.8, "62, 238, 255", 0.78)

            // Depth-shaded Latitude circles
            var lats = [-60, -30, 0, 30, 60]
            for (var li = 0; li < lats.length; li++) {
              var latRad = lats[li] * Math.PI / 180
              var lr = Math.cos(latRad) * r
              var ly = Math.sin(latRad) * r
              for (var s2 = 0; s2 < 36; s2++) {
                var lon0 = (s2 / 36) * Math.PI * 2
                var lon1 = ((s2 + 1) / 36) * Math.PI * 2
                var x0 = Math.cos(lon0) * lr, z0 = Math.sin(lon0) * lr
                var x1 = Math.cos(lon1) * lr, z1 = Math.sin(lon1) * lr
                var y0p = ly * cosT - z0 * sinT, z0p = ly * sinT + z0 * cosT
                var y1p = ly * cosT - z1 * sinT
                var front = (z0p >= 0)
                ctx.strokeStyle = (lats[li] === 0)
                  ? (front ? "rgba(62, 238, 255, 0.65)" : "rgba(0, 170, 220, 0.16)")
                  : (front ? "rgba(0, 205, 245, 0.36)" : "rgba(0, 140, 190, 0.10)")
                ctx.lineWidth = (lats[li] === 0 && front) ? 1.5 : 0.9
                ctx.beginPath(); ctx.moveTo(cx + x0, cy + y0p); ctx.lineTo(cx + x1, cy + y1p); ctx.stroke()
              }
            }

            // Depth-shaded Longitude meridians
            for (var mi = 0; mi < 10; mi++) {
              var mLon = (mi / 10) * Math.PI + spin
              for (var ms = 0; ms < 32; ms++) {
                var p0 = (ms / 32) * Math.PI * 2
                var p1 = ((ms + 1) / 32) * Math.PI * 2
                var mx0 = Math.cos(p0) * Math.cos(mLon) * r, my0 = Math.sin(p0) * r, mz0 = Math.cos(p0) * Math.sin(mLon) * r
                var mx1 = Math.cos(p1) * Math.cos(mLon) * r, my1 = Math.sin(p1) * r, mz1 = Math.cos(p1) * Math.sin(mLon) * r
                var my0p = my0 * cosT - mz0 * sinT, mz0p = my0 * sinT + mz0 * cosT
                var my1p = my1 * cosT - mz1 * sinT
                ctx.strokeStyle = (mz0p >= 0) ? "rgba(62, 238, 255, 0.42)" : "rgba(0, 140, 190, 0.10)"
                ctx.lineWidth = (mz0p >= 0) ? 1.05 : 0.75
                ctx.beginPath(); ctx.moveTo(cx + mx0, cy + my0p); ctx.lineTo(cx + mx1, cy + my1p); ctx.stroke()
              }
            }

            // Surface beacon pings rotating on the front hemisphere of the globe
            var beacons = [
              { lat: 0.45, lon: 0.8, gold: true },
              { lat: -0.30, lon: 2.6, gold: false },
              { lat: 0.62, lon: 4.3, gold: true }
            ]
            for (var bci = 0; bci < beacons.length; bci++) {
              var bc = beacons[bci]
              var blon = bc.lon + spin
              var bx = Math.cos(bc.lat) * Math.cos(blon) * r
              var by = Math.sin(bc.lat) * r
              var bz = Math.cos(bc.lat) * Math.sin(blon) * r
              var byp = by * cosT - bz * sinT
              var bzp = by * sinT + bz * cosT
              if (bzp > 0) {
                var pingR = 3 + ((t * 10 + bci * 5) % 12)
                var pingA = 1.0 - (pingR - 3) / 12
                ctx.strokeStyle = bc.gold ? ("rgba(255, 190, 72, " + pingA.toFixed(2) + ")") : ("rgba(46, 242, 196, " + pingA.toFixed(2) + ")")
                ctx.beginPath(); ctx.arc(cx + bx, cy + byp, pingR, 0, Math.PI * 2); ctx.stroke()
                ctx.fillStyle = bc.gold ? "#ffca58" : "#2ef2c4"
                ctx.beginPath(); ctx.arc(cx + bx, cy + byp, 2.6, 0, Math.PI * 2); ctx.fill()
              }
            }

            // 3 Tilted Satellite Orbits with Glowing Trails
            var satOrbits = [
              { tilt: 0.38, rx: 1.44, ry: 0.36, speed: 0.56, rgb: "255, 185, 65", name: "SAT-01" },
              { tilt: -0.52, rx: 1.32, ry: 0.30, speed: -0.44, rgb: "62, 238, 255", name: "SAT-02" },
              { tilt: 0.10, rx: 1.56, ry: 0.24, speed: 0.34, rgb: "46, 242, 196", name: "SAT-03" }
            ]
            ctx.font = Math.max(8, Math.round(9 * sc)) + "px 'JetBrainsMono Nerd Font'"
            for (var oi = 0; oi < satOrbits.length; oi++) {
              var ob = satOrbits[oi]
              ctx.save()
              ctx.translate(cx, cy); ctx.rotate(ob.tilt); ctx.scale(1.0, ob.ry)
              ctx.strokeStyle = "rgba(" + ob.rgb + ", 0.24)"
              ctx.lineWidth = 1.1 / ob.ry
              ctx.beginPath(); ctx.arc(0, 0, r * ob.rx, 0, Math.PI * 2); ctx.stroke()
              // Fading glowing orbital trail behind satellite
              var sa = t * ob.speed + oi * 2.1
              var trailStart = ob.speed > 0 ? sa - 0.85 : sa
              var trailEnd = ob.speed > 0 ? sa : sa + 0.85
              ctx.strokeStyle = "rgba(" + ob.rgb + ", 0.82)"
              ctx.lineWidth = 2.4 / ob.ry
              ctx.beginPath(); ctx.arc(0, 0, r * ob.rx, trailStart, trailEnd); ctx.stroke()
              ctx.restore()

              var ox = Math.cos(sa) * r * ob.rx, oy = Math.sin(sa) * r * ob.rx * ob.ry
              var sx = cx + ox * Math.cos(ob.tilt) - oy * Math.sin(ob.tilt)
              var sy2 = cy + ox * Math.sin(ob.tilt) + oy * Math.cos(ob.tilt)
              ctx.fillStyle = "rgba(" + ob.rgb + ", 0.32)"
              ctx.beginPath(); ctx.arc(sx, sy2, 7, 0, Math.PI * 2); ctx.fill()
              ctx.fillStyle = "rgba(235, 254, 255, 0.96)"
              ctx.beginPath(); ctx.arc(sx, sy2, 2.7, 0, Math.PI * 2); ctx.fill()
              ctx.fillStyle = "rgba(" + ob.rgb + ", 0.88)"
              ctx.textAlign = "left"
              ctx.fillText(ob.name, sx + 8, sy2 + 3)
            }

            // RIGHT WING: Live Sky-Dome Azimuth/Elevation Polar Plot + Link Bars
            var rpx = w - Math.round(50 * sc) - lpw
            drawMiniPanel(ctx, rpx, lpy, lpw, lph, 14 * sc, "255, 175, 45")
            drawLeaderBeam(ctx, rpx - 4, cy - 26 * sc, cx + r * 1.62, cy - 26 * sc, cx + r * 1.28, cy - 10 * sc, "255, 175, 45", (pulseT + 0.5) % 1.0)

            ctx.font = Math.max(9, Math.round(10 * sc)) + "px 'JetBrainsMono Nerd Font'"
            ctx.textAlign = "left"
            ctx.fillStyle = "rgba(255, 195, 78, 0.92)"
            ctx.fillText("AZIMUTH / SKY DOME", rpx + 16 * sc, lpy + 24 * sc)

            var dcx = rpx + lpw * 0.5, dcy = lpy + 106 * sc, dr = 56 * sc
            ctx.strokeStyle = "rgba(62, 238, 255, 0.24)"
            ctx.lineWidth = 1.0
            ctx.beginPath(); ctx.arc(dcx, dcy, dr, 0, Math.PI * 2); ctx.stroke()
            ctx.beginPath(); ctx.arc(dcx, dcy, dr * 0.55, 0, Math.PI * 2); ctx.stroke()
            ctx.beginPath()
            ctx.moveTo(dcx - dr, dcy); ctx.lineTo(dcx + dr, dcy)
            ctx.moveTo(dcx, dcy - dr); ctx.lineTo(dcx, dcy + dr)
            ctx.stroke()

            // Rotating acquisition cone inside sky dome
            ctx.save()
            ctx.translate(dcx, dcy); ctx.rotate(t * 0.55)
            ctx.fillStyle = "rgba(255, 185, 65, 0.14)"
            ctx.beginPath(); ctx.moveTo(0, 0); ctx.arc(0, 0, dr, -0.4, 0.1); ctx.closePath(); ctx.fill()
            ctx.strokeStyle = "rgba(255, 195, 78, 0.78)"
            ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(dr, 0); ctx.stroke()
            ctx.restore()

            // Plotted satellite positions on sky dome
            for (var si2 = 0; si2 < 3; si2++) {
              var sAng = t * (0.35 + si2 * 0.14) + si2 * 2.1
              var sDist = dr * (0.34 + si2 * 0.22)
              ctx.fillStyle = (si2 === 0) ? "#ffbe48" : (si2 === 1 ? "#3eeeff" : "#2ef2c4")
              ctx.beginPath(); ctx.arc(dcx + Math.cos(sAng) * sDist, dcy + Math.sin(sAng) * sDist, 3.0, 0, Math.PI * 2); ctx.fill()
            }

            // Signal strength bars at bottom of right panel
            var sbx = rpx + 16 * sc, sby = lpy + lph - 22 * sc
            ctx.fillStyle = "rgba(118, 191, 210, 0.82)"
            ctx.fillText("TRACKING  3 LOCKS", sbx, sby - 20 * sc)
            ctx.fillStyle = "rgba(46, 242, 196, 0.90)"
            ctx.fillText("AZIMUTH   " + ((t * 11) % 360).toFixed(1).padStart(5, "0") + "°", sbx, sby)
            ctx.restore()
          }

          // -------------------------------------------------------------------
          // SCENE 2: WIDESCREEN CINEMA NEURAL CORE (No Empty Voids + Zero Overlap!)
          // -------------------------------------------------------------------
          function drawSceneNeural(ctx, w, sy, sc, t, alpha) {
            ctx.save()
            ctx.globalAlpha = alpha
            var cx = w * 0.5
            var cy = sy * 0.455
            var r = Math.min(w * 0.130, sy * 0.315)
            var breath = 0.5 + 0.5 * Math.sin(t * 1.4)
            var pulseT = (t * 0.50) % 1.0

            // Warm molten amber + cool cyan dual atmospheric glow
            var g = ctx.createRadialGradient(cx, cy, r * 0.08, cx, cy, r * 2.6)
            g.addColorStop(0.0, "rgba(255, 155, 25, " + (0.22 + 0.06 * breath).toFixed(3) + ")")
            g.addColorStop(0.40, "rgba(0, 195, 240, 0.09)")
            g.addColorStop(1.0, "rgba(1, 4, 9, 0.0)")
            ctx.fillStyle = g
            ctx.fillRect(0, 0, w, sy)

            // LEFT WING: Live 4-Layer Deep Neural Network Graph Firing Signals Left -> Right!
            var lpw = Math.round(280 * sc), lph = Math.round(248 * sc)
            var lpx = Math.round(50 * sc), lpy = cy - lph * 0.48
            drawMiniPanel(ctx, lpx, lpy, lpw, lph, 14 * sc, "255, 175, 45")

            ctx.font = Math.max(9, Math.round(10 * sc)) + "px 'JetBrainsMono Nerd Font'"
            ctx.textAlign = "left"
            ctx.fillStyle = "rgba(255, 195, 78, 0.92)"
            ctx.fillText("SYNAPTIC ROUTING GRAPH", lpx + 16 * sc, lpy + 24 * sc)

            var layers = [4, 5, 5, 3]
            var layerPts = []
            var gx0 = lpx + 34 * sc, gxSpan = lpw - 68 * sc
            var gyTop = lpy + 48 * sc, gySpan = 148 * sc
            for (var li = 0; li < layers.length; li++) {
              var cnt = layers[li]
              var lx = gx0 + (li / (layers.length - 1)) * gxSpan
              var pts = []
              for (var ni = 0; ni < cnt; ni++) {
                var ly = gyTop + ((ni + 0.5) / cnt) * gySpan
                pts.push({ x: lx, y: ly })
              }
              layerPts.push(pts)
            }
            // Draw weighted edges + traveling activation pulses
            for (var l1 = 0; l1 < layerPts.length - 1; l1++) {
              var curL = layerPts[l1], nxtL = layerPts[l1 + 1]
              for (var a = 0; a < curL.length; a++) {
                for (var b = 0; b < nxtL.length; b++) {
                  var isGold = ((a + b + l1) % 3 === 0)
                  ctx.strokeStyle = isGold ? "rgba(255, 175, 45, 0.20)" : "rgba(62, 238, 255, 0.18)"
                  ctx.lineWidth = 0.9
                  ctx.beginPath(); ctx.moveTo(curL[a].x, curL[a].y); ctx.lineTo(nxtL[b].x, nxtL[b].y); ctx.stroke()
                  if ((a + b * 2 + l1) % 5 === 0) {
                    var pf = (t * 0.65 + (a * 0.23 + b * 0.17 + l1 * 0.31)) % 1.0
                    ctx.fillStyle = isGold ? "rgba(255, 220, 120, 0.95)" : "rgba(180, 252, 255, 0.95)"
                    ctx.beginPath()
                    ctx.arc(curL[a].x + (nxtL[b].x - curL[a].x) * pf, curL[a].y + (nxtL[b].y - curL[a].y) * pf, 2.2, 0, Math.PI * 2)
                    ctx.fill()
                  }
                }
              }
            }
            // Draw layer nodes
            for (var l2 = 0; l2 < layerPts.length; l2++) {
              for (var n2 = 0; n2 < layerPts[l2].length; n2++) {
                var np = layerPts[l2][n2]
                var glow = 0.5 + 0.5 * Math.sin(t * 2.4 + l2 * 1.1 + n2 * 0.8)
                ctx.fillStyle = (l2 % 2 === 0) ? ("rgba(62, 238, 255, " + (0.45 + 0.55 * glow).toFixed(2) + ")") : ("rgba(255, 190, 72, " + (0.45 + 0.55 * glow).toFixed(2) + ")")
                ctx.beginPath(); ctx.arc(np.x, np.y, 3.4 * sc, 0, Math.PI * 2); ctx.fill()
              }
            }
            ctx.fillStyle = "rgba(118, 191, 210, 0.80)"
            ctx.fillText("SYNAPSE  99.4%   ·   " + (14.0 + Math.sin(t) * 0.4).toFixed(2) + " THz", lpx + 16 * sc, lpy + lph - 16 * sc)

            drawLeaderBeam(ctx, lpx + lpw + 4, cy - 30 * sc, cx - r * 1.46, cy - 30 * sc, cx - r * 1.24, cy - 12 * sc, "255, 175, 45", pulseT)
            drawLeaderBeam(ctx, lpx + lpw + 4, cy + 38 * sc, cx - r * 1.46, cy + 38 * sc, cx - r * 1.24, cy + 20 * sc, "62, 238, 255", (pulseT + 0.5) % 1.0)

            // CENTERPIECE: 5-Layer Cinema Mechanical Rings + 48-Bar Pulse Halo + 3D Neural Sphere
            // Expanding periodic sonar ping
            var pingF = (t % 5.0) / 5.0
            if (pingF < 0.7) {
              var pr = r * (0.55 + pingF * 0.95)
              ctx.strokeStyle = "rgba(255, 190, 72, " + ((1.0 - pingF / 0.7) * 0.30).toFixed(3) + ")"
              ctx.lineWidth = 1.4
              ctx.beginPath(); ctx.arc(cx, cy, pr, 0, Math.PI * 2); ctx.stroke()
            }

            // Layer 1: Outer hairline degree dial + 4 cardinal numerals (kept cleanly above horizon!)
            ctx.strokeStyle = "rgba(255, 190, 72, 0.24)"
            ctx.lineWidth = 1.0
            ctx.beginPath(); ctx.arc(cx, cy, r * 1.15, 0, Math.PI * 2); ctx.stroke()
            ctx.save()
            ctx.translate(cx, cy); ctx.rotate(-t * 0.06)
            for (var ti = 0; ti < 72; ti++) {
              var ta = (ti / 72) * Math.PI * 2
              var maj = (ti % 6 === 0)
              ctx.strokeStyle = maj ? "rgba(255, 200, 88, 0.82)" : "rgba(62, 238, 255, 0.28)"
              ctx.lineWidth = maj ? 1.8 : 0.9
              ctx.beginPath()
              ctx.moveTo(Math.cos(ta) * r * 1.12, Math.sin(ta) * r * 1.12)
              ctx.lineTo(Math.cos(ta) * r * (maj ? 1.21 : 1.17), Math.sin(ta) * r * (maj ? 1.21 : 1.17))
              ctx.stroke()
            }
            ctx.restore()

            // Layer 2: Heavy architectural molten-amber mechanical arc segments
            ctx.save()
            ctx.translate(cx, cy); ctx.rotate(t * 0.14)
            glowArc(ctx, 0, 0, r * 1.01, 0.08, 1.32, 8.5 * sc, "255, 155, 28", 0.85)
            glowArc(ctx, 0, 0, r * 1.01, 1.75, 2.95, 8.5 * sc, "255, 155, 28", 0.85)
            glowArc(ctx, 0, 0, r * 1.01, 3.45, 5.10, 8.5 * sc, "255, 155, 28", 0.85)
            ctx.restore()

            // Layer 3: Counter-rotating electric cyan mechanical ring
            ctx.save()
            ctx.translate(cx, cy); ctx.rotate(-t * 0.22)
            glowArc(ctx, 0, 0, r * 0.86, 0.2, 1.8, 4.2 * sc, "62, 238, 255", 0.88)
            glowArc(ctx, 0, 0, r * 0.86, 2.6, 4.1, 4.2 * sc, "62, 238, 255", 0.88)
            glowArc(ctx, 0, 0, r * 0.86, 4.7, 5.8, 4.2 * sc, "255, 200, 88", 0.82)
            ctx.restore()

            // Layer 4: 48-bar pulsing radial acoustic/neural spectrum halo
            ctx.save()
            ctx.translate(cx, cy); ctx.rotate(t * 0.05)
            for (var sb = 0; sb < 48; sb++) {
              var sba = (sb / 48) * Math.PI * 2
              var sv = 0.25 + 0.75 * Math.pow(0.5 + 0.5 * Math.sin(t * 2.2 + sb * 0.7), 2)
              ctx.strokeStyle = (sb % 8 === 0) ? "rgba(255, 195, 72, 0.78)" : "rgba(62, 238, 255, 0.55)"
              ctx.lineWidth = 1.6
              ctx.beginPath()
              ctx.moveTo(Math.cos(sba) * r * 0.73, Math.sin(sba) * r * 0.73)
              ctx.lineTo(Math.cos(sba) * r * (0.75 + 0.07 * sv), Math.sin(sba) * r * (0.75 + 0.07 * sv))
              ctx.stroke()
            }
            ctx.restore()

            // Layer 5: 3D Rotating Neural Sphere with Firing Synapses
            var rotY = t * 0.30, rotX = 0.30 + Math.sin(t * 0.19) * 0.22
            var cosY = Math.cos(rotY), sinY = Math.sin(rotY)
            var cosX = Math.cos(rotX), sinX = Math.sin(rotX)
            var spR = r * 0.65
            var proj = []
            for (var i = 0; i < root.neuralMesh.nodes.length; i++) {
              var n = root.neuralMesh.nodes[i]
              var x1 = n.x * cosY - n.z * sinY
              var z1 = n.x * sinY + n.z * cosY
              var y2 = n.y * cosX - z1 * sinX
              var z2 = n.y * sinX + z1 * cosX
              var p = 2.6 / (2.6 - z2 * 0.78)
              proj.push({ x: cx + x1 * spR * p, y: cy + y2 * spR * p, z: z2 })
            }
            var edges = root.neuralMesh.edges
            for (var ei = 0; ei < edges.length; ei++) {
              var ed = edges[ei]
              var A = proj[ed.a], B = proj[ed.b]
              var da = 0.15 + 0.30 * ((A.z + B.z) * 0.25 + 0.5)
              ctx.strokeStyle = ed.gold
                ? ("rgba(255, 175, 45, " + (da * 1.15).toFixed(3) + ")")
                : ("rgba(62, 238, 255, " + da.toFixed(3) + ")")
              ctx.lineWidth = 1.05
              ctx.beginPath(); ctx.moveTo(A.x, A.y); ctx.lineTo(B.x, B.y); ctx.stroke()
              if (ei % 5 === 0) {
                var tr2 = ((t * (0.50 + (ei % 3) * 0.14) + ei * 0.31) % 1.0)
                ctx.fillStyle = ed.gold ? "rgba(255, 232, 145, 0.96)" : "rgba(215, 253, 255, 0.96)"
                ctx.beginPath()
                ctx.arc(A.x + (B.x - A.x) * tr2, A.y + (B.y - A.y) * tr2, 2.5, 0, Math.PI * 2)
                ctx.fill()
              }
            }
            for (var ni2 = 0; ni2 < proj.length; ni2++) {
              var nd = proj[ni2]
              var zf = (nd.z + 1) * 0.5
              ctx.fillStyle = (ni2 % 3 === 0)
                ? ("rgba(255, 200, 80, " + (0.45 + 0.55 * zf).toFixed(3) + ")")
                : ("rgba(160, 248, 255, " + (0.45 + 0.55 * zf).toFixed(3) + ")")
              ctx.beginPath(); ctx.arc(nd.x, nd.y, 1.6 + 2.0 * zf, 0, Math.PI * 2); ctx.fill()
            }

            // RIGHT WING: Dual Resonance Gyro Dials + 3-Channel Phase Coherence Waveforms
            var rpx = w - Math.round(50 * sc) - lpw
            drawMiniPanel(ctx, rpx, lpy, lpw, lph, 14 * sc, "62, 238, 255")
            drawLeaderBeam(ctx, rpx - 4, cy - 30 * sc, cx + r * 1.46, cy - 30 * sc, cx + r * 1.24, cy - 12 * sc, "62, 238, 255", (pulseT + 0.25) % 1.0)
            drawLeaderBeam(ctx, rpx - 4, cy + 38 * sc, cx + r * 1.46, cy + 38 * sc, cx + r * 1.24, cy + 20 * sc, "255, 175, 45", (pulseT + 0.75) % 1.0)

            ctx.textAlign = "left"
            ctx.fillStyle = "rgba(62, 238, 255, 0.92)"
            ctx.fillText("PHASE COHERENCE MATRIX", rpx + 16 * sc, lpy + 24 * sc)

            // Dual micro-gyro rings side by side
            for (var md = 0; md < 2; md++) {
              var mcx = rpx + (md === 0 ? 74 : lpw - 74) * sc
              var mcy = lpy + 88 * sc
              var mr = 38 * sc
              ctx.strokeStyle = "rgba(0, 200, 240, 0.20)"
              ctx.lineWidth = 1
              ctx.beginPath(); ctx.arc(mcx, mcy, mr, 0, Math.PI * 2); ctx.stroke()
              var ma = (md === 0 ? t * 0.7 : -t * 0.55)
              glowArc(ctx, mcx, mcy, mr, ma, ma + 2.0, 3.8 * sc, md === 0 ? "255, 175, 45" : "62, 238, 255", 0.85)
              glowArc(ctx, mcx, mcy, mr * 0.66, -ma * 1.3, -ma * 1.3 + 2.4, 2.2 * sc, md === 0 ? "62, 238, 255" : "46, 242, 196", 0.80)
              ctx.textAlign = "center"
              ctx.fillStyle = "rgba(226, 253, 255, 0.90)"
              ctx.fillText(md === 0 ? "99.8%" : "0.001", mcx, mcy + 4 * sc)
            }

            // 3-Channel Interference Waves in bottom of right panel
            var wx0 = rpx + 16 * sc, wy0 = lpy + lph - 62 * sc, ww0 = lpw - 32 * sc, wh0 = 26 * sc
            var wCols = ["255, 185, 65", "62, 238, 255", "46, 242, 196"]
            for (var wc = 0; wc < 3; wc++) {
              ctx.strokeStyle = "rgba(" + wCols[wc] + ", " + (0.85 - wc * 0.18).toFixed(2) + ")"
              ctx.lineWidth = 1.5 - wc * 0.2
              ctx.beginPath()
              for (var sxi = 0; sxi <= 42; sxi++) {
                var sf2 = sxi / 42.0
                var senv = Math.sin(sf2 * Math.PI)
                var swy = wy0 + Math.sin(sf2 * Math.PI * (4 + wc * 2) + t * (1.8 + wc * 0.6)) * wh0 * senv
                if (sxi === 0) ctx.moveTo(wx0 + sf2 * ww0, swy)
                else ctx.lineTo(wx0 + sf2 * ww0, swy)
              }
              ctx.stroke()
            }
            ctx.textAlign = "left"
            ctx.fillStyle = "rgba(118, 191, 210, 0.80)"
            ctx.fillText("CONVERGENCE   LOCKED", wx0, lpy + lph - 16 * sc)
            ctx.restore()
          }

          // -------------------------------------------------------------------
          // SCENE 3: 3D MOLECULAR DOUBLE-HELIX LATTICE (Bio-Teal + Cyan + Gold)
          // -------------------------------------------------------------------
          function drawSceneMolecular(ctx, w, sy, sc, t, alpha) {
            ctx.save()
            ctx.globalAlpha = alpha
            var cx = w * 0.5
            var cy = sy * 0.46
            var span = Math.min(w * 0.66, 900 * sc)
            var amp = sy * 0.23

            var g = ctx.createRadialGradient(cx, cy, 20, cx, cy, span * 0.65)
            g.addColorStop(0.0, "rgba(46, 242, 196, 0.16)")
            g.addColorStop(0.5, "rgba(0, 190, 240, 0.06)")
            g.addColorStop(1.0, "rgba(1, 4, 9, 0.0)")
            ctx.fillStyle = g
            ctx.fillRect(0, 0, w, sy)

            ctx.strokeStyle = "rgba(46, 242, 196, 0.14)"
            ctx.lineWidth = 1
            ctx.beginPath()
            ctx.moveTo(cx - span * 0.54, cy); ctx.lineTo(cx + span * 0.54, cy)
            ctx.stroke()

            var steps = 36
            var strandA = [], strandB = []
            for (var i = 0; i <= steps; i++) {
              var f = i / steps
              var x = cx - span * 0.5 + f * span
              var ang = f * Math.PI * 4.2 + t * 1.1
              strandA.push({ x: x, y: cy + Math.sin(ang) * amp, z: Math.cos(ang) })
              strandB.push({ x: x, y: cy + Math.sin(ang + Math.PI) * amp, z: Math.cos(ang + Math.PI) })
            }
            for (var ri = 1; ri < steps; ri++) {
              var a = strandA[ri], b = strandB[ri]
              var front = 0.5 + 0.5 * Math.abs(a.z)
              ctx.strokeStyle = (ri % 4 === 0)
                ? ("rgba(255, 190, 72, " + (0.28 + 0.44 * front).toFixed(3) + ")")
                : ("rgba(46, 242, 196, " + (0.18 + 0.36 * front).toFixed(3) + ")")
              ctx.lineWidth = (ri % 4 === 0) ? 1.8 : 1.1
              ctx.beginPath(); ctx.moveTo(a.x, a.y); ctx.lineTo(b.x, b.y); ctx.stroke()
            }
            function drawRibbon(pts, rgb) {
              ctx.strokeStyle = "rgba(" + rgb + ", 0.25)"
              ctx.lineWidth = 6.0
              ctx.beginPath()
              for (var j = 0; j < pts.length; j++) { if (j === 0) ctx.moveTo(pts[j].x, pts[j].y); else ctx.lineTo(pts[j].x, pts[j].y) }
              ctx.stroke()
              ctx.strokeStyle = "rgba(" + rgb + ", 0.90)"
              ctx.lineWidth = 2.0
              ctx.beginPath()
              for (var j2 = 0; j2 < pts.length; j2++) { if (j2 === 0) ctx.moveTo(pts[j2].x, pts[j2].y); else ctx.lineTo(pts[j2].x, pts[j2].y) }
              ctx.stroke()
            }
            drawRibbon(strandA, "46, 242, 196")
            drawRibbon(strandB, "62, 238, 255")

            for (var ni = 0; ni <= steps; ni += 2) {
              var na = strandA[ni], nb = strandB[ni]
              ctx.fillStyle = (ni % 6 === 0) ? "rgba(255, 205, 95, 0.95)" : "rgba(195, 255, 240, 0.92)"
              ctx.beginPath(); ctx.arc(na.x, na.y, 2.2 + 2.4 * ((na.z + 1) * 0.5), 0, Math.PI * 2); ctx.fill()
              ctx.fillStyle = "rgba(195, 248, 255, 0.92)"
              ctx.beginPath(); ctx.arc(nb.x, nb.y, 2.2 + 2.4 * ((nb.z + 1) * 0.5), 0, Math.PI * 2); ctx.fill()
            }

            ctx.font = Math.max(9, Math.round(10.5 * sc)) + "px 'JetBrainsMono Nerd Font'"
            ctx.textAlign = "left"
            ctx.fillStyle = "rgba(46, 242, 196, 0.90)"
            ctx.fillText("MOLECULAR LATTICE // HELIX SYNTHESIS", cx - span * 0.5, sy * 0.12)
            ctx.textAlign = "right"
            ctx.fillStyle = "rgba(255, 190, 72, 0.88)"
            ctx.fillText("BOND STABILITY 99.2%  ·  PHASE " + ((t * 36) % 360).toFixed(0).padStart(3, "0") + "°", cx + span * 0.5, sy * 0.12)
            ctx.restore()
          }

          // -------------------------------------------------------------------
          // SCENE 4: WIDE TACTICAL RADAR & 3D WATERFALL SPECTROGRAM (Cyan/Amber)
          // -------------------------------------------------------------------
          function drawSceneSignal(ctx, w, sy, sc, t, alpha) {
            ctx.save()
            ctx.globalAlpha = alpha

            var rx = w * 0.27
            var ry = sy * 0.455
            var radR = Math.min(w * 0.128, sy * 0.32)

            var g = ctx.createRadialGradient(rx, ry, 10, rx, ry, radR * 1.6)
            g.addColorStop(0.0, "rgba(0, 212, 255, 0.15)")
            g.addColorStop(1.0, "rgba(1, 4, 9, 0.0)")
            ctx.fillStyle = g
            ctx.fillRect(0, 0, w, sy)

            ctx.save()
            ctx.translate(rx, ry)
            for (var rc = 1; rc <= 3; rc++) {
              ctx.strokeStyle = "rgba(62, 238, 255, " + (0.14 + rc * 0.08).toFixed(2) + ")"
              ctx.lineWidth = (rc === 3) ? 1.4 : 0.9
              ctx.beginPath(); ctx.arc(0, 0, radR * (rc / 3), 0, Math.PI * 2); ctx.stroke()
            }
            ctx.strokeStyle = "rgba(62, 238, 255, 0.18)"
            ctx.beginPath()
            ctx.moveTo(-radR * 1.08, 0); ctx.lineTo(radR * 1.08, 0)
            ctx.moveTo(0, -radR * 1.08); ctx.lineTo(0, radR * 1.08)
            ctx.stroke()

            ctx.save()
            ctx.rotate(-t * 0.10)
            glowArc(ctx, 0, 0, radR * 1.08, 0.2, 1.5, 5.5 * sc, "0, 212, 255", 0.72)
            glowArc(ctx, 0, 0, radR * 1.08, 3.3, 4.6, 5.5 * sc, "255, 165, 38", 0.80)
            ctx.restore()

            ctx.save()
            ctx.rotate(t * 0.72)
            for (var sw = 0; sw < 12; sw++) {
              var a0 = -0.68 * (sw / 12)
              var a1 = -0.68 * ((sw + 1) / 12)
              ctx.fillStyle = "rgba(62, 238, 255, " + (0.15 * (1.0 - sw / 12)).toFixed(3) + ")"
              ctx.beginPath(); ctx.moveTo(0, 0); ctx.arc(0, 0, radR, a1, a0); ctx.closePath(); ctx.fill()
            }
            ctx.strokeStyle = "rgba(215, 253, 255, 0.85)"
            ctx.lineWidth = 1.6
            ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(radR, 0); ctx.stroke()
            ctx.restore()

            var targets = [
              { a: 0.75, d: 0.56, gold: true },
              { a: 2.45, d: 0.74, gold: false },
              { a: 4.20, d: 0.44, gold: true },
              { a: 5.50, d: 0.68, gold: false }
            ]
            for (var ti = 0; ti < targets.length; ti++) {
              var tg = targets[ti]
              var bx = Math.cos(tg.a) * radR * tg.d, by = Math.sin(tg.a) * radR * tg.d
              var p = 0.45 + 0.55 * Math.sin(t * 2.6 + ti * 1.7)
              ctx.fillStyle = tg.gold ? ("rgba(255, 195, 72, " + p.toFixed(2) + ")") : ("rgba(62, 238, 255, " + p.toFixed(2) + ")")
              ctx.beginPath(); ctx.arc(bx, by, 3.0, 0, Math.PI * 2); ctx.fill()
              ctx.strokeStyle = ctx.fillStyle; ctx.lineWidth = 1.0
              ctx.strokeRect(bx - 7, by - 7, 14, 14)
            }
            ctx.restore()

            var sx = w * 0.48, sw2 = w * 0.44, syBase = sy * 0.44, sh = sy * 0.22
            for (var layer = 4; layer >= 0; layer--) {
              var offY = (layer - 2) * (15 * sc)
              var lAlpha = 0.20 + (4 - layer) * 0.18
              ctx.strokeStyle = (layer === 0) ? "rgba(255, 190, 72, 0.90)" : ("rgba(62, 238, 255, " + lAlpha.toFixed(2) + ")")
              ctx.lineWidth = (layer === 0) ? 2.0 : 1.3
              ctx.beginPath()
              for (var xi = 0; xi <= 56; xi++) {
                var f = xi / 56.0
                var env = Math.sin(f * Math.PI)
                var wv = Math.sin(f * Math.PI * (5.0 + layer * 1.1) + t * (1.8 + layer * 0.25))
                       + 0.45 * Math.cos(f * Math.PI * 11.0 - t * 2.4 + layer)
                var py = syBase + offY - wv * (sh * 0.26) * env
                if (xi === 0) ctx.moveTo(sx + f * sw2, py)
                else ctx.lineTo(sx + f * sw2, py)
              }
              ctx.stroke()
            }

            ctx.font = Math.max(9, Math.round(10.5 * sc)) + "px 'JetBrainsMono Nerd Font'"
            ctx.textAlign = "left"
            ctx.fillStyle = "rgba(62, 238, 255, 0.88)"
            ctx.fillText("SPECTRUM ANALYZER  ·  SNR +42.6 dB", sx, sy * 0.12)
            for (var li = 0; li < 3; li++) {
              var opIdx = (root.scifiStep + li) % root.scifiOps.length
              var newest = (li === 2)
              ctx.fillStyle = newest ? "rgba(226, 253, 255, 0.90)" : ("rgba(118, 191, 210, " + (0.34 + li * 0.20).toFixed(2) + ")")
              ctx.fillText((newest ? "▸ " : "  ") + root.scifiOps[opIdx], sx, sy * 0.69 + li * (18 * sc))
            }
            ctx.restore()
          }

          function drawSceneById(ctx, id, w, sy, sc, t, alpha) {
            switch (id % 5) {
              case 0: drawSceneCad(ctx, w, sy, sc, t, alpha); break
              case 1: drawSceneOrbital(ctx, w, sy, sc, t, alpha); break
              case 2: drawSceneNeural(ctx, w, sy, sc, t, alpha); break
              case 3: drawSceneMolecular(ctx, w, sy, sc, t, alpha); break
              default: drawSceneSignal(ctx, w, sy, sc, t, alpha); break
            }
          }

          onPaint: {
            var ctx = getContext("2d")
            var w = width
            var h = height
            var sc = win.uiScale
            var sy = win.splitY
            var t = root.elapsed

            ctx.clearRect(0, 0, w, h)

            var cycle = root.sceneHoldSec + root.sceneSlideSec
            var totalIdx = Math.floor(t / cycle)
            var inCycle = t - totalIdx * cycle
            var curScene = (totalIdx + root.startSceneOffset) % root.sceneCount
            var nextScene = (curScene + 1) % root.sceneCount
            var slideT = 0.0
            if (inCycle > root.sceneHoldSec) {
              slideT = easeInOutCubic((inCycle - root.sceneHoldSec) / root.sceneSlideSec)
            }

            // Parallax background drafting grid in top half
            var parallaxX = -(totalIdx * 0.35 + slideT * 0.35) * w
            var gStep = Math.max(42, Math.round(56 * sc))
            ctx.save()
            ctx.beginPath(); ctx.rect(0, 0, w, sy - 24 * sc); ctx.clip()

            ctx.strokeStyle = "rgba(0, 200, 240, 0.032)"
            ctx.lineWidth = 1
            ctx.beginPath()
            var xOff = ((parallaxX % gStep) + gStep) % gStep
            for (var gx = xOff; gx < w; gx += gStep) {
              ctx.moveTo(gx, 0); ctx.lineTo(gx, sy)
            }
            for (var gy = gStep * 0.5; gy < sy; gy += gStep) {
              ctx.moveTo(0, gy); ctx.lineTo(w, gy)
            }
            ctx.stroke()

            for (var pi = 0; pi < root.particles.length; pi++) {
              var pt = root.particles[pi]
              var px = ((pt.x + t * pt.vx - slideT * 0.25) % 1.0 + 1.0) % 1.0 * w
              var py = pt.y * h + Math.sin(t * 0.8 + pt.phase) * 7
              var tw = 0.16 + 0.42 * (0.5 + 0.5 * Math.sin(t * 1.5 + pt.phase))
              ctx.fillStyle = pt.gold
                ? ("rgba(255, 190, 72, " + tw.toFixed(3) + ")")
                : ("rgba(62, 238, 255, " + tw.toFixed(3) + ")")
              ctx.beginPath(); ctx.arc(px, py, pt.size, 0, Math.PI * 2); ctx.fill()
            }

            if (slideT <= 0.0001) {
              drawSceneById(ctx, curScene, w, sy, sc, t, 1.0)
            } else {
              ctx.save()
              ctx.translate(-slideT * w, 0)
              drawSceneById(ctx, curScene, w, sy, sc, t, 1.0 - slideT * 0.45)
              ctx.restore()

              ctx.save()
              ctx.translate((1.0 - slideT) * w, 0)
              drawSceneById(ctx, nextScene, w, sy, sc, t, 0.55 + slideT * 0.45)
              ctx.restore()
            }
            ctx.restore()

            // HORIZON BRIDGE + 5-SCENE INDICATOR BAR (cleanly separated from top visuals!)
            var hm = Math.round(48 * sc)
            var cx = w * 0.5
            ctx.strokeStyle = "rgba(0, 200, 240, 0.34)"
            ctx.lineWidth = 1.2
            ctx.beginPath()
            ctx.moveTo(hm, sy)
            ctx.lineTo(cx - 145 * sc, sy)
            ctx.lineTo(cx - 130 * sc, sy - 10 * sc)
            ctx.lineTo(cx + 130 * sc, sy - 10 * sc)
            ctx.lineTo(cx + 145 * sc, sy)
            ctx.lineTo(w - hm, sy)
            ctx.stroke()

            var activeIdx = (slideT > 0.5) ? nextScene : curScene
            var dotGap = 42 * sc
            var startDotX = cx - (dotGap * 2)
            for (var di = 0; di < root.sceneCount; di++) {
              var dx = startDotX + di * dotGap
              var isAct = (di === activeIdx)
              ctx.fillStyle = isAct ? "rgba(255, 190, 72, 0.95)" : "rgba(62, 238, 255, 0.28)"
              ctx.fillRect(dx - (isAct ? 12 * sc : 6 * sc), sy - 11.5 * sc, isAct ? 24 * sc : 12 * sc, 3)
            }

            ctx.font = Math.max(9, Math.round(10 * sc)) + "px 'JetBrainsMono Nerd Font'"
            ctx.textAlign = "center"
            ctx.fillStyle = "rgba(140, 212, 228, 0.85)"
            ctx.fillText(root.sceneLabels[activeIdx], cx, sy - 19 * sc)

            // CHAMFERED FRAMES FOR THE 3 ANCHORED BOTTOM REAL-INFO COLUMNS
            drawChamferCard(ctx, colLeft.x, colLeft.y, colLeft.width, colLeft.height, 16 * sc, "0, 224, 255")
            drawChamferCard(ctx, colMid.x, colMid.y, colMid.width, colMid.height, 16 * sc, "46, 242, 196")
            drawChamferCard(ctx, colRight.x, colRight.y, colRight.width, colRight.height, 16 * sc, "255, 175, 45")
          }
        }

        // =====================================================================
        // ANCHORED BOTTOM HALF: 3 CLEAN REAL-INFO COLUMNS (PRIVACY-SAFE)
        // =====================================================================
        readonly property real padX: Math.round(48 * win.uiScale)
        readonly property real colGap: Math.round(22 * win.uiScale)
        readonly property real colW: (width - padX * 2 - colGap * 2) / 3.0
        readonly property real colY: win.splitY + Math.round(18 * win.uiScale)
        readonly property real colH: height - colY - Math.round(28 * win.uiScale)

        // COLUMN 1 (LEFT): TIME, DATE, OS VERSION & UPTIME (clean & simple!)
        Item {
          id: colLeft
          x: scene.padX
          y: scene.colY
          width: scene.colW
          height: scene.colH

          Column {
            anchors { fill: parent; margins: Math.round(22 * win.uiScale) }
            spacing: Math.round(12 * win.uiScale)

            Row {
              spacing: 8
              Text {
                textFormat: Text.PlainText
                text: root.clockMain
                font.family: win.monoFont
                font.pixelSize: Math.max(40, Math.round(54 * win.uiScale))
                font.bold: true
                color: root.cyanHot
              }
              Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Text {
                  textFormat: Text.PlainText
                  text: ":" + root.clockSec
                  font.family: win.monoFont
                  font.pixelSize: Math.max(15, Math.round(20 * win.uiScale))
                  font.bold: true
                  color: root.cyanBright
                }
                Text {
                  textFormat: Text.PlainText
                  text: root.clockAp
                  font.family: win.monoFont
                  font.pixelSize: Math.max(11, Math.round(13 * win.uiScale))
                  font.bold: true
                  font.letterSpacing: 1.5
                  color: root.goldBright
                }
              }
            }

            Column {
              spacing: 3
              Text {
                textFormat: Text.PlainText
                text: root.clockDay
                font.family: win.monoFont
                font.pixelSize: Math.max(12, Math.round(15 * win.uiScale))
                font.bold: true
                font.letterSpacing: 2.8
                color: root.goldBright
              }
              Text {
                textFormat: Text.PlainText
                text: root.clockDate
                font.family: win.monoFont
                font.pixelSize: Math.max(11, Math.round(13 * win.uiScale))
                font.letterSpacing: 1.6
                color: root.textSoft
              }
            }

            Rectangle {
              width: parent.width; height: 1
              color: root.cyanMid; opacity: 0.45
            }

            Row {
              width: colLeft.width - Math.round(44 * win.uiScale)
              Text {
                textFormat: Text.PlainText
                text: "OS"
                font.family: win.monoFont; font.pixelSize: Math.max(12, Math.round(13 * win.uiScale))
                font.letterSpacing: 1.5; color: root.textSoft; width: parent.width * 0.28
              }
              Text {
                textFormat: Text.PlainText
                text: root.osVersion
                font.family: win.monoFont; font.pixelSize: Math.max(12, Math.round(13 * win.uiScale))
                font.bold: true; color: root.textBright
                horizontalAlignment: Text.AlignRight; elide: Text.ElideRight; width: parent.width * 0.72
              }
            }
          }
        }

        // COLUMN 2 (CENTER): LIVE CPU GRAPH, MEMORY, THERMAL & STORAGE
        Item {
          id: colMid
          x: scene.padX + scene.colW + scene.colGap
          y: scene.colY
          width: scene.colW
          height: scene.colH

          Column {
            anchors { fill: parent; margins: Math.round(20 * win.uiScale) }
            spacing: Math.round(12 * win.uiScale)

            Column {
              width: parent.width; spacing: 5
              Row {
                width: parent.width
                Text { textFormat: Text.PlainText; text: "CPU"; font.family: win.monoFont; font.pixelSize: 12; font.letterSpacing: 1.5; color: root.textSoft; width: parent.width * 0.50 }
                Text {
                  textFormat: Text.PlainText
                  text: root.cpuPct + "%"
                  font.family: win.monoFont; font.pixelSize: 13; font.bold: true
                  color: root.cpuPct >= 80 ? root.goldBright : root.cyanHot
                  horizontalAlignment: Text.AlignRight; width: parent.width * 0.50
                }
              }
              Canvas {
                id: cpuWave
                width: parent.width
                height: Math.round(42 * win.uiScale)
                antialiasing: true
                Connections {
                  target: root
                  function onCpuHistoryChanged() { cpuWave.requestPaint() }
                }
                onPaint: {
                  var ctx = getContext("2d")
                  var w = width, h = height
                  ctx.clearRect(0, 0, w, h)
                  var hist = root.cpuHistory
                  if (!hist || hist.length < 2) return
                  ctx.strokeStyle = "rgba(0, 200, 240, 0.14)"
                  ctx.lineWidth = 1
                  ctx.beginPath()
                  ctx.moveTo(0, h * 0.5); ctx.lineTo(w, h * 0.5)
                  ctx.moveTo(0, h - 1); ctx.lineTo(w, h - 1)
                  ctx.stroke()

                  var step = w / (hist.length - 1)
                  ctx.beginPath()
                  for (var i = 0; i < hist.length; i++) {
                    var vx = i * step
                    var vy = h - 3 - (Math.min(100, Math.max(0, hist[i])) / 100.0) * (h - 6)
                    if (i === 0) ctx.moveTo(vx, vy)
                    else ctx.lineTo(vx, vy)
                  }
                  ctx.save()
                  ctx.lineTo(w, h); ctx.lineTo(0, h); ctx.closePath()
                  var g = ctx.createLinearGradient(0, 0, 0, h)
                  g.addColorStop(0.0, "rgba(46, 242, 196, 0.34)")
                  g.addColorStop(1.0, "rgba(0, 200, 240, 0.02)")
                  ctx.fillStyle = g
                  ctx.fill()
                  ctx.restore()

                  ctx.strokeStyle = "#2ef2c4"
                  ctx.lineWidth = 1.8
                  ctx.beginPath()
                  for (var j = 0; j < hist.length; j++) {
                    var jx = j * step
                    var jy = h - 3 - (Math.min(100, Math.max(0, hist[j])) / 100.0) * (h - 6)
                    if (j === 0) ctx.moveTo(jx, jy)
                    else ctx.lineTo(jx, jy)
                  }
                  ctx.stroke()

                  var lastY = h - 3 - (Math.min(100, Math.max(0, hist[hist.length - 1])) / 100.0) * (h - 6)
                  ctx.fillStyle = "#e2fdff"
                  ctx.beginPath(); ctx.arc(w - 2, lastY, 2.5, 0, Math.PI * 2); ctx.fill()
                }
              }
            }

            Column {
              width: parent.width; spacing: 5
              Row {
                width: parent.width
                Text { textFormat: Text.PlainText; text: "MEMORY"; font.family: win.monoFont; font.pixelSize: 12; font.letterSpacing: 1.4; color: root.textSoft; width: parent.width * 0.40 }
                Text { textFormat: Text.PlainText; text: root.memUsedGb + " / " + root.memTotalGb + " GB (" + root.memPct + "%)"; font.family: win.monoFont; font.pixelSize: 12; font.bold: true; color: root.textBright; horizontalAlignment: Text.AlignRight; width: parent.width * 0.60 }
              }
              SegBar { width: parent.width; value: root.memPct / 100.0; activeColor: root.memPct >= 85 ? root.goldBright : root.cyanBright }
            }

            Column {
              width: parent.width; spacing: 5
              readonly property color tempCol: root.tempC >= 88 ? root.alertRed : (root.tempC >= 75 ? root.goldBright : root.tealBright)
              Row {
                width: parent.width
                Text { textFormat: Text.PlainText; text: "THERMAL"; font.family: win.monoFont; font.pixelSize: 12; font.letterSpacing: 1.4; color: root.textSoft; width: parent.width * 0.50 }
                Text { textFormat: Text.PlainText; text: root.tempC > 0 ? (root.tempC + " °C") : "—"; font.family: win.monoFont; font.pixelSize: 12; font.bold: true; color: parent.parent.tempCol; horizontalAlignment: Text.AlignRight; width: parent.width * 0.50 }
              }
              SegBar { width: parent.width; value: Math.min(1.0, Math.max(0.05, root.tempC / 100.0)); activeColor: parent.tempCol }
            }

            Column {
              width: parent.width; spacing: 5
              Row {
                width: parent.width
                Text { textFormat: Text.PlainText; text: "STORAGE"; font.family: win.monoFont; font.pixelSize: 12; font.letterSpacing: 1.4; color: root.textSoft; width: parent.width * 0.36 }
                Text { textFormat: Text.PlainText; text: root.diskFree + " GB free  ·  " + root.diskPct + "% used"; font.family: win.monoFont; font.pixelSize: 12; font.bold: true; color: root.diskPct >= 85 ? root.goldBright : root.textBright; horizontalAlignment: Text.AlignRight; width: parent.width * 0.64 }
              }
              SegBar { width: parent.width; value: root.diskPct / 100.0; activeColor: root.diskPct >= 85 ? root.goldBright : root.cyanMain }
            }
          }
        }

        // COLUMN 3 (RIGHT): BATTERY, PRIVACY-SAFE NETWORK, & LIVE AI QUOTAS
        Item {
          id: colRight
          x: scene.padX + (scene.colW + scene.colGap) * 2
          y: scene.colY
          width: scene.colW
          height: scene.colH

          Column {
            anchors { fill: parent; margins: Math.round(20 * win.uiScale) }
            spacing: Math.round(14 * win.uiScale)

            Column {
              width: parent.width; spacing: 5
              readonly property bool lowBat: root.batPct >= 0 && root.batPct <= 20
              Row {
                width: parent.width
                Text { textFormat: Text.PlainText; text: "BATTERY"; font.family: win.monoFont; font.pixelSize: 12; font.letterSpacing: 1.4; color: root.textSoft; width: parent.width * 0.40 }
                Text {
                  textFormat: Text.PlainText
                  text: root.batPct >= 0 ? (root.batPct + "%  ·  " + root.batStatus) : "AC"
                  font.family: win.monoFont; font.pixelSize: 12; font.bold: true
                  color: parent.parent.lowBat ? root.alertRed : root.cyanHot
                  horizontalAlignment: Text.AlignRight; width: parent.width * 0.60
                }
              }
              SegBar { width: parent.width; value: root.batPct >= 0 ? root.batPct / 100.0 : 1.0; activeColor: parent.lowBat ? root.alertRed : root.tealBright }
            }

            Row {
              width: parent.width
              Text { textFormat: Text.PlainText; text: "NETWORK"; font.family: win.monoFont; font.pixelSize: 12; font.letterSpacing: 1.4; color: root.textSoft; width: parent.width * 0.42 }
              Text {
                textFormat: Text.PlainText
                text: root.netState === "ONLINE" ? ("Online  ·  " + root.netType) : "Offline"
                font.family: win.monoFont; font.pixelSize: 12; font.bold: true
                color: root.netState === "ONLINE" ? root.tealBright : root.goldBright
                horizontalAlignment: Text.AlignRight; width: parent.width * 0.58
              }
            }

            Rectangle {
              width: parent.width; height: 1
              color: root.cyanMid; opacity: 0.45
            }

            Column {
              width: parent.width; spacing: 6
              Row {
                width: parent.width
                Text { textFormat: Text.PlainText; text: "GEMINI"; font.family: win.monoFont; font.pixelSize: 12; font.letterSpacing: 1.4; color: root.textSoft; width: parent.width * 0.34 }
                Text { textFormat: Text.PlainText; text: root.fmtAi(root.agy5h, root.agyWk); font.family: win.monoFont; font.pixelSize: 12; font.bold: true; color: root.cyanBright; horizontalAlignment: Text.AlignRight; width: parent.width * 0.66 }
              }
              Row {
                width: parent.width; spacing: 10
                Row {
                  width: (parent.width - 10) * 0.5; spacing: 6
                  Text { textFormat: Text.PlainText; text: "5H"; font.family: win.monoFont; font.pixelSize: 10; color: root.textDim; anchors.verticalCenter: parent.verticalCenter }
                  SegBar { width: parent.width - 20; segments: 10; value: root.agy5h >= 0 ? root.agy5h / 100.0 : 0.0; activeColor: root.agy5h >= 80 ? root.goldBright : root.cyanBright; anchors.verticalCenter: parent.verticalCenter }
                }
                Row {
                  width: (parent.width - 10) * 0.5; spacing: 6
                  Text { textFormat: Text.PlainText; text: "WK"; font.family: win.monoFont; font.pixelSize: 10; color: root.textDim; anchors.verticalCenter: parent.verticalCenter }
                  SegBar { width: parent.width - 20; segments: 10; value: root.agyWk >= 0 ? root.agyWk / 100.0 : 0.0; activeColor: root.agyWk >= 80 ? root.goldBright : root.cyanMain; anchors.verticalCenter: parent.verticalCenter }
                }
              }
            }

            Column {
              width: parent.width; spacing: 6
              Row {
                width: parent.width
                Text { textFormat: Text.PlainText; text: "CODEX"; font.family: win.monoFont; font.pixelSize: 12; font.letterSpacing: 1.4; color: root.textSoft; width: parent.width * 0.34 }
                Text { textFormat: Text.PlainText; text: root.fmtAi(root.codex5h, root.codexWk); font.family: win.monoFont; font.pixelSize: 12; font.bold: true; color: root.goldBright; horizontalAlignment: Text.AlignRight; width: parent.width * 0.66 }
              }
              Row {
                width: parent.width; spacing: 10
                Row {
                  width: (parent.width - 10) * 0.5; spacing: 6
                  Text { textFormat: Text.PlainText; text: "5H"; font.family: win.monoFont; font.pixelSize: 10; color: root.textDim; anchors.verticalCenter: parent.verticalCenter }
                  SegBar { width: parent.width - 20; segments: 10; value: root.codex5h >= 0 ? root.codex5h / 100.0 : 0.0; activeColor: root.codex5h >= 80 ? root.alertRed : root.goldBright; anchors.verticalCenter: parent.verticalCenter }
                }
                Row {
                  width: (parent.width - 10) * 0.5; spacing: 6
                  Text { textFormat: Text.PlainText; text: "WK"; font.family: win.monoFont; font.pixelSize: 10; color: root.textDim; anchors.verticalCenter: parent.verticalCenter }
                  SegBar { width: parent.width - 20; segments: 10; value: root.codexWk >= 0 ? root.codexWk / 100.0 : 0.0; activeColor: root.codexWk >= 80 ? root.alertRed : root.goldMain; anchors.verticalCenter: parent.verticalCenter }
                }
              }
            }
          }
        }
      }

      // Pointer dismissal handler
      MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.BlankCursor
        property real startX: -1
        property real startY: -1

        onPressed: root.dismiss()
        onPositionChanged: mouse => {
          if (!root.armed) {
            startX = mouse.x
            startY = mouse.y
            return
          }
          if (startX < 0) {
            startX = mouse.x
            startY = mouse.y
            return
          }
          var dx = mouse.x - startX
          var dy = mouse.y - startY
          if (dx * dx + dy * dy > 196) {
            root.dismiss()
          }
        }
      }
    }
  }
}
