import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import "../theme"

Rectangle {
    id: root

    // Set by the caller
    property var source: null          // page.droidstarRef
    property bool txActive: false
    property real rxLevelRaw: 0        // appState.outputLevel (fallback for RX)
    property real rxLevelScale: 8      // DMR reports level() * 8
    property string label: txActive ? qsTr("TX") : qsTr("RX")

    readonly property real minDb: -60
    readonly property real maxDb: 0
    property real level: minDb
    property real peak: minDb
    property real rawDb: minDb
    property real peakTs: 0

    Tokens { id: t }

    implicitHeight: 120
    radius: 12
    color: t.surface
    border.color: t.stroke
    border.width: 1
    Accessible.role: Accessible.ProgressBar
    Accessible.name: qsTr("Audio level")

    Timer {
            interval: 33
            repeat: true
            running: root.visible
            onTriggered: {
                var v = root.minDb

                // TX: fetch real dBFS from the engine when it is being fed.
                // If it stays at the default (-96), fall back to the raw-level path
                // so the microphone display in the needle is preserved.
                var dbfs = root.minDb
                if (root.txActive && root.source && typeof root.source.get_output_dbfs === "function") {
                    dbfs = root.source.get_output_dbfs()
                }

                if (root.txActive && dbfs > root.minDb) {
                    v = dbfs
                } else if (root.rxLevelRaw > 0) {
                    var lin = root.rxLevelRaw / root.rxLevelScale / 32768.0
                    v = 20 * Math.log(Math.max(lin, 1e-6)) / Math.LN10
                }

                v = Math.max(root.minDb, Math.min(root.maxDb, v))
                root.rawDb = v

                // Needle: fast rise, slow fall
                root.level += (v - root.level) * (v > root.level ? 0.6 : 0.12)

                // Peak hold: hold for 1 s, then slowly decay
                var now = Date.now()
                if (v >= root.peak) {
                    root.peak = v
                    root.peakTs = now
                } else if (now - root.peakTs > 1000) {
                    root.peak = Math.max(v, root.peak - 1.0)
                }
                gauge.requestPaint()
            }
        }

    Canvas {
        id: gauge
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: parent.width * 0.60

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var cx = width / 2
            var cy = height - 20
            var r = Math.min(width / 2 - 30, height - 50)
            if (r < 20) return

            function ang(db) {
                var d = Math.max(root.minDb, Math.min(root.maxDb, db))
                return Math.PI * (1 + (d - root.minDb) / (root.maxDb - root.minDb))
            }
            function seg(a, b, col) {
                ctx.beginPath()
                ctx.strokeStyle = col
                ctx.lineWidth = 6
                ctx.lineCap = "butt"
                ctx.arc(cx, cy, r, ang(a), ang(b), false)
                ctx.stroke()
            }

            // Base scale
            ctx.beginPath()
            ctx.strokeStyle = t.surface3
            ctx.lineWidth = 9
            ctx.lineCap = "round"
            ctx.arc(cx, cy, r, Math.PI, 2 * Math.PI, false)
            ctx.stroke()

            // Color zones
            seg(-60, -18, t.success)
            seg(-18, -6, t.warning)
            seg(-6, 0, t.danger)

            // Scale ticks
            ctx.font = "10px sans-serif"
            ctx.fillStyle = t.textMuted
            ctx.strokeStyle = t.textMuted
            ctx.lineWidth = 1.2
            ctx.textAlign = "center"
            ctx.textBaseline = "middle"
            var ticks = [-60, -40, -20, -10, 0]
            for (var i = 0; i < ticks.length; i++) {
                var a = ang(ticks[i])
                var ca = Math.cos(a)
                var sa = Math.sin(a)
                var tx = cx + (r + 20) * ca
                var ty = cy + (r + 20) * sa
                var tickLabel = String(ticks[i])
                ctx.beginPath()
                ctx.moveTo(cx + (r + 6) * ca, cy + (r + 6) * sa)
                ctx.lineTo(cx + (r + 10) * ca, cy + (r + 10) * sa)
                ctx.stroke()
                ctx.fillText(tickLabel, tx, ty)
            }

            // Peak-hold marker
            var pa = ang(root.peak)
            ctx.beginPath()
            ctx.strokeStyle = t.text
            ctx.lineWidth = 3
            ctx.lineCap = "butt"
            ctx.moveTo(cx + (r - 9) * Math.cos(pa), cy + (r - 9) * Math.sin(pa))
            ctx.lineTo(cx + (r + 4) * Math.cos(pa), cy + (r + 4) * Math.sin(pa))
            ctx.stroke()

            // Needle
            var na = ang(root.level)
            ctx.beginPath()
            ctx.strokeStyle = root.txActive ? t.danger : t.accent
            ctx.lineWidth = 3.5
            ctx.lineCap = "round"
            ctx.moveTo(cx, cy)
            ctx.lineTo(cx + (r - 4) * Math.cos(na), cy + (r - 4) * Math.sin(na))
            ctx.stroke()

            // Needle pivot
            ctx.beginPath()
            ctx.fillStyle = root.txActive ? t.danger : t.accent
            ctx.arc(cx, cy, 6, 0, 2 * Math.PI, false)
            ctx.fill()
        }
    }

    Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width * 0.36
        height: parent.height - 20
        radius: 10
        color: t.surface2
        border.color: t.stroke
        border.width: 1

        Column {
            anchors.centerIn: parent
            spacing: 2

            Label {
                text: root.label
                color: root.txActive ? t.danger : t.accent
                font.pixelSize: t.fsCaption
                font.bold: true
            }
            Label {
                text: root.rawDb <= root.minDb + 0.5 ? "–∞" : Math.round(root.level)
                color: t.text
                font.pixelSize: 26
                font.bold: true
            }
            Label {
                text: qsTr("Peak ") + (root.peak <= root.minDb + 0.5 ? "–" : Math.round(root.peak))
                color: t.textMuted
                font.pixelSize: t.fsCaption
            }
        }
    }
}