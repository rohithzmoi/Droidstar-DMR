import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import "../theme"

// Kompakte Standard-Pegelanzeige (klassisches DroidStar-Design: schlanker Balken).
// Gleiche Schnittstelle wie HybridMeter, damit beide austauschbar sind.
Rectangle {
    id: root

    property var source: null
    property bool txActive: false
    property real rxLevelRaw: 0
    property real rxLevelScale: 8
    property string label: txActive ? qsTr("TX") : qsTr("RX")

    readonly property real minDb: -60
    readonly property real maxDb: 0
    property real level: 0   // 0..1 geglättet

    Tokens { id: t }

    implicitHeight: 34
    radius: 8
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
            var dbfs = root.minDb
            if (root.txActive && root.source && typeof root.source.get_output_dbfs === "function")
                dbfs = root.source.get_output_dbfs()
            if (root.txActive && dbfs > root.minDb) {
                v = dbfs
            } else if (root.rxLevelRaw > 0) {
                var lin = root.rxLevelRaw / root.rxLevelScale / 32768.0
                v = 20 * Math.log(Math.max(lin, 1e-6)) / Math.LN10
            }
            v = Math.max(root.minDb, Math.min(root.maxDb, v))
            var n = (v - root.minDb) / (root.maxDb - root.minDb)
            root.level += (n - root.level) * (n > root.level ? 0.6 : 0.12)
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 8

        Label {
            text: root.label
            font.pixelSize: 12
            font.bold: true
            color: root.txActive ? "#ff5a4f" : t.textMuted
            Layout.preferredWidth: 22
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 10
            radius: 5
            color: Qt.rgba(1, 1, 1, 0.08)
            clip: true

            Rectangle {
                width: parent.width * root.level
                height: parent.height
                radius: 5
                color: root.level > 0.9 ? "#ff5a4f" : (root.level > 0.7 ? "#f5b73b" : "#3ddc84")
            }
        }
    }
}
