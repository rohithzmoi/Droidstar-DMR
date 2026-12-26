/*
    Rufzeichen-Links in der Live Activity: kleine Logo-Buttons (QRZ.com,
    HamQTH, eigene Seiten). Klick öffnet die Seite des aktuellen bzw.
    zuletzt gehörten Rufzeichens im Browser.
    Daten: C++-Objekt "callsignLinks" (callsignlinks.h/.cpp).
    GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import "../theme"

Rectangle {
    id: root

    Tokens { id: t }

    property var appState: null
    property var app: null
    // true = eigene Zeile mit Beschriftung "Rufzeichen  DL1NGH" (wenn kein Wavelog-Button daneben steht)
    property bool showLabel: true

    readonly property bool available: typeof callsignLinks !== "undefined" && callsignLinks !== null
    readonly property string mode: appState ? String(appState.mode || "") : ""

    property string lastRawCall: ""
    readonly property string liveCall: appState ? String(appState.data1 || "").trim() : ""
    readonly property string fallbackCall: (appState && appState.lastHeardEntries && appState.lastHeardEntries.length > 0)
                                           ? String(appState.lastHeardEntries[0].callsign || "").trim() : ""
    readonly property string rawCall: liveCall !== "" ? liveCall : (lastRawCall !== "" ? lastRawCall : fallbackCall)
    readonly property string call: available ? callsignLinks.cleanCallsign(rawCall) : ""
    readonly property bool callValid: call.length >= 3 && /[0-9]/.test(call) && /[A-Z]/.test(call)
    readonly property var items: available ? callsignLinks.enabledLinks : []

    onLiveCallChanged: if (liveCall !== "") lastRawCall = liveCall
    onModeChanged: lastRawCall = ""

    readonly property bool shouldShow: available && callValid && items.length > 0
    visible: shouldShow

    implicitWidth: row.implicitWidth + 16
    implicitHeight: Math.max(44, row.implicitHeight + 16)
    radius: 12
    color: t.surface
    border.color: t.stroke
    border.width: 1

    RowLayout {
        id: row
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        spacing: 6

        Label {
            visible: root.showLabel
            text: qsTr("Callsign")
            font.pixelSize: t.fsSmall
            font.bold: true
            color: t.textMuted
        }
        Label {
            visible: root.showLabel
            Layout.fillWidth: true
            text: root.call
            font.pixelSize: t.fsBody
            font.bold: true
            font.family: "monospace"
            color: t.text
            elide: Text.ElideRight
        }

        // Repeater in einer einfachen Row (nicht direkt im RowLayout): beim
        // Neuaufbau der Liste (Logo geladen, Link hinzugefuegt) stuerzt sonst
        // QQuickLayout mit bereits geloeschten Delegates ab (Qt 6.4 getestet).
        Row {
            spacing: 6
            Layout.alignment: Qt.AlignVCenter
        Repeater {
            model: root.items
            delegate: Item {
                id: btn
                required property var modelData
                implicitWidth: 28
                implicitHeight: 28

                LinkIcon {
                    anchors.centerIn: parent
                    size: btn.pressed ? 24 : 26
                    name: btn.modelData.name
                    iconFile: btn.modelData.iconFile
                    loading: btn.modelData.loading
                }
                property bool pressed: ma.pressed
                MouseArea {
                    id: ma
                    anchors.fill: parent
                    anchors.margins: -4          // etwas groessere Trefferflaeche
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        var msg = callsignLinks.open(btn.modelData.id, root.call)
                        if (msg !== "" && root.app && root.app.notify) root.app.notify(msg, "", null, "info")
                    }
                }
                ToolTip.visible: ma.containsMouse
                ToolTip.delay: 400
                ToolTip.text: qsTr("Open %1 on %2").arg(root.call).arg(btn.modelData.name)
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Open %1 on %2").arg(root.call).arg(btn.modelData.name)
            }
        }
    }
        }
}
