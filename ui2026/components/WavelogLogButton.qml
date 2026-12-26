/*
    "Log to Wavelog" button for the Live Activity.
    Visible only when Wavelog is set up (wavelogClient.loggedIn) and a
    callsign is active or was last heard.
    Data sources (App2026 appState, unchanged):
      data1 = current callsign (FMF e.g. "DL1NGH-AP2"),
      labelN/dataN = field name/value (e.g. "Talkgroup" -> 26363),
      dmrtgid, mode, lastHeardEntries[0].callsign/tgid (fallback).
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

    readonly property bool available: typeof wavelogClient !== "undefined" && wavelogClient !== null
    readonly property string mode: appState ? String(appState.mode || "") : ""

    // Last seen speaker (persists after the transmission ends)
    property string lastRawCall: ""
    property string lastTg: ""
    property string lastMode: ""
    property string feedback: ""
    property bool feedbackOk: true
    property int dupSeconds: -1          // >= 0: already logged dupSeconds seconds ago

    readonly property string liveCall: appState ? String(appState.data1 || "").trim() : ""
    readonly property string fallbackCall: (appState && appState.lastHeardEntries && appState.lastHeardEntries.length > 0)
                    ? String(appState.lastHeardEntries[0].callsign || "").trim() : ""
    readonly property string rawCall: liveCall !== "" ? liveCall : (lastRawCall !== "" ? lastRawCall : fallbackCall)
    readonly property string call: available ? wavelogClient.cleanCallsign(rawCall) : ""
    readonly property bool callValid: available && call !== "" && wavelogClient.isValidCallsign(call)

    // Own visibility condition: a child's "visible" becomes false as soon as
    // the parent is invisible -> parents may only query shouldShow.
    readonly property bool shouldShow: available && wavelogClient.loggedIn && callValid
    visible: shouldShow

    function fieldByLabel(names) {
        if (!appState) return ""
        for (var n = 1; n <= 6; ++n) {
            var lab = String(appState["label" + n] || "").toLowerCase().replace(/[:\s]+$/, "")
            for (var i = 0; i < names.length; ++i)
                if (lab === names[i]) return String(appState["data" + n] || "").trim()
        }
        return ""
    }
    function currentTg() {
        var tg = fieldByLabel(["talkgroup", "tg", "tgid", "dst", "destination"])
        if (tg === "" && appState && appState.dmrtgid) tg = String(appState.dmrtgid)
        if (tg === "" && appState && appState.lastHeardEntries && appState.lastHeardEntries.length > 0
                && appState.lastHeardEntries[0].tgid > 0)
            tg = String(appState.lastHeardEntries[0].tgid)
        return tg
    }
    function refreshDup() {
        dupSeconds = (available && callValid) ? wavelogClient.secondsSinceLogged(call) : -1
    }
    function buildComment() {
        var m = lastMode !== "" ? lastMode : mode
        var tg = lastTg
        var target = tg !== "" ? tg : ""
        switch (m) {
        case "FMF":  return target !== "" ? qsTr("FM-Funknetz TG %1 via DroidStar").arg(target) : qsTr("FM-Funknetz via DroidStar")
        case "DMR":  return target !== "" ? qsTr("DMR TG %1 via DroidStar").arg(target) : qsTr("DMR via DroidStar")
        case "P25":  return target !== "" ? qsTr("P25 TG %1 via DroidStar").arg(target) : qsTr("P25 via DroidStar")
        case "NXDN": return target !== "" ? qsTr("NXDN TG %1 via DroidStar").arg(target) : qsTr("NXDN via DroidStar")
        case "IAX":  return qsTr("AllStar/IAX via DroidStar")
        default:     return target !== "" ? qsTr("%1 %2 via DroidStar").arg(m).arg(target) : qsTr("%1 via DroidStar").arg(m)
        }
    }
    function doLog(force) {
        if (!available || !callValid) return
        feedback = ""
        var m = lastMode !== "" ? lastMode : mode
        if (force) wavelogClient.logQsoForce(call, m, "", "", "", "", buildComment())
        else wavelogClient.logQso(call, m, "", "", "", "", buildComment())
    }

    onLiveCallChanged: {
        if (liveCall === "") return
        if (liveCall !== lastRawCall) feedback = ""
        lastRawCall = liveCall
        lastTg = currentTg()
        lastMode = mode
        refreshDup()
    }
    onModeChanged: { lastRawCall = ""; lastTg = ""; lastMode = ""; feedback = ""; refreshDup() }
    onCallChanged: refreshDup()

    Timer {   // Keep the duplicate-log display up to date
        interval: 15000
        repeat: true
        running: root.visible
        onTriggered: root.refreshDup()
    }
    // "Logged ✓" is built with qsTr(); drop it on a UI language switch (server messages stay)
    Connections {
        target: (typeof languageManager !== "undefined") ? languageManager : null
        ignoreUnknownSignals: true
        function onLanguageChanged() { if (root.feedbackOk) root.feedback = "" }
    }
    Timer {
        id: feedbackTimer
        interval: 8000
        onTriggered: root.feedback = ""
    }

    Connections {
        target: root.available ? wavelogClient : null
        ignoreUnknownSignals: true
        function onQsoLogged(c, message) {
            if (c !== root.call) return
            root.feedbackOk = true
            root.feedback = qsTr("Logged ✓")
            root.refreshDup()
            feedbackTimer.restart()
            if (root.app && root.app.notify) root.app.notify(qsTr("Wavelog: %1 logged ✓").arg(c), "", null, "success")
        }
        function onQsoFailed(c, message) {
            if (c !== root.call) return
            root.feedbackOk = false
            root.feedback = message
            root.refreshDup()
            feedbackTimer.restart()
            if (root.app && root.app.notify) root.app.notify(qsTr("Wavelog: %1").arg(message), "", null, "error")
        }
    }

    implicitHeight: col.implicitHeight + 16
    radius: 12
    color: t.surface
    border.color: t.stroke
    border.width: 1

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: 8
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Label {
                Layout.fillWidth: true
                text: root.dupSeconds >= 0
                    ? qsTr("%1 logged %2 min ago").arg(root.call).arg(Math.max(1, Math.round(root.dupSeconds / 60)))
                    : (root.liveCall !== "" ? qsTr("Active: %1").arg(root.call) : qsTr("Last heard: %1").arg(root.call))
                font.pixelSize: t.fsSmall
                color: t.textMuted
                elide: Text.ElideRight
            }
            AppButton {
                visible: root.dupSeconds < 0 || root.dupSeconds >= 600
                enabled: !wavelogClient.busy
                busy: root.available && wavelogClient.busy
                tone: "primary"
                glyph: "\uf02d"          // book
                text: qsTr("Log to Wavelog")
                onClicked: root.doLog(false)
            }
            AppButton {
                visible: root.dupSeconds >= 0 && root.dupSeconds < 600
                enabled: !wavelogClient.busy
                tone: "warning"
                glyph: "\uf021"          // refresh
                text: qsTr("Log anyway")
                onClicked: root.doLog(true)
            }
        }
        Label {
            Layout.fillWidth: true
            visible: root.feedback !== ""
            text: root.feedback
            font.pixelSize: t.fsSmall
            font.bold: root.feedbackOk
            color: root.feedbackOk ? t.success : t.danger
            wrapMode: Text.WordWrap
        }
    }
}