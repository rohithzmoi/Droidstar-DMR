/*
    Copyright (C) 2024-2026 Rohith Namboothiri

    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU General Public License for more details.

    You should have received a copy of the GNU General Public License
    along with this program.  If not, see <https://www.gnu.org/licenses/>.
*/

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import QtMultimedia
import QtCore
import "../components"
import "../theme"

Page {
    id: page
    title: qsTr("Main")
    padding: 0

    property var app: null
    // [PC] When App2026 mounts the page via the Loader, page.app is only assigned
    // after the page has been built - so apply the saved order once at that point.
    onAppChanged: Qt.callLater(applyMainCardOrder)
    required property var droidstarRef
    required property var appState
    required property var logHandlerRef
    property var vuidUpdaterRef: null
    property Component headerActions: null


    Tokens { id: t }

        // [PC] Re-attach the boxes in the saved order. QML layouts
        // always append items at the end, so re-parent all of them in the target order.
        function applyMainCardOrder() {
            var defs = [
                { key: "connection", obj: connectionSection },
                { key: "sstv",       obj: sstvSection },
                { key: "aprs",       obj: aprsCard },
                { key: "rxtx",       obj: txSection },
                { key: "live",       obj: liveSection }
            ]
                    var saved = String(page.app && page.app.layoutSettingsRef
                    ? page.app.layoutSettingsRef.mainPageOrder
                    : "").split(",")
            var seq = []
            for (var s = 0; s < saved.length; s++) {
                var key = String(saved[s]).trim()
                for (var d = 0; d < defs.length; d++) {
                    if (defs[d].key === key && seq.indexOf(defs[d]) < 0)
                    seq.push(defs[d])
                }
            }
            // Append missing keys at the end in the default order
            for (var r = 0; r < defs.length; r++)
                if (seq.indexOf(defs[r]) < 0)
                    seq.push(defs[r])
            for (var i = 0; i < seq.length; i++) {
                // Live Activity stays in the right column in the wide layout
                var target = (seq[i].obj === liveSection && page.wide) ? rightCol : leftCol
                seq[i].obj.parent = null
                seq[i].obj.parent = target
            }
    }

    background: Rectangle { color: t.bg }

    // Local UI models
    readonly property var modesModel: ["REF", "DCS", "XRF", "YSF", "FCS", "DMR", "P25", "NXDN", "M17", "IAX", "FMF", "ECHOLINK"]
    readonly property var modulesModel: ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M",
                    "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z"]
    readonly property var ccsModel: ["CC0", "CC1", "CC2", "CC3", "CC4", "CC5", "CC6", "CC7",
                    "CC8", "CC9", "CC10", "CC11", "CC12", "CC13", "CC14", "CC15"]
    readonly property var m17CanModel: ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12", "13", "14", "15"]

    readonly property var fmfTalkgroupsModel: [
        "262 – Germany", "2 – CQ CQ ALL", "9 – Local only", "20 – Test Area",
        "91 – Worldwide", "92 – Europe", "228 – Switzerland", "232 – Austria",
        "777 – MultiRegioLink", "1080 – Rundspruch Nord-Ostsee", "1262 – Rundspruch Deutschland",
        "9990 – Echo test",
        "26599 – SSTV", "265990 – SSTV",
        "2620 – Mecklenburg-Western Pomerania", "2621 – Berlin / Brandenburg",
        "2622 – Hamburg / Schleswig-Holstein", "2623 – Lower Saxony / Bremen",
        "2624 – North Rhine-Westphalia", "2625 – Rhineland-Palatinate / Saarland",
        "2626 – Hesse", "2627 – Baden-Württemberg", "2628 – Bavaria",
        "2629 – Thuringia / Saxony", "26207 – Saxony-Anhalt",
        "400 – QSY Pool", "401 – QSY Pool", "402 – QSY Pool"
    ]

    readonly property string mode: appState ? appState.mode : ""
    readonly property bool isDstar: mode === "REF" || mode === "DCS" || mode === "XRF"
    readonly property bool usesTalkgroup: mode === "DMR" || mode === "P25" || mode === "NXDN" || mode === "FMF"
    readonly property bool busy: appState && (appState.connected || appState.connecting)
    readonly property bool m17Direct: mode === "M17" && appState && appState.mmdvmDirect
    // Legacy parity: mode/host are fixed for the life of a connection.
    readonly property bool canChangeLink: !busy || m17Direct
    readonly property bool canChangeModule: !busy || mode === "REF" || m17Direct

    // Holds a talkgroup chosen from the recent sheet until the field has
    // finished restoring focus, so the old value cannot overwrite it.
    property string forcedTgid: ""
    signal syncTgField(string tgValue)

    function loadTalkgroup(tg, asPrivate) {
        var raw = (tg === undefined || tg === null) ? "" : String(tg)
        var v = raw.replace(/[^0-9]/g, "")
        if (v === "" || v.length > 8)
            return false
        page.forcedTgid = v
        if (page.appState)
            page.appState.dmrtgid = v
        page.syncTgField(v)
        if (page.app) {
            if (page.mode === "DMR" || page.mode === "") {
                page.app.quickSwitchToTalkgroup(v, false, !!asPrivate)
            } else {
                page.app.commitTalkgroup(v)
            }
        }
        page.syncTgField(v)
        forcedTgTimer.ticks = 0
        forcedTgTimer.restart()
        return true
    }

    Timer {
        id: forcedTgTimer
        interval: 60
        repeat: true
        property int ticks: 0
        onTriggered: {
            if (page.forcedTgid === "") {
                ticks = 0
                stop()
                return
            }
            if (page.appState && page.appState.dmrtgid !== page.forcedTgid)
                page.appState.dmrtgid = page.forcedTgid
            page.syncTgField(page.forcedTgid)
            ticks++
            if (ticks >= 5) {
                page.forcedTgid = ""
                ticks = 0
                stop()
            }
        }
    }

    // ─── SSTV state (FMF talkgroups 26599 / 265990) ───
    // Backend bridge: SstvBackend reports the image URL and status bar via the
    // signals passed on by the app class; all calls are typeof-
    // ensured so that the site remains operational even without a C++ backend.
    readonly property var sstvModesModel: [
        "Robot 36", "Robot 72", "Scottie 1", "Scottie 2", "Scottie DX",
        "Martin 1", "Martin 2", "Martin 3", "Martin 4",
        "PD50", "PD90", "PD120", "PD160", "PD180", "PD240", "PD290"
    ]
    readonly property bool sstvActive: page.mode === "FMF" &&
        ["26599", "265990"].indexOf(String(appState ? appState.dmrtgid : "").trim()) >= 0
    property bool sstvRxActive: false
    property string sstvMode: "Robot 36"
    property string sstvPreviewUrl: ""
    property string sstvStatusText: ""
    property bool aprsOpen: false
    property var sstvLastFrame: null             // ← here (root level)
    property string sstvPendingCapturePath: ""   // ← here (root level)
    property bool sstvTxRunning: false
    property string sstvSelectedUrl: ""   // Selected TX image (gallery or camera)
    property int sstvRotation: 0          // total rotation in degrees (0/90/180/270)
    property string sstvRotatedUrl: ""    // file URL of the rotated version ("" = send the original)
    property string sstvGreeting: ""      // greeting text from the text field for the image transmission
    // TX image selected by the user (gallery/folder or camera), as a URL.
    // On Android, the native file dialogue returns content:// URLs.

    function sstvStartRxAuto() {
        if (!page.droidstarRef || typeof page.droidstarRef.sstvSetRxActive !== "function") return
        page.sstvRxActive = true
        page.sstvPreviewUrl = ""
        page.droidstarRef.sstvSetRxActive(true)
    }

    onSstvActiveChanged: {
        if (!page.sstvActive) {
            page.sstvResetState()                    // leaving the TG -> off
        } else if (appState && appState.connected && !page.sstvRxActive) {
            page.sstvStartRxAuto()                    // SSTV TG -> switch on automatically
        }
    }

    Connections {
            target: page.droidstarRef
            function onSstvPreviewUrlChanged(url) { page.sstvPreviewUrl = page.sstvNormUrl(url) }
            function onSstvStatusTextChanged(text) { page.sstvBackendStatusText = text; page.sstvStatusText = text }
    }
    // Messages set from JS below are one-off texts; after a UI language switch fall back to the
    // backend status line (re-sent in the new language) instead of keeping the old language.
    property string sstvBackendStatusText: ""
    Connections {
            target: (typeof languageManager !== "undefined") ? languageManager : null
            ignoreUnknownSignals: true
            function onLanguageChanged() { page.sstvStatusText = page.sstvRxActive ? page.sstvBackendStatusText : "" }
    }
    function sstvSetMode(name) {
            page.sstvMode = name
            if (page.droidstarRef && typeof page.droidstarRef.sstvSetMode === "function")
                page.droidstarRef.sstvSetMode(name)
        }
        function sstvToggleRx() {
            if (!page.droidstarRef || typeof page.droidstarRef.sstvSetRxActive !== "function") {
                page.sstvStatusText = qsTr("SSTV backend not yet connected (codec integration to follow).")
                return
            }
            page.sstvRxActive = !page.sstvRxActive
            if (page.sstvRxActive) page.sstvPreviewUrl = ""
            page.droidstarRef.sstvSetRxActive(page.sstvRxActive)
            if (!page.sstvRxActive) page.sstvStatusText = ""
        }
        // Turns bare paths into valid file:/// URLs – for QML image sources only
            function sstvNormUrl(u) {
                u = String(u)
                if (u === "") return ""
                if (u.indexOf("file://") === 0 || u.indexOf("content://") === 0 || u.indexOf("image://") === 0)
                    return u
                if (u.length > 2 && u[1] === ":")        // Windows "D:/…"
                    return "file:///" + u
                if (u[0] === "/")                    // Android: absolute path
                    return "file://" + u
                return u
            }

            function sstvSetSelectedImage(url) {
                if (url === undefined || url === null) return
                var u = String(url)
                if (u === "") return
                page.sstvSelectedUrl = u
                page.sstvRotation = 0
                page.sstvRotatedUrl = ""
                page.sstvPreviewUrl = page.sstvNormUrl(u)
                if (page.droidstarRef && typeof page.droidstarRef.sstvSetImage === "function")
                    page.droidstarRef.sstvSetImage(u)
            }

            // Rotates the selected TX image by ±90° per tap; 0 restores the original.
            // The rotation is done by the C++ backend (sstvRotateImage) and returns a file URL.
            function sstvRotate(deg) {
                console.log("SSTV: sstvRotate(" + deg + ") selectedUrl =", page.sstvSelectedUrl)
                if (page.sstvSelectedUrl === "") return
                page.sstvRotation = ((page.sstvRotation + deg) % 360 + 360) % 360
                if (page.sstvRotation === 0) {
                    page.sstvRotatedUrl = ""
                    page.sstvPreviewUrl = page.sstvNormUrl(page.sstvSelectedUrl)
                    if (page.droidstarRef && typeof page.droidstarRef.sstvSetImage === "function")
                    page.droidstarRef.sstvSetImage(page.sstvSelectedUrl)
                    page.sstvStatusText = ""
                    return
                }
                if (!page.droidstarRef || typeof page.droidstarRef.sstvRotateImage !== "function") {
                    page.sstvStatusText = qsTr("Rotate: backend function sstvRotateImage is missing.")
                    page.sstvRotation = ((page.sstvRotation - deg) % 360 + 360) % 360
                    return
                }
                var out = page.droidstarRef.sstvRotateImage(page.sstvSelectedUrl, page.sstvRotation)
                if (out === undefined || out === null || String(out) === "") {
                    page.sstvStatusText = qsTr("Rotation failed – see log.")
                    page.sstvRotation = ((page.sstvRotation - deg) % 360 + 360) % 360
                    return
                }
                page.sstvApplyRotatedFile(String(out), page.sstvRotation)
            }

            // Adopts the rotated file saved by C++ for preview and transmission
            function sstvApplyRotatedFile(fileUrl, angle) {
                console.log("SSTV: sstvApplyRotatedFile", fileUrl, angle)
                page.sstvRotatedUrl = fileUrl
                page.sstvPreviewUrl = page.sstvNormUrl(fileUrl)
                if (page.droidstarRef && typeof page.droidstarRef.sstvSetImage === "function")
                    page.droidstarRef.sstvSetImage(fileUrl)
                page.sstvStatusText = qsTr("Image rotated by %1° – this version will be sent.").arg(angle)
            }

            // [PC] Remove the selected TX image from the preview; deleteFiles =
                    // true also deletes the files (own captures + rotated version)
                    function sstvDeleteSelected(deleteFiles) {
                    console.log("SSTV: sstvDeleteSelected | deleteFiles:", deleteFiles,
                    "| selectedUrl:", page.sstvSelectedUrl)
                    if (deleteFiles) {
                    var urls = [page.sstvRotatedUrl, page.sstvSelectedUrl]
                    for (var i = 0; i < urls.length; i++) {
                    var u = String(urls[i] || "")
                    if (u !== "" && u.indexOf("image://") !== 0 && page.droidstarRef
                    && typeof page.droidstarRef.sstvDeleteImage === "function")
                    page.droidstarRef.sstvDeleteImage(u)
                    }
                    }
                    if (page.droidstarRef && typeof page.droidstarRef.sstvClearImage === "function")
                    page.droidstarRef.sstvClearImage()
                    page.sstvSelectedUrl = ""
                    page.sstvPreviewUrl = ""
                    page.sstvRotatedUrl = ""
                    page.sstvRotation = 0
                    page.sstvStatusText = deleteFiles ? qsTr("Image deleted.")
                    : qsTr("Image selection removed.")
            }

                    // [PC] Automatic cleanup after a successful transmit:
                    // remove the sent image from preview and backend and delete
                    // the associated files. Gallery images (content://) remain
                    // untouched - Android does not allow the app to delete them directly.
                    function sstvAutoCleanupAfterTx() {
                    console.log("SSTV: sstvAutoCleanupAfterTx | selectedUrl:", page.sstvSelectedUrl,
                    "| rotatedUrl:", page.sstvRotatedUrl)
                    var urls = [page.sstvRotatedUrl, page.sstvSelectedUrl]
                    for (var i = 0; i < urls.length; i++) {
                    var u = String(urls[i] || "")
                    if (u === "" || u.indexOf("image://") === 0 || u.indexOf("content://") === 0)
                    continue
                    if (page.droidstarRef && typeof page.droidstarRef.sstvDeleteImage === "function")
                    page.droidstarRef.sstvDeleteImage(u)
                    }
                    if (page.droidstarRef && typeof page.droidstarRef.sstvClearImage === "function")
                    page.droidstarRef.sstvClearImage()
                    page.sstvSelectedUrl = ""
                    page.sstvPreviewUrl = ""
                    page.sstvRotatedUrl = ""
                    page.sstvRotation = 0
                    page.sstvStatusText = qsTr("Transmission finished ✔ – image deleted automatically.")
                    }

            function sstvTransmit() {
                    if (!page.droidstarRef || typeof page.droidstarRef.sstvTransmitImage !== "function") {
                    page.sstvStatusText = qsTr("SSTV backend not yet connected (Codec integration to follow).")
                    return
                    }
                    // Adopt the greeting text fresh at transmit time. Deliberately WITHOUT access
                    // to the field ID sstvGreetField: from this page level the ID
                    // (deep inside the SSTV box) is not guaranteed to be resolvable – if the access
                    // failed, this block would be silently skipped. page.sstvGreeting is maintained
                    // by onTextEdited on every input and is always up to date.
                    console.log("SSTV: greeting text to backend →", page.sstvGreeting)
                    if (page.droidstarRef && typeof page.droidstarRef.sstvSetGreeting === "function")
                    page.droidstarRef.sstvSetGreeting(page.sstvGreeting)
                    // Prefer the rotated version; skip image:// preview URLs (C++ cannot load them)
                    var sendUrl = (page.sstvRotatedUrl !== "") ? page.sstvRotatedUrl : page.sstvSelectedUrl
                    if (sendUrl === "") {
                    page.sstvStatusText = qsTr("No image selected – select or capture an image first.")
                    return
                    }
                    if (sendUrl !== "" && sendUrl.indexOf("image://") !== 0
                    && typeof page.droidstarRef.sstvSetImage === "function")
                    page.droidstarRef.sstvSetImage(sendUrl)
                    page.droidstarRef.sstvTransmitImage()
                    }

            function sstvOpenCamera() {
                console.log("SSTV: sstvOpenCamera | os:", Qt.platform.os,
                    "| permission:", sstvCameraPermission.status)
                if (Qt.platform.os === "android") {
                    // [PC] Native CameraX path (Mi 9: QtMultimedia HAL errors)
                    if (page.droidstarRef && typeof page.droidstarRef.sstvCaptureNative === "function") {
                    page.sstvStatusText = qsTr("Opening native camera…")
                    page.droidstarRef.sstvCaptureNative()
                    return
                    }
                    page.sstvStatusText = qsTr("Native camera bridge missing – please rebuild the backend.")
                    return
                }
                // Desktop: the existing QML camera popup remains
                if (typeof sstvCameraPopup.startCapture !== "function") {
                    console.log("SSTV: sstvCameraPopup without startCapture – popup block incomplete!")
                    return
                }
                if (sstvCameraPermission.status === Qt.PermissionStatus.Granted)
                    sstvCameraPopup.startCapture()
                else
                    sstvCameraPermission.request()
            }

            function sstvResetState() {
                if (page.droidstarRef && typeof page.droidstarRef.sstvSetRxActive === "function")
                    page.droidstarRef.sstvSetRxActive(false)
                page.sstvRxActive = false
                page.sstvPreviewUrl = ""
                page.sstvStatusText = ""
            }

    readonly property var _smsThreads: (app && app.smsManagerRef) ? (app.smsManagerRef.threads || []) : []
    function unreadFrom(dmrId) {
        if (!(dmrId > 0)) return 0
        var key = "p:" + dmrId
        for (var i = 0; i < page._smsThreads.length; i++) {
            var th = page._smsThreads[i]
            if (th && th.threadKey === key) return parseInt(th.unreadCount || "0") || 0
        }
        return 0
    }

    // Two columns (controls | live activity) from ~700pt: every landscape phone qualifies, not just the
    // Pro Max sizes, so the TX button and sliders never stretch across the whole screen
    readonly property bool wide: scroller.width >= 700

    // QSO Replay. hasRecording() is a plain invokable, so bump a revision whenever the engine's clip
    // set changes to re-evaluate the Replay buttons (a pruned clip hides its button immediately).
    readonly property var replayEngine: (app && app.replayEngineRef) ? app.replayEngineRef : null
    readonly property var replayPlayer: (app && app.replayPlayerRef) ? app.replayPlayerRef : null
    property int replayRevision: 0
    Connections {
        target: page.droidstarRef
        function onSstvNativeCaptureFinished(path) {
            // [PC] Callback of the CameraX bridge
            if (path === undefined || path === null || String(path) === "") {
                page.sstvStatusText = qsTr("Capture cancelled.")
                return
            }
            page.sstvSetSelectedImage(page.sstvNormUrl(String(path)))
            page.sstvStatusText = ""
        }
    }
    function playHeardReplay(entry) {
        if (!page.replayPlayer || !entry || !entry.latestClipId) return
        var who = entry.callsign !== "" ? entry.callsign : qsTr("ID %1").arg(entry.dmrID || 0)
        var tm = String(entry.latestClipTime || "")
        var when = tm.length >= 16 ? tm.substring(11, 16) : ""
        var label = (entry.latestClipKind === "tx" ? qsTr("My TX") + " · " : "") + who + (when !== "" ? " · " + when : "")
        page.replayPlayer.play(entry.latestClipId, label)
    }
    readonly property int captionLines: (page.wide || scroller.height >= 740 || !connectionSection.expanded) ? 3 : 2
    FontMetrics { id: captionMetrics; font.pixelSize: t.fsBody }

    // UX: once connected, focus on live status; re-open Connection after disconnect.
    Connections {
        target: page.appState
        function onConnectedChanged() {
            connectionSection.expanded = !page.appState.connected
            if (!page.appState.connected) {
                page.sstvResetState()
            } else if (page.sstvActive && !page.sstvRxActive) {
                page.sstvStartRxAuto()
            }
        }
    }

    // [PC] Live adoption: SettingsPage writes the MainPage order into the
        // shared layoutSettings (App2026) - MainPage re-attaches immediately.
        Connections {
            target: page.app ? page.app.layoutSettingsRef : null
            function onMainPageOrderChanged() { Qt.callLater(page.applyMainCardOrder) }
        }

    Component.onCompleted: {
                if (appState && appState.connected) connectionSection.expanded = false
                // [PC] Apply the order; refresh on width change and
                // when returning from Settings. The page lives in a Loader
                // (App2026 keeps pages alive) whose visible toggles on
                // navigation – the page itself always remains visible: true.
                applyMainCardOrder()
                page.wideChanged.connect(applyMainCardOrder)
                if (page.parent)
                    page.parent.visibleChanged.connect(function() {
                    if (page.parent.visible) Qt.callLater(applyMainCardOrder)
                    })
                console.log("[SSTV check] app:",
                    page.app ? typeof page.app.sstvSetRxActive : "app missing",
                    "| droidstarRef:",
                    page.droidstarRef ? typeof page.droidstarRef.sstvSetRxActive : "droidstarRef missing")
        }

    Flickable {
        id: scroller
        anchors.fill: parent
        contentWidth: width
        contentHeight: contentRow.implicitHeight + homeFooter.implicitHeight + 36
        boundsBehavior: Flickable.DragOverBounds
        ScrollIndicator.vertical: ScrollIndicator {}

        RowLayout {
            id: contentRow
            x: Math.max(10, (scroller.width - width) / 2)
            y: 12
            width: Math.min(scroller.width - 20, page.wide ? 1180 : t.maxContentWidth)
            spacing: 12

            ColumnLayout {
                id: leftCol
                Layout.fillWidth: true
                Layout.preferredWidth: 100
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignTop
                spacing: 12

                // ────
                // CONNECTION
                // ────
                CollapsibleSection {
                    id: connectionSection
                    title: qsTr("Connection")
                    statusText: (appState && appState.connected)
                    ? (appState.mode + " • " + appState.selectedHost)
                    : ((appState && appState.connecting) ? qsTr("Connecting…") : "")
                    // Narrow headers (Slide Over, small phones) drop the mode prefix instead of eliding the host
                    statusTextShort: (appState && appState.connected) ? appState.selectedHost : ""
                    statusIcon: (appState && appState.connected && appState.odtpActive) ? "\uf0e7" : ""
                    statusColor: (appState && appState.connected) ? t.success : t.warning
                    statusWhenCollapsedOnly: true

                    content: ColumnLayout {
                    id: connCol
                    spacing: 12
                    readonly property bool narrow: width < 340

                    // Missing identity hint
                    Rectangle {
                    Layout.fillWidth: true
                    visible: !!(appState && (appState.callsign === "" || (page.mode === "DMR" && appState.dmrid === "")))
                    implicitHeight: hintRow.implicitHeight + 18
                    radius: 10
                    color: t.tint(t.warning, 0.1)
                    border.color: t.tint(t.warning, 0.5)
                    border.width: 1

                    RowLayout {
                    id: hintRow
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 6
                    spacing: 8
                    Label { text: "\uf071"; font.family: "FontAwesome"; color: t.warning; font.pixelSize: 13 }
                    Label {
                    Layout.fillWidth: true
                    text: appState && appState.callsign === "" ? qsTr("Set your callsign to connect.")
                    : qsTr("DMR needs your DMR ID.")
                    color: t.text
                    font.pixelSize: t.fsSmall
                    wrapMode: Text.WordWrap
                    }
                    Button {
                    text: qsTr("Settings")
                    flat: true
                    onClicked: if (page.app) page.app.navigate("settings")
                    }
                    }
                    }

                    // Mode & Host
                    GridLayout {
                    Layout.fillWidth: true
                    columns: connCol.narrow ? 1 : 2
                    columnSpacing: 10
                    rowSpacing: 10

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 0
                    spacing: 4
                    Label { text: qsTr("Mode"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    SearchableComboSheet {
                    // Filtered/sorted according to settings -> Operating modes (modeConfig).
                    // “order” and “enabledModes” are referenced so that the list is updated when
                    // Changes have been recalculated; the current mode is always retained.
                    model: (typeof modeConfig !== "undefined" && modeConfig !== null)
                    ? (modeConfig.order.length + modeConfig.enabledModes.length >= 0
                    ? modeConfig.modesFor(page.mode) : page.modesModel)
                    : page.modesModel
                    currentText: page.mode
                    sheetTitle: qsTr("Select Mode")
                    searchable: false
                    enabled: !page.busy
                    onActivated: function(index, text) { if (page.app) page.app.setMode(text) }
                    }
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 2
                    Layout.minimumWidth: 0
                    spacing: 4
                    Label {
                    text: qsTr("Host") + ((appState && appState.hostsModel.length > 0) ? "  (" + appState.hostsModel.length + ")" : "")
                    font.pixelSize: t.fsCaption; color: t.textMuted
                    }
                    SearchableComboSheet {
                    model: appState ? appState.hostsModel : []
                    currentText: appState ? appState.selectedHost : ""
                    sheetTitle: qsTr("Select %1 Host").arg(page.mode)
                    placeholderText: (appState && appState.hostsModel.length === 0) ? qsTr("No hosts, please update host files") : qsTr("Select host…")
                    enabled: page.canChangeLink
                    itemIconColor: t.accent
                    itemIconFn: function(hostName) {
                    if (page.mode !== "DMR" || !(appState && appState.bmOdtp)) return ""
                    if (page.droidstarRef && typeof page.droidstarRef.is_odtp_host === "function") {
                    return page.droidstarRef.is_odtp_host(hostName) ? "\uf0e7" : ""
                    }
                    return String(hostName || "").toUpperCase().indexOf("BM") === 0 ? "\uf0e7" : ""
                    }
                    onActivated: function(index, text) { if (page.app) page.app.setHost(text) }
                    }
                    }
                    }

                    // Mode-specific controls
                    GridLayout {
                    Layout.fillWidth: true
                    columns: connCol.narrow ? 2 : 3
                    columnSpacing: 10
                    rowSpacing: 10
                    visible: page.isDstar || page.mode === "M17" || page.mode === "DMR"

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 100
                    Layout.minimumWidth: 0
                    visible: page.isDstar || page.mode === "M17"
                    spacing: 4
                    Label { text: qsTr("Module"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    SearchableComboSheet {
                    model: page.modulesModel
                    currentText: appState ? appState.module : "A"
                    sheetTitle: qsTr("Select Module")
                    searchable: false
                    enabled: page.canChangeModule
                    onActivated: function(index, text) { if (page.app) page.app.setModule(text) }
                    }
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 100
                    Layout.minimumWidth: 0
                    visible: page.mode === "DMR"
                    spacing: 4
                    Label { text: qsTr("Slot"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    SegmentedControl {
                    options: [{ label: qsTr("TS1"), value: 0 }, { label: qsTr("TS2"), value: 1 }]
                    currentValue: appState ? appState.dmrSlot : 1
                    onSelected: function(value) { if (page.app) page.app.setDmrSlot(value) }
                    }
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 100
                    Layout.minimumWidth: 0
                    visible: page.mode === "DMR"
                    spacing: 4
                    Label { text: qsTr("Color Code"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    SearchableComboSheet {
                    model: page.ccsModel
                    currentText: appState ? page.ccsModel[appState.dmrCc] : "CC1"
                    sheetTitle: qsTr("Select Color Code")
                    searchable: false
                    onActivated: function(index) { if (page.app) page.app.setDmrCc(index) }
                    }
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 100
                    Layout.minimumWidth: 0
                    visible: page.mode === "M17"
                    spacing: 4
                    Label { text: qsTr("CAN"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    SearchableComboSheet {
                    model: page.m17CanModel
                    currentText: appState ? appState.modemM17CAN : "0"
                    sheetTitle: qsTr("Select Channel Access Number")
                    searchable: false
                    onActivated: function(index, text) { if (page.app) page.app.setM17Can(text) }
                    }
                    }
                    }

                    // Talkgroup / Private Call Target ID
                    ColumnLayout {
                    Layout.fillWidth: true
                    visible: page.usesTalkgroup
                    spacing: 4

                    Label {
                    text: (page.mode === "DMR" && appState && appState.privateCall)
                    ? qsTr("Private Call DMR ID")
                    : qsTr("Talkgroup")
                    font.pixelSize: t.fsCaption
                    color: (page.mode === "DMR" && appState && appState.privateCall) ? t.warning : t.textMuted
                    }

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    AppTextField {
                    id: tgField
                    Layout.fillWidth: true
                    Layout.minimumWidth: 60
                    placeholderText: (page.mode === "DMR" && appState && appState.privateCall)
                    ? qsTr("DMR ID (e.g. 9990)")
                    : qsTr("Talkgroup ID")
                    // Numbers-and-punctuation pad: unlike the iOS number pad it has a Done key
                    inputMethodHints: Qt.ImhPreferNumbers | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                    EnterKey.type: Qt.EnterKeyDone
                    validator: RegularExpressionValidator { regularExpression: /[0-9]{0,8}/ }
                    Accessible.name: qsTr("Talkgroup ID")

                    property string _committed: ""
                    Component.onCompleted: { text = appState ? appState.dmrtgid : ""; _committed = text }
                    Connections {
                    target: page
                    function onSyncTgField(tgValue) {
                    tgAutoCommitTimer.stop()
                    tgField.focus = false
                    tgField.text = tgValue
                    tgField._committed = tgValue
                    }
                    }
                    Connections {
                    target: page.appState
                    function onDmrtgidChanged() {
                    if (page.forcedTgid !== "") {
                    tgAutoCommitTimer.stop()
                    tgField.text = page.forcedTgid
                    tgField._committed = page.forcedTgid
                    return
                    }
                    var nextTg = String(page.appState.dmrtgid || "")
                    if (!tgField.activeFocus || tgField.text !== nextTg) {
                    tgAutoCommitTimer.stop()
                    tgField.text = nextTg
                    tgField._committed = nextTg
                    }
                    }
                    }

                    Timer {
                    id: tgAutoCommitTimer
                    interval: 900
                    repeat: false
                    onTriggered: tgField.commit()
                    }

                    function commit() {
                    tgAutoCommitTimer.stop()
                    if (text === _committed) return
                    _committed = text
                    if (!page.droidstarRef) return

                    var cleaned = text.trim()
                    if (page.mode === "DMR" && page.appState &&
                    (page.appState.connected || page.appState.connecting) &&
                    cleaned !== "" && parseInt(cleaned) > 0) {
                    if (typeof page.droidstarRef.quickSwitchToTalkgroup === "function")
                    page.droidstarRef.quickSwitchToTalkgroup(cleaned, false, !!page.appState.privateCall)
                    // [PC] FMF: switch TG live on an open connection (MSG_SELECT_TG)
                    } else if (page.mode === "FMF" && page.appState &&
                    page.appState.connected && cleaned !== "" &&
                    parseInt(cleaned) > 0) {
                    if (typeof page.droidstarRef.commitTalkgroup === "function")
                    page.droidstarRef.commitTalkgroup(text)
                    if (typeof page.droidstarRef.fmf_select_tg_runtime === "function")
                    page.droidstarRef.fmf_select_tg_runtime(cleaned)
                    } else {
                    if (typeof page.droidstarRef.commitTalkgroup === "function")
                    page.droidstarRef.commitTalkgroup(text)
                    }
                    }

                    onTextEdited: {
                    if (page.appState) page.appState.dmrtgid = text
                    tgAutoCommitTimer.restart()
                    }
                    onAccepted: { commit(); focus = false }
                    onEditingFinished: {
                    if (page.forcedTgid !== "") {
                    text = page.forcedTgid
                    _committed = text
                    tgAutoCommitTimer.stop()
                    } else {
                    commit()
                    }
                    }
                    onActiveFocusChanged: {
                    if (!activeFocus) {
                    if (page.forcedTgid !== "") {
                    text = page.forcedTgid
                    _committed = text
                    tgAutoCommitTimer.stop()
                    } else {
                    commit()
                    }
                    }
                    }
                    }

                    // 1-tap Star / Pin current Talkgroup as Favourite
                    Button {
                    id: favCurrentButton
                    readonly property bool curIsFav: !!(page.app && tgField.text.trim() !== "" &&
                    page.app.isFavouriteTalkgroup(tgField.text.trim()))
                    Layout.preferredHeight: t.controlHeight
                    Layout.preferredWidth: t.controlHeight
                    flat: true
                    text: curIsFav ? "\uf005" : "\uf006"
                    font.family: "FontAwesome"
                    font.pixelSize: 16
                    enabled: tgField.text.trim() !== "" && parseInt(tgField.text.trim()) > 0
                    Accessible.name: curIsFav ? qsTr("Unpin favourite talkgroup") : qsTr("Pin talkgroup as favourite")
                    palette.buttonText: curIsFav ? t.warning : t.textMuted
                    background: Rectangle {
                    radius: 10
                    color: favCurrentButton.curIsFav ? t.tint(t.warning, 0.16)
                    : (favCurrentButton.down ? t.surface3 : t.surface)
                    border.color: favCurrentButton.curIsFav ? t.tint(t.warning, 0.65) : t.stroke
                    border.width: 1
                    opacity: favCurrentButton.enabled ? 1 : 0.45
                    }
                    onClicked: {
                    tgField.commit()
                    if (page.app && tgField.text.trim() !== "") {
                    page.app.toggleFavouriteTalkgroup(tgField.text.trim())
                    }
                    }
                    }

                    // Recent & Favourite Talkgroups searchable sheet
                    Button {
                    id: recentButton
                    Layout.preferredHeight: t.controlHeight
                    Layout.preferredWidth: t.controlHeight
                    flat: true
                    text: "\uf1da"
                    font.family: "FontAwesome"
                    font.pixelSize: 16
                    enabled: page.usesTalkgroup || page.mode === "ECHOLINK"
                    Accessible.name: qsTr("Recent and favourite talkgroups")
                    background: Rectangle {
                    radius: 10
                    color: recentButton.down ? t.surface3 : t.surface
                    border.color: recentTgSheet.opened ? t.accent : t.stroke
                    border.width: 1
                    opacity: recentButton.enabled ? 1 : 0.45
                    }
                    onClicked: {
                    tgField.commit()
                    recentTgSheet.openSheet()
                    }
                    }

                    ChipToggle {
                    visible: page.mode === "DMR"
                    Layout.fillWidth: false
                    Layout.preferredHeight: t.controlHeight
                    text: qsTr("Private")
                    glyph: "\uf007"
                    checked: !!(appState && appState.privateCall)
                    activeColor: t.warning
                    onClicked: {
                    tgField.commit()
                    if (page.app) page.app.setPrivateCall(!appState.privateCall)
                    }
                    }
                    }
                    }

                    // IAX DTMF
                    RowLayout {
                    Layout.fillWidth: true
                    visible: page.mode === "IAX"
                    spacing: 8
                    AppTextField {
                    id: dtmfField
                    Layout.fillWidth: true
                    placeholderText: qsTr("DTMF digits (0-9 * #)")
                    inputMethodHints: Qt.ImhDialableCharactersOnly
                    validator: RegularExpressionValidator { regularExpression: /[0-9A-Da-d*#]*/ }
                    onAccepted: sendDtmf.clicked()
                    }
                    AppButton {
                    id: sendDtmf
                    text: qsTr("Send")
                    tone: "primary"
                    enabled: dtmfField.text.length > 0 && !!(appState && appState.connected)
                    onClicked: {
                    page.droidstarRef.dtmf_send_clicked(dtmfField.text)
                    dtmfField.clear()
                    }
                    }
                    }

                    // Connect button
                    AppButton {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 50
                    font.pixelSize: 16
                    tone: (appState && appState.connected) ? "danger"
                    : ((appState && appState.connecting) ? "warning" : "primary")
                    busy: !!(appState && appState.connecting)
                    glyph: (appState && appState.connected) ? "\uf011" : "\uf1e6"
                    text: (appState && appState.connecting) ? qsTr("Connecting… tap to cancel")
                    : ((appState && appState.connected) ? qsTr("Disconnect") : qsTr("Connect"))
                    enabled: !!appState
                    onClicked: if (page.app) page.app.connectOrDisconnect()
                    }
                    Rectangle {
                    Layout.preferredWidth: 8
                    Layout.preferredHeight: 8
                    radius: 4
                    color: (appState && appState.connected) ? t.success : (appState && appState.connecting ? t.warning : t.danger)
                    }
                    Label {
                    visible: !!(appState && appState.connected && appState.odtpActive)
                    text: "\uf0e7"
                    font.family: "FontAwesome"
                    font.pixelSize: 11
                    color: t.success
                    }
                    }
                }

                // ────
                // SSTV (FMF mode only, talkgroup 26599 / 265990)
                // ────
                CollapsibleSection {
                    id: sstvSection
                    visible: page.sstvActive
                    title: qsTr("SSTV")
                    statusText: (page.sstvStatusText !== "") ? page.sstvStatusText
                    : ((appState && appState.connected) ? page.sstvMode : qsTr("Ready"))
                    statusWhenCollapsedOnly: false

                    content: ColumnLayout {
                    id: sstvCol
                    spacing: 12

                    Label {
                    Layout.fillWidth: true
                    text: qsTr("Receiving and transmitting SSTV images on the FMF SSTV talk group.")
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }

                    // Warning: whilst not connected
                    Rectangle {
                    Layout.fillWidth: true
                    visible: !(appState && appState.connected)
                    implicitHeight: sstvWarnRow.implicitHeight + 16
                    radius: 10
                    color: t.tint(t.warning, 0.1)
                    border.color: t.tint(t.warning, 0.5)
                    border.width: 1

                    RowLayout {
                    id: sstvWarnRow
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8
                    Label { text: "\uf071"; font.family: "FontAwesome"; color: t.warning; font.pixelSize: 13 }
                    Label {
                    Layout.fillWidth: true
                    text: qsTr("Connect to the FMF station to be able to receive and transmit SSTV.")
                    color: t.text
                    font.pixelSize: t.fsSmall
                    wrapMode: Text.WordWrap
                    }
                    }
                    }

                    // Image display in SSTV 4:3 format (e.g. 320 x 240)
                    Rectangle {
                    id: sstvPreview
                    Layout.fillWidth: true
                    implicitHeight: width * 0.75
                    radius: 12
                    clip: true
                    color: "#0d1117"
                    border.color: (appState && appState.connected) ? t.stroke : t.tint(t.warning, 0.4)
                    border.width: 1

                    Image {
                    anchors.fill: parent
                    anchors.margins: 4
                    source: {
                    var u = (page.sstvPreviewUrl !== "") ? page.sstvPreviewUrl : page.sstvSelectedUrl
                    return (u !== "") ? page.sstvNormUrl(u) : ""
                    }
                    fillMode: Image.PreserveAspectFit
                    visible: (page.sstvPreviewUrl !== "") || (page.sstvSelectedUrl !== "")
                    cache: false
                    }

                    Column {
                    anchors.centerIn: parent
                    visible: (page.sstvPreviewUrl === "") && (page.sstvSelectedUrl === "")
                    spacing: 8

                    Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "\uf03e"
                    font.family: "FontAwesome"
                    font.pixelSize: 34
                    color: t.textMuted
                    opacity: 0.6
                    }
                    Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: page.sstvRxActive ? qsTr("Receive…")
                    : qsTr("Waiting for the SSTV transmission…")
                    font.pixelSize: t.fsSmall
                    color: t.textMuted
                    }
                    }

                    // [PC] Trash bin: delete/remove the selection in the preview window
                    ToolButton {
                    id: sstvDeleteButton
                    visible: page.sstvSelectedUrl !== ""
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 8
                    z: 10
                    text: String.fromCharCode(0xf1f8)
                    font.family: "FontAwesome"
                    font.pixelSize: 14
                    palette.buttonText: "white"
                    Accessible.name: qsTr("Delete selected image")
                    onClicked: sstvDeleteDialog.open()
                    background: Rectangle {
                    radius: 10
                    color: sstvDeleteButton.down ? t.surface3
                    : Qt.rgba(0, 0, 0, 0.55)
                    border.color: t.stroke
                    border.width: 1
                    }
                    }

                    // Status bar at the bottom
                    Rectangle {
                    id: sstvStatusRect
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    visible: page.sstvStatusText !== ""
                    height: sstvStatusLbl.implicitHeight + 12
                    color: Qt.rgba(0, 0, 0, 0.65)

                    Label {
                    id: sstvStatusLbl
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    verticalAlignment: Text.AlignVCenter
                    text: page.sstvStatusText
                    font.pixelSize: t.fsCaption
                    color: "white"
                    elide: Text.ElideRight
                    }
                    }
                    }

                    ProgressBar {
                    id: sstvTxBar
                    visible: page.sstvTxRunning
                    from: 0; to: 1; value: 0
                    Layout.fillWidth: true
                    }

                    Timer {
                    id: sstvTxDoneTimer
                    interval: 5000
                    onTriggered: { page.sstvTxRunning = false; sstvTxBar.value = 0 }
                    }

                    Connections {
                    target: page.droidstarRef

                    function onSstvTxProgress(elapsedSec, totalSec) {
                    console.log("[QML] TX progress received:", elapsedSec, totalSec)
                    page.sstvTxRunning = true
                    sstvTxBar.to = Math.max(totalSec, 1)
                    sstvTxBar.value = elapsedSec
                    page.sstvStatusText = qsTr("TX running: %1 / %2 s").arg(elapsedSec).arg(totalSec)
                    }

                    function onSstvTxFinished() {
                    console.log("[QML] TX finished received")
                    sstvTxBar.value = sstvTxBar.to
                    sstvTxDoneTimer.restart()
                    page.sstvAutoCleanupAfterTx()
                    }
                    }

                    // SSTV mode selection (all 16 SSTVAF modes)
                    ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Label { text: qsTr("SSTV mode"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    SearchableComboSheet {
                    Layout.fillWidth: true
                    model: page.sstvModesModel
                    currentText: page.sstvMode
                    sheetTitle: qsTr("Select SSTV Mode")
                    searchable: false
                    onActivated: function(index, text) { page.sstvSetMode(text) }
                    }
                    }

                    // Greeting text to be displayed during transmission
                    ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Label { text: qsTr("A picture says more than a thousand words"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    AppTextField {
                    id: sstvGreetField
                    Layout.fillWidth: true
                    placeholderText: qsTr("e.g. 73 from Hamburg …")
                    onTextEdited: page.sstvGreeting = text
                    onEditingFinished: {
                    page.sstvGreeting = text
                    if (page.droidstarRef && typeof page.droidstarRef.sstvSetGreeting === "function")
                    page.droidstarRef.sstvSetGreeting(text)
                    }
                    }
                    }

                    // Select TX image: Gallery/Folder (native) or Camera, then RX and send image
                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Select an image")
                    tone: "primary"
                    glyph: String.fromCharCode(0xf03e)
                    enabled: !!(appState && appState.connected)
                    onClicked: sstvImagePicker.open()
                    }

                    AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Camera")
                    tone: "primary"
                    glyph: String.fromCharCode(0xf030)
                    enabled: !!(appState && appState.connected)
                    onClicked: page.sstvOpenCamera()
                    }
                    }

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    AppButton {
                    Layout.fillWidth: true
                    text: page.sstvRxActive ? qsTr("Stop RX") : qsTr("Start RX")
                    tone: page.sstvRxActive ? "danger" : "primary"
                    glyph: page.sstvRxActive ? String.fromCharCode(0xf04d) : String.fromCharCode(0xf04b)
                    enabled: !!(appState && appState.connected)
                    onClicked: page.sstvToggleRx()
                    }

                    AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Send image")
                    tone: "primary"
                    glyph: String.fromCharCode(0xf093)
                    enabled: !!(appState && appState.connected)
                    onClicked: page.sstvTransmit()
                    }
                    }

                    // Rotation: ±90° per tap; the rotated image replaces preview and TX image
                    RowLayout {
                    Layout.fillWidth: true
                    visible: page.sstvSelectedUrl !== ""
                    spacing: 8

                    AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Rotate left")
                    tone: "primary"
                    glyph: String.fromCharCode(0xf0e2)
                    enabled: page.sstvSelectedUrl !== "" && !!(appState && appState.connected)
                    onClicked: page.sstvRotate(-90)
                    }

                    AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Rotate right")
                    tone: "primary"
                    glyph: String.fromCharCode(0xf01e)
                    enabled: page.sstvSelectedUrl !== "" && !!(appState && appState.connected)
                    onClicked: page.sstvRotate(90)
                    }
                    }

                    Label {
                    Layout.fillWidth: true
                    visible: page.sstvSelectedUrl !== ""
                    text: (page.sstvRotation === 0)
                    ? qsTr("TX image selected — will be used when sending.")
                    : qsTr("Rotated: %1° — this version will be sent.").arg(page.sstvRotation)
                    font.pixelSize: t.fsCaption
                    color: t.success
                    horizontalAlignment: Text.AlignHCenter
                    }

                    // Link to the FM-Funknetz SSTV reception gallery
                    Rectangle {
                    id: sstvReceptionLink
                    Layout.fillWidth: true
                    implicitHeight: sstvReceptionRow.implicitHeight + 16
                    radius: 10
                    color: sstvReceptionMouse.pressed ? t.surface3 : t.surface2
                    border.color: t.tint(t.accent, 0.45)
                    border.width: 1

                    RowLayout {
                    id: sstvReceptionRow
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    Label {
                    Layout.fillWidth: true
                    text: qsTr("SSTV reception page — click here")
                    font.pixelSize: t.fsSmall
                    font.bold: true
                    color: t.accent
                    wrapMode: Text.WordWrap
                    }

                    Label {
                    text: String.fromCharCode(0xf08e)   // FontAwesome symbol for an external page
                    font.family: "FontAwesome"
                    font.pixelSize: 11
                    color: t.textMuted
                    }
                    }

                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Open the FM-Funknetz SSTV reception page")

                    MouseArea {
                    id: sstvReceptionMouse
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Qt.openUrlExternally("https://dashboard.fm-funknetz.de/sstv.php")
                    }
                    }
                    }
                    }

                // ────
                // APRS: own collapsible box (like the other cards)
                // ────
                CollapsibleSection {
                    id: aprsCard
                    title: qsTr("APRS")
                    // [PC] Starts collapsed as previously via the show button
                    expanded: false

                    content: ColumnLayout {
                    id: aprsCol
                    spacing: 8

                    AprsPanel {
                    id: aprsPanel
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0

                    appRef: page.app

                    // APRS callsign incl. SSID from the APRS login card, fallback: identity
                    ownCall: {
                    var c = String(appState.callsign)
                    var ref = page.droidstarRef
                    if (ref && ref.aprsCall !== undefined) {
                    var v = String(ref.aprsCall).trim()
                    if (v.length > 0)
                    c = v
                    }
                    return c
                    }

                    // Parse coordinates robustly: 44 = comma, 46 = period
                    ownLat: {
                    var la = parseFloat(String(appState.latitude).replace(String.fromCharCode(44), String.fromCharCode(46)))
                    if (isNaN(la))
                    la = 0
                    return la
                    }

                    ownLon: {
                    var lo = parseFloat(String(appState.longitude).replace(String.fromCharCode(44), String.fromCharCode(46)))
                    if (isNaN(lo))
                    lo = 0
                    return lo
                    }
                    }
                    }
                }

                    // ────
                    // RX.TX CONTROLS
                    // ────

                    CollapsibleSection {
                    id: txSection
                    title: qsTr("RX.TX Controls")
                    statusText: (appState && appState.fetchedFirstName !== "")
                    ? (appState.fetchedFirstName + (appState.fetchedCountry !== "" ? " • " + appState.fetchedCountry : ""))
                    : ""
                    statusWhenCollapsedOnly: false

                    content: ColumnLayout {
                    id: txCol
                    spacing: 12

                    property string heldTitle: ""
                    property string heldBadge: ""
                    property bool heldActive: false
                    property string heldDescription: ""
                    property bool showPreampInfo: false

                    function togglePreampInfo() {
                    txCol.showPreampInfo = !txCol.showPreampInfo
                    if (txCol.showPreampInfo) {
                    preampInfoDismissTimer.restart()
                    } else {
                    preampInfoDismissTimer.stop()
                    }
                    }

                    Timer {
                    id: preampInfoDismissTimer
                    interval: 8000
                    repeat: false
                    onTriggered: txCol.showPreampInfo = false
                    }

                    function showHoldGuide(titleText, badgeText, isActive, descText) {
                    txCol.heldTitle = titleText
                    txCol.heldBadge = badgeText
                    txCol.heldActive = isActive
                    txCol.heldDescription = descText
                    txHoldDismissTimer.restart()
                    }

                    Timer {
                    id: txHoldDismissTimer
                    interval: 8000
                    repeat: false
                    onTriggered: txCol.heldDescription = ""
                    }

                    // Audio level meter (hybrid: needle + dBFS + peak hold)
                    Loader {
                    id: meterLoader
                    Layout.fillWidth: true
                    readonly property bool extended: page.app ? !!page.app.extendedMeter : false
                    Layout.preferredHeight: extended ? 120 : 34
                    sourceComponent: extended ? hybridMeterComp : compactMeterComp
                    }
                    Component {
                    id: hybridMeterComp
                    HybridMeter {
                    source: page.droidstarRef
                    txActive: !!(appState && appState.txActive)
                    rxLevelRaw: page.droidstarRef ? page.droidstarRef.outputLevel : 0
                    rxLevelScale: (page.mode === "FMF" || page.mode === "ECHOLINK") ? 2 : 8
                    }
                    }
                    Component {
                    id: compactMeterComp
                    CompactMeter {
                    source: page.droidstarRef
                    txActive: !!(appState && appState.txActive)
                    rxLevelRaw: page.droidstarRef ? page.droidstarRef.outputLevel : 0
                    rxLevelScale: (page.mode === "FMF" || page.mode === "ECHOLINK") ? 2 : 8
                    }
                    }

                    // Mic gain
                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Label { text: "\uf130"; font.family: "FontAwesome"; font.pixelSize: 15; color: t.textMuted; Layout.preferredWidth: 18; horizontalAlignment: Text.AlignHCenter }
                    Slider {
                    id: micSlider
                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    from: 0.0
                    to: 1.0
                    stepSize: 0.01
                    value: appState ? appState.micGain : 0.5
                    enabled: !(appState && appState.connecting)
                    Accessible.name: qsTr("Microphone gain")
                    onMoved: if (page.app) page.app.setMicGain(value)
                    onValueChanged: if (pressed && page.app) page.app.setMicGain(value)
                    }
                    Label {
                    text: Math.round(micSlider.value * 100) + "%"
                    font.pixelSize: t.fsSmall
                    color: t.text
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 46
                    }
                    }

                    // Speaker volume
                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Label { text: "\uf028"; font.family: "FontAwesome"; font.pixelSize: 15; color: t.textMuted; Layout.preferredWidth: 18; horizontalAlignment: Text.AlignHCenter }
                    Slider {
                    id: spkSlider
                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    from: 0.0
                    to: 1.0
                    stepSize: 0.01
                    value: appState ? appState.spkVolume : 1.0
                    Accessible.name: qsTr("Speaker volume")
                    onMoved: if (page.app) page.app.setSpkVolume(value)
                    onValueChanged: if (pressed && page.app) page.app.setSpkVolume(value)
                    }
                    Label {
                    text: Math.round(spkSlider.value * 100) + "%"
                    font.pixelSize: t.fsSmall
                    color: t.text
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 46
                    }
                    }

                    // Speaker Clean Pre-Amp (0 dB to +24 dB pure linear boost after processing & STT)
                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Item {
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 36
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Speaker pre-amp boost info")
                    Accessible.onPressAction: txCol.togglePreampInfo()

                    Label {
                    anchors.centerIn: parent
                    text: "\uf0e7"
                    font.family: "FontAwesome"
                    font.pixelSize: 15
                    color: (preampSlider.value > 0) ? t.accent : t.textMuted
                    scale: preampIconMouse.pressed ? 0.9 : 1.0
                    Behavior on scale { NumberAnimation { duration: t.durFast } }
                    }

                    MouseArea {
                    id: preampIconMouse
                    anchors.fill: parent
                    anchors.margins: -8
                    cursorShape: Qt.PointingHandCursor
                    onClicked: txCol.togglePreampInfo()
                    }
                    }
                    Slider {
                    id: preampSlider
                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    from: 0
                    to: 24
                    stepSize: 1
                    value: appState ? appState.spkPreampDb : 6
                    Accessible.name: qsTr("Speaker clean pre-amp boost in decibels")
                    onMoved: if (page.app) page.app.setSpkPreampDb(value)
                    onValueChanged: if (pressed && page.app) page.app.setSpkPreampDb(value)
                    }
                    Item {
                    Layout.preferredWidth: 46
                    Layout.preferredHeight: 36
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Speaker pre-amp boost value and info")
                    Accessible.onPressAction: txCol.togglePreampInfo()

                    Label {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: (Math.round(preampSlider.value) > 0 ? "+" : "") + Math.round(preampSlider.value) + " dB"
                    font.pixelSize: t.fsSmall
                    font.bold: preampSlider.value > 0
                    color: (preampSlider.value > 0) ? t.accent : t.textMuted
                    horizontalAlignment: Text.AlignRight
                    opacity: preampValueMouse.pressed ? 0.7 : 1.0
                    }

                    MouseArea {
                    id: preampValueMouse
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: txCol.togglePreampInfo()
                    }
                    }
                    }

                    // Inline description card shown when tapping the thunderbolt icon or dB value
                    Rectangle {
                    Layout.fillWidth: true
                    visible: txCol.showPreampInfo
                    implicitHeight: preampGuideRow.implicitHeight + 16
                    radius: 10
                    color: t.tint(t.accent, 0.12)
                    border.color: t.tint(t.accent, 0.5)
                    border.width: 1

                    RowLayout {
                    id: preampGuideRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 8
                    spacing: 8

                    Label {
                    text: "\uf0e7"
                    font.family: "FontAwesome"
                    font.pixelSize: 14
                    color: t.accent
                    Layout.alignment: Qt.AlignTop
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 3

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Label {
                    text: qsTr("Speaker Pre-Amp Boost")
                    font.pixelSize: t.fsSmall
                    font.bold: true
                    color: t.text
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    }
                    Rectangle {
                    radius: 4
                    implicitHeight: 16
                    implicitWidth: preampStateLbl.implicitWidth + 8
                    color: (Math.round(preampSlider.value) > 0) ? t.tint(t.accent, 0.2) : t.surface3
                    Label {
                    id: preampStateLbl
                    anchors.centerIn: parent
                    text: (Math.round(preampSlider.value) > 0 ? "+" : "") + Math.round(preampSlider.value) + " dB"
                    font.pixelSize: t.fsCaption - 1
                    font.bold: true
                    color: (Math.round(preampSlider.value) > 0) ? t.accent : t.textMuted
                    }
                    }
                    }

                    Label {
                    Layout.fillWidth: true
                    text: qsTr("Speaker Pre-Amp adds up to 24 dB of clean volume boost to received audio so you can hear stations clearly in noisy places or on quiet speakers. Set it to 0 dB for normal volume, or raise it when you need extra loudness.")
                    font.pixelSize: t.fsCaption
                    color: t.text
                    wrapMode: Text.WordWrap
                    }
                    }

                    ToolButton {
                    implicitWidth: 22
                    implicitHeight: 22
                    padding: 0
                    text: "\uf00d"
                    font.family: "FontAwesome"
                    font.pixelSize: 10
                    Accessible.name: qsTr("Dismiss description")
                    onClicked: txCol.showPreampInfo = false
                    }
                    }
                    }

                    TxButton {
                    Layout.fillWidth: true
                    app: page.app
                    appState: page.appState
                    }

                    Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: (appState && appState.toggleTx) ? qsTr("Tap to toggle TX") : qsTr("Hold to transmit (PTT)")
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    }

                    // ────
                    // EXPANDABLE DRAWER: AUDIO QUALITY & LIVE TRANSCRIPTION
                    // ────
                    Rectangle {
                    id: audioClarityDrawer
                    property bool expanded: false
                    readonly property string summaryBadge: {
                    var tags = []
                    if (appState) {
                    if (appState.rxClean) tags.push(qsTr("RX Clarity"))
                    if (appState.noiseReductionMode === 2) tags.push(qsTr("AI Denoise"))
                    else if (appState.noiseReductionMode === 1) tags.push(qsTr("Natural NR"))
                    if (appState.hdUpscale) tags.push(qsTr("HD Voice"))
                    if (appState.txEnhance) tags.push(qsTr("Mic Leveler"))
                    if (appState.transcriptionEnabled) tags.push(qsTr("Captions On"))
                    }
                    return tags.length > 0 ? tags.join(" · ") : qsTr("Standard")
                    }

                    Layout.fillWidth: true
                    implicitHeight: clarityHeader.height + clarityBody.height
                    radius: 12
                    clip: true
                    color: t.surface
                    border.color: audioClarityDrawer.expanded ? t.tint(t.accent, 0.55) : t.stroke
                    border.width: 1
                    Behavior on border.color { ColorAnimation { duration: t.durFast } }

                    Column {
                    anchors.fill: parent
                    spacing: 0

                    Rectangle {
                    id: clarityHeader
                    width: parent.width
                    height: 44
                    color: clarityHeaderMouse.pressed ? Qt.rgba(1, 1, 1, 0.06)
                    : (clarityHeaderMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.03) : "transparent")

                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Audio Quality and Live Transcription")
                    Accessible.onPressAction: audioClarityDrawer.expanded = !audioClarityDrawer.expanded

                    RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8

                    Label {
                    text: "\uf001"
                    font.family: "FontAwesome"
                    font.pixelSize: 13
                    color: t.accent
                    }

                    Label {
                    text: qsTr("Audio Clarity & Live Transcription")
                    font.pixelSize: t.fsSmall + 1
                    font.bold: true
                    color: t.text
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    Layout.minimumWidth: 60
                    }

                    Rectangle {
                    visible: clarityHeader.width >= 300
                    radius: 11
                    Layout.preferredHeight: 22
                    Layout.maximumWidth: Math.max(96, clarityHeader.width * 0.42)
                    Layout.preferredWidth: Math.min(claritySummaryLabel.implicitWidth + 16, Layout.maximumWidth)
                    color: (appState && (appState.rxClean || appState.noiseReductionMode > 0 || appState.hdUpscale || appState.txEnhance || appState.transcriptionEnabled))
                    ? t.tint(t.accent, 0.14) : t.surface2
                    border.color: (appState && (appState.rxClean || appState.noiseReductionMode > 0 || appState.hdUpscale || appState.txEnhance || appState.transcriptionEnabled))
                    ? t.tint(t.accent, 0.45) : t.stroke
                    border.width: 1

                    Label {
                    id: claritySummaryLabel
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: audioClarityDrawer.summaryBadge
                    font.pixelSize: t.fsCaption
                    font.bold: true
                    color: (appState && (appState.rxClean || appState.noiseReductionMode > 0 || appState.hdUpscale || appState.txEnhance || appState.transcriptionEnabled))
                    ? t.accent : t.textMuted
                    elide: Text.ElideRight
                    }
                    }

                    Label {
                    text: "\uf078"
                    font.family: "FontAwesome"
                    font.pixelSize: 11
                    color: t.textMuted
                    rotation: audioClarityDrawer.expanded ? 180 : 0
                    Behavior on rotation { NumberAnimation { duration: t.durMed; easing.type: Easing.OutCubic } }
                    }
                    }

                    MouseArea {
                    id: clarityHeaderMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: audioClarityDrawer.expanded = !audioClarityDrawer.expanded
                    }
                    }

                    Item {
                    id: clarityBody
                    width: parent.width
                    height: audioClarityDrawer.expanded ? (clarityCol.implicitHeight + 16) : 0
                    clip: true
                    opacity: audioClarityDrawer.expanded ? 1 : 0
                    visible: height > 0
                    Behavior on height { NumberAnimation { duration: t.durMed; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: t.durFast } }

                    ColumnLayout {
                    id: clarityCol
                    x: 10
                    y: 4
                    width: Math.max(0, parent.width - 20)
                    spacing: 8

                    property int cols: 2
                    function updateCols() {
                    var c = width >= 620 ? 4 : (width >= 290 ? 2 : 1)
                    if (c !== cols) cols = c
                    }
                    onWidthChanged: Qt.callLater(updateCols)

                    property string heldTitle: ""
                    property string heldBadge: ""
                    property bool heldActive: false
                    property string heldDescription: ""

                    function showHoldGuide(titleText, badgeText, isActive, descText) {
                    clarityCol.heldTitle = titleText
                    clarityCol.heldBadge = badgeText
                    clarityCol.heldActive = isActive
                    clarityCol.heldDescription = descText
                    audioClarityDrawer.expanded = true
                    clarityHoldDismissTimer.restart()
                    }

                    Timer {
                    id: clarityHoldDismissTimer
                    interval: 8000
                    repeat: false
                    onTriggered: clarityCol.heldDescription = ""
                    }

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Label {
                    text: "\uf05a"
                    font.family: "FontAwesome"
                    font.pixelSize: 11
                    color: t.textMuted
                    }
                    Label {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    text: qsTr("Tap any card to switch on or off. Hold any card to see what it does.")
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }
                    }

                    GridLayout {
                    Layout.fillWidth: true
                    columns: clarityCol.cols
                    columnSpacing: 8
                    rowSpacing: 8

                    Repeater {
                    model: [
                    {
                    key: "rx",
                    title: qsTr("RX Clarity & NR"),
                    badge: qsTr("RX"),
                    icon: "\uf028",
                    subtitle: qsTr("Light RX de-hiss & clarity"),
                    checked: !!(appState && appState.rxClean),
                    desc: qsTr("RX Clarity and NR applies zero latency light noise reduction, dynamic vocoder de-hissing, and gentle vocal clarity enhancement to incoming received audio without altering your transmit settings or live transcription.")
                    },
                    {
                    key: "nr",
                    title: qsTr("TX Noise Reduction"),
                    badge: (appState && appState.noiseReductionMode === 2) ? qsTr("AI")
                    : ((appState && appState.noiseReductionMode === 1) ? qsTr("NAT") : qsTr("NR")),
                    icon: "\uf0b0",
                    subtitle: (appState && appState.noiseReductionMode === 2)
                    ? qsTr("AI mic denoiser and gate")
                    : ((appState && appState.noiseReductionMode === 1)
                    ? qsTr("Natural mic noise gate")
                    : qsTr("Suppress TX background noise")),
                    checked: !!(appState && appState.noiseReductionMode > 0),
                    desc: qsTr("TX Noise Reduction removes background room noise, fan hum, and mic hiss from your outgoing transmit audio in real time.")
                    },
                    {
                    key: "hd",
                    title: qsTr("TX HD Voice"),
                    badge: qsTr("HD"),
                    icon: "\uf001",
                    subtitle: qsTr("Transmit vocal clarity"),
                    checked: !!(appState && appState.hdUpscale),
                    desc: qsTr("TX HD Voice shapes your outgoing microphone audio for clear vocal presence and removes close talk muddiness before encoding.")
                    },
                    {
                    key: "tx",
                    title: qsTr("Mic Leveler"),
                    badge: qsTr("MIC"),
                    icon: "\uf130",
                    subtitle: qsTr("Steady TX voice & gate"),
                    checked: !!(appState && appState.txEnhance),
                    desc: qsTr("Mic Leveler gates background silence between words and keeps your outgoing transmit voice volume steady before it is sent over the air.")
                    },
                    {
                    key: "cc",
                    title: qsTr("Live Transcription"),
                    badge: qsTr("CC"),
                    icon: "\uf20a",
                    subtitle: qsTr("Real time speech to text"),
                    checked: !!(appState && appState.transcriptionEnabled),
                    desc: qsTr("Live Transcription converts incoming radio speech into readable text on your screen in real time using on device speech recognition. You can choose Apple Neural, Whisper, or Parakeet in Settings.")
                    }
                    ]

                    delegate: Rectangle {
                    id: clarityCard
                    required property int index
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.columnSpan: (index === 4 && clarityCol.cols === 2) ? 2 : 1
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 100
                    implicitHeight: clarityCardCol.implicitHeight + 18
                    radius: 10
                    color: modelData.checked ? t.tint(t.accent, 0.16)
                    : (clarityCardMouse.pressed ? t.surface3 : t.surface2)
                    border.color: modelData.checked ? t.accent : t.stroke
                    border.width: 1
                    scale: clarityCardMouse.pressed ? 0.98 : 1.0
                    Behavior on color { ColorAnimation { duration: t.durFast } }
                    Behavior on border.color { ColorAnimation { duration: t.durFast } }
                    Behavior on scale { NumberAnimation { duration: t.durFast; easing.type: Easing.OutCubic } }

                    Accessible.role: Accessible.CheckBox
                    Accessible.name: modelData.title + ". " + modelData.subtitle
                    Accessible.description: modelData.desc
                    Accessible.checkable: true
                    Accessible.checked: modelData.checked

                    function triggerToggle() {
                    if (!page.app || !page.appState) return
                    if (modelData.key === "rx") {
                    page.app.setRxClean(!page.appState.rxClean)
                    } else if (modelData.key === "nr") {
                    // Cycle Off (0) -> Natural (1) -> Neural AI (2) -> Off (0)
                    var nextNr = (page.appState.noiseReductionMode + 1) % 3
                    page.app.setNoiseReductionMode(nextNr)
                    } else if (modelData.key === "hd") {
                    page.app.setHdUpscale(!page.appState.hdUpscale)
                    } else if (modelData.key === "tx") {
                    page.app.setTxEnhance(!page.appState.txEnhance)
                    } else if (modelData.key === "cc") {
                    page.app.setTranscriptionEnabled(!page.appState.transcriptionEnabled)
                    }
                    }

                    function triggerHoldInfo() {
                    clarityCol.showHoldGuide(modelData.title, modelData.badge, modelData.checked, modelData.desc)
                    }

                    ColumnLayout {
                    id: clarityCardCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 9
                    spacing: 4

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                    radius: 5
                    implicitHeight: 18
                    implicitWidth: clarityBadgeRow.implicitWidth + 10
                    color: clarityCard.modelData.checked ? t.tint(t.accent, 0.25) : t.surface3
                    border.color: clarityCard.modelData.checked ? t.tint(t.accent, 0.6) : t.stroke
                    border.width: 1

                    Row {
                    id: clarityBadgeRow
                    anchors.centerIn: parent
                    spacing: 4
                    Label {
                    text: clarityCard.modelData.icon
                    font.family: "FontAwesome"
                    font.pixelSize: 10
                    color: clarityCard.modelData.checked ? t.accent : t.textMuted
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                    text: clarityCard.modelData.badge
                    font.pixelSize: t.fsCaption - 1
                    font.bold: true
                    color: clarityCard.modelData.checked ? t.text : t.textMuted
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    }
                    }

                    Item { Layout.fillWidth: true }

                    Label {
                    text: clarityCard.modelData.checked ? qsTr("ON") : qsTr("OFF")
                    font.pixelSize: t.fsCaption - 1
                    font.bold: true
                    color: clarityCard.modelData.checked ? t.success : t.textMuted
                    }

                    Rectangle {
                    width: 20
                    height: 20
                    radius: 10
                    color: infoTapClarity.pressed ? t.surface3 : "transparent"
                    Label {
                    anchors.centerIn: parent
                    text: "\uf05a"
                    font.family: "FontAwesome"
                    font.pixelSize: 11
                    color: t.textMuted
                    }
                    MouseArea {
                    id: infoTapClarity
                    anchors.fill: parent
                    anchors.margins: -4
                    z: 2
                    cursorShape: Qt.PointingHandCursor
                    onClicked: clarityCard.triggerHoldInfo()
                    }
                    }
                    }

                    Label {
                    Layout.fillWidth: true
                    text: clarityCard.modelData.title
                    font.pixelSize: t.fsSmall + 1
                    font.bold: true
                    color: t.text
                    elide: Text.ElideRight
                    }

                    Label {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    text: clarityCard.modelData.subtitle
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    }
                    }

                    MouseArea {
                    id: clarityCardMouse
                    anchors.fill: parent
                    hoverEnabled: Qt.platform.os !== "ios" && Qt.platform.os !== "android"
                    pressAndHoldInterval: 360
                    cursorShape: Qt.PointingHandCursor
                    onClicked: clarityCard.triggerToggle()
                    onPressAndHold: clarityCard.triggerHoldInfo()
                    }

                    ToolTip {
                    visible: clarityCardMouse.hoverEnabled && clarityCardMouse.containsMouse && !clarityCardMouse.pressed
                    delay: 500
                    timeout: 5000
                    text: clarityCard.modelData.desc
                    }
                    }
                    }
                    }

                    // Noise Reduction mode selector (Off / Natural / Neural AI) always accessible in drawer
                    ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Label {
                    text: qsTr("TX Noise Reduction Mode")
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    }
                    SegmentedControl {
                    options: [
                    { label: qsTr("Off"), value: 0 },
                    { label: qsTr("Natural"), value: 1 },
                    { label: qsTr("Neural AI"), value: 2 }
                    ]
                    currentValue: appState ? appState.noiseReductionMode : 2
                    onSelected: function(value) { if (page.app) page.app.setNoiseReductionMode(value) }
                    }
                    }

                    // Live Transcription engine & language summary bar when Live Captions is enabled
                    Rectangle {
                    Layout.fillWidth: true
                    visible: !!(appState && appState.transcriptionEnabled)
                    implicitHeight: ccConfigRow.implicitHeight + 14
                    radius: 10
                    color: t.surface2
                    border.color: t.stroke
                    border.width: 1

                    RowLayout {
                    id: ccConfigRow
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Label {
                    text: "\uf20a"
                    font.family: "FontAwesome"
                    font.pixelSize: 12
                    color: t.accent
                    }

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: {
                    var lang = appState && appState.transcriptionLanguage
                    ? String(appState.transcriptionLanguage).toUpperCase()
                    : qsTr("AUTO")
                    var eng = appState ? (appState.transcriptionEngine || "apple") : "apple"
                    var engName = (eng === "parakeet")
                    ? qsTr("Parakeet v3")
                    : ((eng === "apple" && appState && appState.transcriptionAppleSupported)
                    ? qsTr("Apple Neural")
                    : qsTr("Whisper AI"))
                    return qsTr("Captions Engine: %1 (%2)").arg(engName).arg(lang)
                    }
                    font.pixelSize: t.fsCaption
                    color: t.text
                    elide: Text.ElideRight
                    }

                    Rectangle {
                    radius: 6
                    implicitHeight: 22
                    implicitWidth: ccSettingsLbl.implicitWidth + 12
                    color: t.surface3
                    border.color: t.stroke
                    border.width: 1

                    Accessible.role: Accessible.Button
                    Accessible.name: ccSettingsLbl.text

                    Label {
                    id: ccSettingsLbl
                    anchors.centerIn: parent
                    text: qsTr("Configure")
                    font.pixelSize: t.fsCaption - 1
                    font.bold: true
                    color: t.accent
                    }

                    // Visual pill stays compact; the hit area meets the 28pt minimum
                    MouseArea {
                    anchors.fill: parent
                    anchors.margins: -7
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (page.app) page.app.navigate("settings")
                    }
                    }
                    }
                    }

                    // On-hold natural English description banner for Audio & Live Transcription
                    Rectangle {
                    Layout.fillWidth: true
                    visible: clarityCol.heldDescription !== ""
                    implicitHeight: clarityGuideRow.implicitHeight + 16
                    radius: 10
                    color: t.tint(t.accent, 0.12)
                    border.color: t.tint(t.accent, 0.5)
                    border.width: 1

                    RowLayout {
                    id: clarityGuideRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 8
                    spacing: 8

                    Label {
                    text: "\uf05a"
                    font.family: "FontAwesome"
                    font.pixelSize: 14
                    color: t.accent
                    Layout.alignment: Qt.AlignTop
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 3

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Label {
                    text: clarityCol.heldTitle + " (" + clarityCol.heldBadge + ")"
                    font.pixelSize: t.fsSmall
                    font.bold: true
                    color: t.text
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    }
                    Rectangle {
                    radius: 4
                    implicitHeight: 16
                    implicitWidth: clarityStateLbl.implicitWidth + 8
                    color: clarityCol.heldActive ? t.tint(t.success, 0.2) : t.surface3
                    Label {
                    id: clarityStateLbl
                    anchors.centerIn: parent
                    text: clarityCol.heldActive ? qsTr("Enabled") : qsTr("Disabled")
                    font.pixelSize: t.fsCaption - 1
                    font.bold: true
                    color: clarityCol.heldActive ? t.success : t.textMuted
                    }
                    }
                    }

                    Label {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    text: clarityCol.heldDescription
                    font.pixelSize: t.fsCaption
                    color: t.text
                    wrapMode: Text.WordWrap
                    }
                    }

                    ToolButton {
                    implicitWidth: 22
                    implicitHeight: 22
                    padding: 0
                    text: "\uf00d"
                    font.family: "FontAwesome"
                    font.pixelSize: 10
                    Accessible.name: qsTr("Dismiss description")
                    onClicked: clarityCol.heldDescription = ""
                    }
                    }
                    }
                    }
                    }
                    }
                    }
                }
            }
                    }

            ColumnLayout {
                id: rightCol
                visible: page.wide
                Layout.fillWidth: true
                Layout.preferredWidth: 100
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignTop
                spacing: 12
            }

            // ────
            // LIVE ACTIVITY (moves to its own column on wide screens)
            // ────
                    CollapsibleSection {
                    id: liveSection
                    title: qsTr("Live Activity")
                    content: ColumnLayout {
                    spacing: 10

                    // Status badge
                    Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.max(36, statusLabel.implicitHeight + 16)
                    radius: 10
                    color: (appState && appState.connected) ? t.tint(t.success, 0.12) : t.tint(t.danger, 0.08)
                    border.color: (appState && appState.connected) ? t.tint(t.success, 0.7) : t.stroke
                    border.width: 1

                    RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Label {
                    visible: !!(appState && appState.connected && appState.odtpActive)
                    text: "\uf0e7"
                    font.family: "FontAwesome"
                    font.pixelSize: 11
                    color: t.success
                    }
                    Label {
                    id: statusLabel
                    Layout.fillWidth: true
                    text: {
                    if (!appState) return qsTr("Disconnected")
                    if (appState.netstatus !== "") return appState.netstatus
                    return appState.connected ? qsTr("Connected") : qsTr("Disconnected")
                    }
                    font.pixelSize: t.fsSmall
                    color: t.text
                    wrapMode: Text.WordWrap
                    }
                    }
                    }

                    // SMS standby started from Messages: voice is quiet until a TG is linked again
                    Rectangle {
                    Layout.fillWidth: true
                    visible: !!(page.app && page.app.smsStandbyActive && appState &&
                    appState.connected && appState.privateCall)
                    implicitHeight: standbyRow.implicitHeight + 16
                    radius: 10
                    color: t.tint(t.accent, 0.10)
                    border.color: t.tint(t.accent, 0.45)
                    border.width: 1

                    RowLayout {
                    id: standbyRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 10
                    anchors.rightMargin: 6
                    spacing: 8
                    Label { text: "\uf0e0"; font.family: "FontAwesome"; color: t.accent }
                    Label {
                    Layout.fillWidth: true
                    text: qsTr("SMS standby: no voice talkgroup linked.")
                    font.pixelSize: t.fsSmall
                    color: t.text
                    wrapMode: Text.WordWrap
                    }
                    AppButton {
                    implicitHeight: 32
                    leftPadding: 10
                    rightPadding: 10
                    font.pixelSize: t.fsSmall
                    glyph: "\uf028"
                    text: (page.app && page.app.smsStandbyRestoreTg !== "")
                    ? qsTr("Link TG %1").arg(page.app.smsStandbyRestoreTg) : qsTr("Pick TG")
                    onClicked: {
                    if (!page.app) return
                    if (page.app.smsStandbyRestoreTg !== "") page.app.leaveSmsStandby("")
                    else recentTgSheet.openSheet()
                    }
                    }
                    }
                    }

                    // ────
                    // HOME PAGE FAVOURITE TG SCANNER & QUICK-SWITCH BAR
                    // ────
                    Rectangle {
                    id: homeFavScannerCard
                    Layout.fillWidth: true
                    visible: page.mode === "DMR"
                    radius: 12
                    clip: true
                    color: (appState && appState.favScanActive) ? t.tint(t.success, 0.10) : t.surface
                    border.color: (appState && appState.favScanActive) ? t.tint(t.success, 0.65) : t.stroke
                    border.width: 1
                    implicitHeight: homeFavCol.implicitHeight + 16

                    ColumnLayout {
                    id: homeFavCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 8
                    spacing: 6
                    // Header buttons drop their text labels so the title keeps its room
                    readonly property bool narrow: width < 330

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Label {
                    text: "\uf005"
                    font.family: "FontAwesome"
                    font.pixelSize: 12
                    color: t.warning
                    }

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: {
                    if (appState && appState.favScanActive) {
                    return qsTr("Scanning Favourites") +
                    ((appState.hoselineActiveFavCount > 0) ? (" • " + appState.hoselineActiveFavCount + " " + qsTr("Live")) : "")
                    }
                    if (appState && appState.hoselineActiveFavCount > 0) {
                    return qsTr("Favourites • %1 On Air").arg(appState.hoselineActiveFavCount)
                    }
                    return qsTr("Favourite TGs & Scanner")
                    }
                    font.pixelSize: t.fsCaption
                    font.bold: true
                    color: (appState && appState.favScanActive) ? t.success : t.text
                    elide: Text.ElideRight
                    }

                    // 1-tap Scan Favourites toggle pill
                    Rectangle {
                    id: homeFavScanBtn
                    readonly property bool scanning: !!(appState && appState.favScanActive)
                    radius: 8
                    implicitHeight: 30
                    implicitWidth: Math.max(30, homeFavScanRow.implicitWidth + 14)
                    Layout.preferredWidth: implicitWidth
                    color: scanning ? t.tint(t.success, 0.24) : t.surface2
                    border.color: scanning ? t.success : t.stroke
                    border.width: 1

                    Row {
                    id: homeFavScanRow
                    anchors.centerIn: parent
                    spacing: 4
                    Label {
                    text: homeFavScanBtn.scanning ? "\uf04c" : "\uf04b"
                    font.family: "FontAwesome"
                    font.pixelSize: 10
                    color: homeFavScanBtn.scanning ? t.success : t.accent
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                    visible: !homeFavCol.narrow
                    text: homeFavScanBtn.scanning ? qsTr("Scanning") : qsTr("Scan Favs")
                    font.pixelSize: t.fsCaption
                    font.bold: true
                    color: t.text
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    }

                    MouseArea {
                    anchors.fill: parent
                    anchors.margins: -5
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (page.app && page.appState) page.app.setFavScanActive(!page.appState.favScanActive)
                    }
                    }

                    // Next Active Fav skip button
                    Rectangle {
                    visible: !!(appState && (appState.favScanActive || appState.hoselineActiveFavCount > 0))
                    radius: 8
                    implicitHeight: 30
                    implicitWidth: 30
                    Layout.preferredWidth: 30
                    color: t.surface2
                    border.color: t.stroke
                    border.width: 1

                    Label {
                    anchors.centerIn: parent
                    text: "\uf051"
                    font.family: "FontAwesome"
                    font.pixelSize: 10
                    color: t.accent
                    }

                    MouseArea {
                    anchors.fill: parent
                    anchors.margins: -5
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (page.app) page.app.scanHopNext(true)
                    }
                    }

                    // Open Hoseline Scan page button
                    Rectangle {
                    radius: 8
                    implicitHeight: 30
                    implicitWidth: Math.max(30, openScanRow.implicitWidth + 14)
                    Layout.preferredWidth: implicitWidth
                    color: t.tint(t.accent, 0.14)
                    border.color: t.tint(t.accent, 0.45)
                    border.width: 1

                    Row {
                    id: openScanRow
                    anchors.centerIn: parent
                    spacing: 4
                    Label {
                    text: "\uf002"
                    font.family: "FontAwesome"
                    font.pixelSize: 10
                    color: t.accent
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                    visible: !homeFavCol.narrow
                    text: qsTr("Scan")
                    font.pixelSize: t.fsCaption
                    font.bold: true
                    color: t.accent
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    }

                    MouseArea {
                    anchors.fill: parent
                    anchors.margins: -5
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (page.app) page.app.navigate("scan")
                    }
                    }
                    }

                    // Horizontal Quick-Switch Strip of Favourite TGs (Live ON-AIR sorted to front!)
                    Flickable {
                    id: homeFavStrip
                    Layout.fillWidth: true
                    visible: !!(appState && appState.hoselineFavCalls && appState.hoselineFavCalls.length > 0)
                    implicitHeight: 34
                    contentWidth: homeFavRow.implicitWidth
                    contentHeight: 34
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Row {
                    id: homeFavRow
                    height: 34
                    spacing: 6

                    Repeater {
                    model: appState ? (appState.hoselineFavCalls || []) : []
                    delegate: Rectangle {
                    id: homeFavPill
                    required property var modelData
                    readonly property bool isLive: !!modelData.isLive
                    readonly property bool isTuned: !!(appState && String(appState.dmrtgid) === String(modelData.tgid))

                    height: 32
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(220, pillInner.implicitWidth + 18)
                    radius: 9
                    clip: true
                    color: isLive ? t.tint(t.success, 0.22)
                    : (isTuned ? t.tint(t.accent, 0.22) : t.surface2)
                    border.color: isLive ? t.success
                    : (isTuned ? t.accent : t.stroke)
                    border.width: 1

                    Row {
                    id: pillInner
                    anchors.centerIn: parent
                    spacing: 5

                    Rectangle {
                    visible: homeFavPill.isLive
                    width: 6
                    height: 6
                    radius: 3
                    color: t.success
                    anchors.verticalCenter: parent.verticalCenter
                    }

                    Label {
                    text: {
                    var tgStr = "TG " + homeFavPill.modelData.tgid
                    if (homeFavPill.isLive && homeFavPill.modelData.sourceCall) {
                    return tgStr + " · " + homeFavPill.modelData.sourceCall
                    }
                    if (homeFavPill.modelData.tgName) {
                    return tgStr + " · " + homeFavPill.modelData.tgName
                    }
                    return tgStr
                    }
                    font.pixelSize: t.fsCaption
                    font.bold: homeFavPill.isLive || homeFavPill.isTuned
                    color: homeFavPill.isLive ? t.text : (homeFavPill.isTuned ? t.accent : t.textMuted)
                    elide: Text.ElideRight
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    }

                    MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                    if (page.app) {
                    page.app.quickSwitchToTalkgroup(String(homeFavPill.modelData.tgid), false)
                    }
                    }
                    }
                    }
                    }
                    }
                    }

                    // Hint when no Favourite TGs are pinned yet
                    Label {
                    Layout.fillWidth: true
                    visible: !(appState && appState.hoselineFavCalls && appState.hoselineFavCalls.length > 0)
                    text: qsTr("Star any Talkgroup in Recent TGs or Scan to quick-switch and scan active favourites here.")
                    font.pixelSize: t.fsCaption - 1
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }
                    }
                    }

                    // Current talker hero card
                    Rectangle {
                    Layout.fillWidth: true
                    visible: !!(appState && (appState.data1 !== "" || appState.fetchedFirstName !== ""))
                    implicitHeight: heroCol.implicitHeight + 20
                    radius: 12
                    color: (appState && appState.txActive) ? t.tint(t.danger, 0.12) : t.tint(t.accent, 0.1)
                    border.color: (appState && appState.txActive) ? t.danger : t.accent
                    border.width: 1

                    ColumnLayout {
                    id: heroCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 2
                    RowLayout {
                    Layout.fillWidth: true
                    Label {
                    Layout.fillWidth: true
                    text: appState ? appState.data1 : ""
                    font.pixelSize: 22
                    font.bold: true
                    color: t.text
                    elide: Text.ElideRight
                    }
                    // Instant message the station that is talking right now
                    Rectangle {
                    id: rxMessagePill
                    readonly property int rxId: parseInt(appState ? (appState.data2 || "0") : "0") || 0
                    readonly property int unread: page.unreadFrom(rxId)
                    visible: !!(appState && appState.mode === "DMR" && !appState.txActive &&
                    rxId > 0 && rxId !== parseInt(appState.dmrid || "0"))
                    Layout.alignment: Qt.AlignVCenter
                    implicitHeight: 34
                    implicitWidth: rxMsgRow.implicitWidth + 22
                    radius: 17
                    color: rxMsgMouse.pressed ? Qt.darker(t.accentStrong, 1.15) : t.accentStrong
                    border.color: t.tint(t.accent, 0.9)
                    border.width: 1
                    scale: rxMsgMouse.pressed ? 0.95 : 1
                    Behavior on scale { NumberAnimation { duration: t.durFast } }
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Send DMR message to %1").arg(appState ? appState.data1 : "")

                    // Soft ripple while the station is on air
                    Rectangle {
                    anchors.centerIn: parent
                    width: parent.width
                    height: parent.height
                    radius: parent.radius
                    color: "transparent"
                    border.color: t.accent
                    border.width: 2
                    SequentialAnimation on opacity {
                    running: rxMessagePill.visible && Qt.application.state === Qt.ApplicationActive
                    loops: Animation.Infinite
                    NumberAnimation { from: 0.6; to: 0; duration: 1400; easing.type: Easing.OutCubic }
                    PauseAnimation { duration: 400 }
                    }
                    SequentialAnimation on scale {
                    running: rxMessagePill.visible && Qt.application.state === Qt.ApplicationActive
                    loops: Animation.Infinite
                    NumberAnimation { from: 1.0; to: 1.25; duration: 1400; easing.type: Easing.OutCubic }
                    PauseAnimation { duration: 400 }
                    }
                    }

                    Row {
                    id: rxMsgRow
                    anchors.centerIn: parent
                    spacing: 6
                    Label {
                    text: "\uf0e0"
                    font.family: "FontAwesome"
                    font.pixelSize: 13
                    color: "white"
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                    visible: heroCol.width >= 300
                    text: qsTr("Message")
                    font.pixelSize: t.fsSmall
                    font.bold: true
                    color: "white"
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    Rectangle {
                    visible: rxMessagePill.unread > 0
                    width: Math.max(16, rxUnreadLbl.implicitWidth + 8)
                    height: 16
                    radius: 8
                    color: t.danger
                    anchors.verticalCenter: parent.verticalCenter
                    Label {
                    id: rxUnreadLbl
                    anchors.centerIn: parent
                    text: rxMessagePill.unread
                    font.pixelSize: 9
                    font.bold: true
                    color: "white"
                    }
                    }
                    }

                    MouseArea {
                    id: rxMsgMouse
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (page.app)
                    page.app.openMessageTo(rxMessagePill.rxId, appState.data1, false)
                    }
                    }
                    }
                    Label {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: appState ? (appState.fetchedFirstName + (appState.fetchedCountry !== "" ? " • " + appState.fetchedCountry : "")) : ""
                    font.pixelSize: t.fsBody
                    color: t.text
                    opacity: 0.85
                    elide: Text.ElideRight
                    }
                    }
                    }

                    // Wavelog: log the current/last heard callsign to the logbook
                    // + callsign links (QRZ.com, HamQTH, own) in the same row
                    RowLayout {
                    Layout.fillWidth: true
                    // Do NOT bind to child.visible (circular dependency: invisible
                    // row -> children report visible=false -> row stays gone)
                    visible: wavelogRowBtn.shouldShow || lookupLinks.shouldShow
                    spacing: 8

                    WavelogLogButton {
                    id: wavelogRowBtn
                    Layout.fillWidth: true
                    appState: page.appState
                    app: page.app
                    }
                    CallsignLookupLinks {
                    id: lookupLinks
                    Layout.fillWidth: !wavelogRowBtn.shouldShow
                    Layout.alignment: Qt.AlignVCenter
                    showLabel: !wavelogRowBtn.shouldShow
                    appState: page.appState
                    app: page.app
                    }
                    }

                    // ────
                    // LIVE TRANSCRIPTION (Adaptive 2-3 line turn box + 1-tap toggle)
                    // ────
                    Rectangle {
                    id: captionCard
                    visible: page.app ? page.app.captionsOnHome : false   // ← add this line
                    Layout.fillWidth: true
                    radius: 12
                    clip: true
                    color: (appState && appState.transcriptionEnabled) ? t.tint(t.accent, 0.08) : t.surface
                    border.color: (appState && appState.transcriptionEnabled)
                    ? (captionCardCol.rxActiveNow ? t.accent : t.tint(t.accent, 0.45))
                    : t.stroke
                    border.width: 1
                    implicitHeight: captionCardCol.implicitHeight + 18
                    Behavior on color { ColorAnimation { duration: t.durFast } }
                    Behavior on border.color { ColorAnimation { duration: t.durFast } }

                    ColumnLayout {
                    id: captionCardCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 9
                    spacing: 6

                    readonly property bool wideCard: width >= 480
                    // Below this the header drops its secondary pills so the essentials fit
                    readonly property bool narrowCard: width < 300
                    readonly property bool rxActiveNow: !!(appState && appState.connected && appState.data1 !== "")
                    readonly property bool hasCaptionText: !!(appState && appState.connected && appState.currentTranscript !== "")
                    readonly property bool showCaptionBody: !!(appState && appState.transcriptionEnabled &&
                    !appState.transcriptionDownloading &&
                    (rxActiveNow || hasCaptionText))
                    readonly property string activeSpeakerCall: captionCardCol.hasCaptionText
                    ? ((appState && appState.transcriptCallsign !== "") ? appState.transcriptCallsign : (appState ? appState.data1 : ""))
                    : (captionCardCol.rxActiveNow ? (appState.data1 || appState.transcriptCallsign || "") : "")
                    readonly property string speakerText: activeSpeakerCall !== ""
                    ? (activeSpeakerCall + (appState && appState.fetchedFirstName !== "" ? " • " + appState.fetchedFirstName : ""))
                    : ""

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 5

                    Label {
                    text: qsTr("Live Captions")
                    font.pixelSize: t.fsCaption
                    font.bold: true
                    color: (appState && appState.transcriptionEnabled) ? t.text : t.textMuted
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    Layout.minimumWidth: 44
                    Layout.preferredWidth: implicitWidth
                    Layout.maximumWidth: Math.ceil(implicitWidth) + 1
                    }

                    // BETA badge pill next to Live Captions
                    Rectangle {
                    visible: !captionCardCol.narrowCard
                    radius: 5
                    implicitHeight: 16
                    implicitWidth: betaBadgeLabel.implicitWidth + 8
                    Layout.preferredWidth: implicitWidth
                    Layout.minimumWidth: implicitWidth
                    Layout.maximumWidth: implicitWidth
                    color: t.tint(t.warning, 0.16)
                    border.color: t.tint(t.warning, 0.55)
                    border.width: 1
                    Label {
                    id: betaBadgeLabel
                    anchors.centerIn: parent
                    text: qsTr("BETA")
                    font.pixelSize: 9
                    font.bold: true
                    color: t.warning
                    }
                    }

                    // Inline speaker badge on wide cards (>= 480px); on compact phones it sits on its own row below
                    Rectangle {
                    visible: captionCardCol.wideCard && captionCardCol.showCaptionBody && captionCardCol.speakerText !== ""
                    radius: 6
                    clip: true
                    color: t.tint(t.accent, 0.18)
                    implicitHeight: 18
                    implicitWidth: Math.ceil(turnCallWideLabel.implicitWidth) + 14
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: implicitWidth
                    Layout.maximumWidth: Math.min(220, implicitWidth)
                    Label {
                    id: turnCallWideLabel
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    verticalAlignment: Text.AlignVCenter
                    text: captionCardCol.speakerText
                    font.pixelSize: t.fsCaption - 1
                    font.bold: true
                    color: t.accent
                    elide: Text.ElideRight
                    }
                    }

                    Item {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 2
                    }

                    // Language + Engine badge (tap to configure in Settings)
                    Rectangle {
                    visible: !!(appState && appState.transcriptionEnabled) && !captionCardCol.narrowCard
                    radius: 6
                    clip: true
                    color: t.surface3
                    border.color: t.stroke
                    border.width: 1
                    implicitHeight: 28
                    implicitWidth: Math.ceil(langPillLabel.implicitWidth) + 10
                    Layout.fillWidth: true
                    Layout.minimumWidth: 48
                    Layout.preferredWidth: implicitWidth
                    Layout.maximumWidth: Math.min(implicitWidth, Math.max(72, captionCardCol.width * 0.36))
                    Label {
                    id: langPillLabel
                    anchors.fill: parent
                    anchors.leftMargin: 5
                    anchors.rightMargin: 5
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: {
                    var lang = appState && appState.transcriptionLanguage
                    ? String(appState.transcriptionLanguage).toUpperCase()
                    : qsTr("AUTO")
                    var eng = appState ? (appState.transcriptionEngine || "apple") : "apple"
                    var tag = (eng === "parakeet")
                    ? qsTr("PARAKEET")
                    : ((eng === "apple" && appState && appState.transcriptionAppleSupported)
                    ? qsTr("NEURAL")
                    : qsTr("WHISPER"))
                    return lang + " · " + tag
                    }
                    font.pixelSize: t.fsCaption - 1
                    font.bold: true
                    color: t.textMuted
                    elide: Text.ElideRight
                    }
                    MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (page.app) page.app.navigate("settings")
                    }
                    }

                    // Easy 1-tap enable/disable CC pill inside Live Activity
                    Rectangle {
                    id: inlineCcToggle
                    radius: 8
                    implicitHeight: 28
                    implicitWidth: inlineCcRow.implicitWidth + 12
                    Layout.preferredWidth: implicitWidth
                    Layout.minimumWidth: implicitWidth
                    Layout.maximumWidth: implicitWidth
                    color: (appState && appState.transcriptionEnabled) ? t.tint(t.accent, 0.24) : t.surface2
                    border.color: (appState && appState.transcriptionEnabled) ? t.accent : t.stroke
                    border.width: 1

                    Row {
                    id: inlineCcRow
                    anchors.centerIn: parent
                    spacing: 4
                    Label {
                    text: "\uf20a"
                    font.family: "FontAwesome"
                    font.pixelSize: 11
                    color: (appState && appState.transcriptionEnabled) ? t.accent : t.textMuted
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                    text: (appState && appState.transcriptionEnabled) ? qsTr("ON") : qsTr("OFF")
                    font.pixelSize: t.fsCaption
                    font.bold: true
                    color: (appState && appState.transcriptionEnabled) ? t.text : t.textMuted
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    }

                    MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (page.app && page.appState) page.app.setTranscriptionEnabled(!page.appState.transcriptionEnabled)
                    }
                    }
                    }

                    // Dedicated speaker pill row on compact phone screens (< 480px) so it never crowds the header
                    Rectangle {
                    visible: !captionCardCol.wideCard && captionCardCol.showCaptionBody && captionCardCol.speakerText !== ""
                    radius: 6
                    clip: true
                    color: t.tint(t.accent, 0.18)
                    implicitHeight: 20
                    implicitWidth: Math.min(captionCardCol.width, Math.ceil(turnCallCompactLabel.implicitWidth) + 15)
                    Layout.maximumWidth: captionCardCol.width

                    Label {
                    id: turnCallCompactLabel
                    anchors.fill: parent
                    anchors.leftMargin: 7
                    anchors.rightMargin: 7
                    verticalAlignment: Text.AlignVCenter
                    text: captionCardCol.speakerText
                    font.pixelSize: t.fsCaption - 1
                    font.bold: true
                    color: t.accent
                    elide: Text.ElideRight
                    }
                    }

                    // Model download progress bar (when downloading on first enable)
                    ColumnLayout {
                    Layout.fillWidth: true
                    visible: !!(appState && appState.transcriptionDownloading)
                    spacing: 4

                    Label {
                    Layout.fillWidth: true
                    text: appState ? appState.transcriptionStatus : qsTr("Downloading model…")
                    font.pixelSize: t.fsCaption
                    color: t.warning
                    elide: Text.ElideRight
                    }

                    Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6
                    radius: 3
                    color: t.surface2
                    Rectangle {
                    width: parent.width * Math.max(0.04, (appState ? appState.transcriptionDownloadProgress : 0))
                    height: parent.height
                    radius: 3
                    color: t.accent
                    Behavior on width { NumberAnimation { duration: 120 } }
                    }
                    }
                    }
                    // Adaptive 2-3 line turn transcript viewport (auto-hides 4s after last RX)
                    Flickable {
                    id: turnTranscriptFlick
                    Layout.fillWidth: true
                    visible: captionCardCol.showCaptionBody
                    readonly property real lineH: Math.max(18, captionMetrics.lineSpacing)
                    Layout.preferredHeight: lineH * page.captionLines + 4
                    contentWidth: width
                    contentHeight: turnTranscriptLabel.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    function scrollToLatest() {
                    if (contentHeight > height) {
                    contentY = contentHeight - height
                    } else {
                    contentY = 0
                    }
                    }

                    Label {
                    id: turnTranscriptLabel
                    width: turnTranscriptFlick.width
                    text: {
                    if (!appState || !appState.connected) return ""
                    if (appState.currentTranscript && appState.currentTranscript !== "")
                    return appState.currentTranscript
                    if (captionCardCol.rxActiveNow)
                    return qsTr("Listening…")
                    return ""
                    }
                    font.pixelSize: t.fsBody
                    color: captionCardCol.hasCaptionText ? t.text : t.textMuted
                    wrapMode: Text.WordWrap
                    onImplicitHeightChanged: Qt.callLater(turnTranscriptFlick.scrollToLatest)
                    }

                    Connections {
                    target: page.appState
                    function onCurrentTranscriptChanged() {
                    Qt.callLater(turnTranscriptFlick.scrollToLatest)
                    }
                    }
                    }

                    // Small disclaimer that automated transcription can mishear radio audio
                    Label {
                    Layout.fillWidth: true
                    text: qsTr("Automated captions can mishear weak signals. Always confirm callsigns and signal reports by ear.")
                    font.pixelSize: t.fsCaption - 2
                    color: t.textMuted
                    opacity: 0.78
                    wrapMode: Text.WordWrap
                    }
                    }
                    }

                    // Data fields
                    ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                    model: 6
                    // Fixed-height rows: data5/data6 change on every voice packet and a layout
                    // row would re-polish the whole page 50 times a second.
                    delegate: Item {
                    required property int index
                    readonly property string labelText: appState ? appState["label" + (index + 1)] : ""
                    readonly property string valueText: appState ? appState["data" + (index + 1)] : ""
                    visible: labelText !== "" || valueText !== ""
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    implicitHeight: t.fsSmall + 9
                    Label {
                    id: dataKeyLabel
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 78
                    text: labelText !== "" ? labelText : qsTr("Info %1").arg(index + 1)
                    color: t.textMuted
                    font.pixelSize: t.fsCaption
                    elide: Text.ElideRight
                    }
                    Label {
                    anchors.left: dataKeyLabel.right
                    anchors.leftMargin: 10
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: valueText !== "" ? valueText : "-"
                    font.pixelSize: t.fsSmall + 1
                    font.family: (appState && appState.monoFont !== "") ? appState.monoFont : Qt.application.font.family
                    color: valueText !== "" ? t.text : t.textMuted
                    elide: Text.ElideRight
                    }
                    }
                    }
                    }

                    // Last heard
                    ColumnLayout {
                    Layout.fillWidth: true
                    visible: !!(appState && appState.lastHeardEntries && appState.lastHeardEntries.length > 0)
                    spacing: 2

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: t.stroke }

                    RowLayout {
                    Layout.fillWidth: true
                    Label { text: qsTr("Last Heard"); font.pixelSize: t.fsCaption; color: t.textMuted; Layout.fillWidth: true }
                    Button {
                    text: qsTr("QSO log")
                    flat: true
                    font.pixelSize: t.fsCaption
                    onClicked: if (page.app) page.app.navigate("qso")
                    }
                    }

                    // Inline player: only takes space while a replay is loaded
                    ReplayPlayerBar {
                    Layout.fillWidth: true
                    Layout.topMargin: active ? 4 : 0
                    Layout.bottomMargin: active ? 4 : 0
                    player: page.replayPlayer
                    }

                    Repeater {
                    model: appState ? (appState.lastHeardEntries || []) : []
                    delegate: Rectangle {
                    id: heardRow
                    required property var modelData
                    required property int index
                    readonly property int heardId: modelData.dmrID || 0
                    readonly property bool canMessage: heardId > 0 &&
                    heardId !== parseInt(appState.dmrid || "0")
                    readonly property bool onAirNow: !!(appState && appState.data1 !== "" &&
                    parseInt(appState.data2 || "0") === heardId)
                    readonly property int unread: page.unreadFrom(heardId)
                    readonly property string clipId: modelData.latestClipId || ""
                    readonly property bool hasReplay: page.replayRevision >= 0 && clipId !== "" &&
                    !!page.replayEngine && page.replayEngine.hasRecording(clipId)
                    readonly property bool replayCurrent: hasReplay && !!page.replayPlayer &&
                    page.replayPlayer.currentId === clipId
                    readonly property bool replayPlaying: replayCurrent && page.replayPlayer.playing
                    // Narrow phones / Slide Over: keep both buttons, shrink them a little
                    readonly property int actionSize: page.width < 360 ? 34 : 38

                    Layout.fillWidth: true
                    implicitHeight: 46
                    radius: 10
                    color: onAirNow ? t.tint(t.success, 0.10) : "transparent"

                    RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 2
                    spacing: 10

                    ChatAvatar {
                    size: 30
                    glyph: heardRow.onAirNow ? "\uf130" : "\uf007"
                    tone: heardRow.onAirNow ? t.success : t.accent
                    opacity: 1.0 - heardRow.index * 0.08
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 0
                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: heardRow.modelData.callsign !== "" ? heardRow.modelData.callsign
                    : qsTr("ID %1").arg(heardRow.heardId)
                    font.pixelSize: t.fsBody
                    font.bold: true
                    color: t.text
                    elide: Text.ElideRight
                    }
                    Label {
                    visible: heardRow.modelData.tgid > 0 && page.wide
                    text: "TG " + heardRow.modelData.tgid
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    }
                    }
                    Label {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: heardRow.modelData.fname +
                    ((heardRow.modelData.fname !== "" && heardRow.modelData.country !== "") ? " • " : "") +
                    heardRow.modelData.country
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    elide: Text.ElideRight
                    }
                    }

                    RoundIconButton {
                    visible: heardRow.hasReplay
                    implicitWidth: heardRow.actionSize
                    implicitHeight: heardRow.actionSize
                    glyphSize: 13
                    glyph: heardRow.replayPlaying ? "\uf04c" : "\uf04b"
                    tone: heardRow.replayCurrent ? t.accentStrong : t.accent
                    filled: heardRow.replayCurrent
                    badge: (heardRow.modelData.clipCount || 0) > 1 ? heardRow.modelData.clipCount : 0
                    accessibleName: heardRow.replayPlaying
                    ? qsTr("Pause replay of %1").arg(heardRow.modelData.callsign || heardRow.heardId)
                    : qsTr("Replay %1").arg(heardRow.modelData.callsign || heardRow.heardId)
                    onClicked: page.playHeardReplay(heardRow.modelData)
                    }

                    RoundIconButton {
                    visible: heardRow.canMessage
                    implicitWidth: heardRow.actionSize
                    implicitHeight: heardRow.actionSize
                    glyphSize: 15
                    glyph: heardRow.unread > 0 ? "\uf0e0" : "\uf003"
                    tone: heardRow.unread > 0 ? t.accent : t.textMuted
                    badge: heardRow.unread
                    accessibleName: qsTr("Message %1").arg(heardRow.modelData.callsign || heardRow.heardId)
                    onClicked: if (page.app)
                    page.app.openMessageTo(heardRow.heardId, heardRow.modelData.callsign, false)
                    }
                    }
                    }
                    }
                    }
                }
            }
        }

        // ────
        // COMPACT RESPONSIVE HOMEPAGE FOOTER CARD (Made with ♥ VU3LVO + support statement + pills)
        // ────
        Rectangle {
            id: homeFooter
            x: contentRow.x
            y: contentRow.y + contentRow.implicitHeight + 12
            width: contentRow.width
            implicitHeight: (sideBySide ? Math.max(footerText.implicitHeight, footerButtons.implicitHeight)
                    : footerText.implicitHeight + 10 + footerButtons.implicitHeight) + 24
            radius: t.rMd
            clip: true
            color: t.surface2
            border.color: t.stroke
            border.width: 1

            // Decided after the layout pass: flipping it mid-pass changes several layout properties at once
            property bool sideBySide: false
            function updateArrangement() {
                var v = width >= 560
                if (v !== sideBySide) sideBySide = v
            }
            onWidthChanged: Qt.callLater(updateArrangement)

            // Positioner + anchors: wrapped text inside nested grid layouts needs a third layout pass
            Column {
                id: footerText
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.right: homeFooter.sideBySide ? footerButtons.left : parent.right
                anchors.rightMargin: homeFooter.sideBySide ? 14 : 12
                y: homeFooter.sideBySide ? Math.round((homeFooter.height - height) / 2) : 12
                spacing: 4

                Item {
                    width: parent.width
                    height: sigRow.implicitHeight

                    Row {
                    id: sigRow
                    x: homeFooter.sideBySide ? 0 : (parent.width - width) / 2
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Label {
                    text: qsTr("Made with")
                    font.pixelSize: t.fsSmall
                    color: t.textMuted
                    anchors.verticalCenter: parent.verticalCenter
                    }

                    Label {
                    text: "\uf004"
                    font.family: "FontAwesome"
                    font.pixelSize: 11
                    color: t.danger
                    anchors.verticalCenter: parent.verticalCenter
                    }

                    Label {
                    text: qsTr("by")
                    font.pixelSize: t.fsSmall
                    color: t.textMuted
                    anchors.verticalCenter: parent.verticalCenter
                    }

                    Rectangle {
                    radius: 6
                    implicitHeight: 20
                    implicitWidth: vuCallLabel.implicitWidth + 12
                    color: t.tint(t.accent, 0.16)
                    border.color: t.tint(t.accent, 0.45)
                    border.width: 1
                    anchors.verticalCenter: parent.verticalCenter

                    Label {
                    id: vuCallLabel
                    anchors.centerIn: parent
                    text: "VU3LVO"
                    font.pixelSize: t.fsCaption
                    font.bold: true
                    color: t.accent
                    }
                    }
                    }
                }

                Label {
                    width: parent.width
                    horizontalAlignment: homeFooter.sideBySide ? Text.AlignLeft : Text.AlignHCenter
                    text: qsTr("Built for the amateur radio community. Your support keeps DroidStar free and on the air for everyone.")
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    opacity: 0.9
                    wrapMode: Text.WordWrap
                }
            }

            // Support buttons: equal split under the text on phones, compact pills on the right when wide
            RowLayout {
                id: footerButtons
                anchors.right: parent.right
                anchors.rightMargin: 12
                // Explicit width: dropping a left anchor at runtime would keep the stretched width
                width: homeFooter.sideBySide ? implicitWidth : homeFooter.width - 24
                y: homeFooter.sideBySide ? Math.round((homeFooter.height - height) / 2)
                    : footerText.y + footerText.height + 10
                spacing: 8

                Repeater {
                    model: [
                    {
                    label: qsTr("Buy Me a Coffee"),
                    icon: "\uf0f4",
                    url: "https://buymeacoffee.com/rohithz",
                    tintColor: "#F59E0B",
                    iconColor: "#FBBF24"
                    },
                    {
                    label: qsTr("PayPal Donation"),
                    icon: "\uf1ed",
                    url: "https://www.paypal.com/ncp/payment/NU89529268M2W",
                    tintColor: "#38BDF8",
                    iconColor: "#38BDF8"
                    }
                    ]

                    delegate: Rectangle {
                    id: miniDonatePill
                    required property var modelData
                    readonly property color accentTone: modelData.tintColor
                    // Natural size from the texts' implicit widths, never from the clamped label width
                    readonly property real naturalWidth: donateIcon.implicitWidth + 6 + donateLabel.implicitWidth + 24

                    Layout.fillWidth: !homeFooter.sideBySide
                    Layout.preferredWidth: homeFooter.sideBySide ? naturalWidth : 1
                    Layout.minimumWidth: homeFooter.sideBySide ? naturalWidth : 0
                    Layout.preferredHeight: 40
                    implicitHeight: 40
                    implicitWidth: naturalWidth
                    radius: 10
                    clip: true
                    color: t.tint(accentTone, miniDonateMouse.pressed ? 0.28 : 0.15)
                    border.color: t.tint(accentTone, miniDonateMouse.pressed ? 0.85 : 0.55)
                    border.width: 1
                    scale: miniDonateMouse.pressed ? 0.98 : 1.0
                    Behavior on scale { NumberAnimation { duration: t.durFast } }
                    Behavior on color { ColorAnimation { duration: t.durFast } }

                    Row {
                    id: btnInnerRow
                    anchors.centerIn: parent
                    spacing: 6

                    Label {
                    id: donateIcon
                    text: miniDonatePill.modelData.icon
                    font.family: "FontAwesome"
                    font.pixelSize: 12
                    color: miniDonatePill.modelData.iconColor
                    anchors.verticalCenter: parent.verticalCenter
                    }

                    Label {
                    id: donateLabel
                    width: Math.min(implicitWidth,
                    Math.max(0, miniDonatePill.width - 24 - donateIcon.implicitWidth - 6))
                    text: miniDonatePill.modelData.label
                    font.pixelSize: t.fsSmall
                    font.bold: true
                    color: t.text
                    elide: Text.ElideRight
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    }

                    MouseArea {
                    id: miniDonateMouse
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Qt.openUrlExternally(miniDonatePill.modelData.url)
                    }
                    }
                }
            }
        }
    }

    // Searchable Recent & Favourite talkgroups sheet (shared with SimplePage)
    RecentTgSheet {
        id: recentTgSheet
        app: page.app
        appState: page.appState
        droidstarRef: page.droidstarRef
        mode: page.mode
        onTalkgroupChosen: function(tg, asPrivate) { page.loadTalkgroup(tg, asPrivate) }
    }

    // ────
    // SSTV: Image selection (file) and camera pop-up
            // ────
    // After sending: keep-or-delete question for the sent image
    Popup {
        id: sstvKeepDialog
        anchors.centerIn: Overlay.overlay
        width: Math.min(Overlay.overlay ? Overlay.overlay.width - 40 : 420, 420)
        modal: false
        padding: 16

        property string deleteUrl: ""
        property string originalUrl: ""

        function openKeepAsk() {
            // Delete candidate: only derived real files – never the selection itself,
            // never image:// provider URLs
            var cand = ""
            if (page.sstvPreviewUrl !== "" && page.sstvPreviewUrl.indexOf("image://") !== 0)
                cand = page.sstvPreviewUrl
            else if (page.sstvRotatedUrl !== "" && page.sstvRotatedUrl.indexOf("image://") !== 0)
                cand = page.sstvRotatedUrl
            deleteUrl = cand
            originalUrl = page.sstvSelectedUrl
            open()
        }

        background: Rectangle {
            radius: 12
            color: t.surface
            border.color: t.stroke
            border.width: 1
        }

        contentItem: ColumnLayout {
            spacing: 12

            Label {
                text: qsTr("Image sent")
                font.pixelSize: t.fsBody
                font.bold: true
                color: t.text
            }

            Label {
                Layout.fillWidth: true
                text: qsTr("Should the sent image be kept or deleted?")
                wrapMode: Text.WordWrap
                color: t.text
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Keep")
                    tone: "primary"
                    glyph: String.fromCharCode(0xf00c)
                    onClicked: sstvKeepDialog.close()
                }

                AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Delete")
                    tone: "danger"
                    glyph: String.fromCharCode(0xf1f8)
                    onClicked: {
                    var urls = [sstvKeepDialog.deleteUrl, sstvKeepDialog.originalUrl]
                    for (var i = 0; i < urls.length; i++) {
                    var u = String(urls[i] || "")
                    if (u !== "" && page.droidstarRef
                    && typeof page.droidstarRef.sstvDeleteImage === "function")
                    page.droidstarRef.sstvDeleteImage(u)
                    }
                    page.sstvSelectedUrl = ""
                    page.sstvPreviewUrl = ""
                    page.sstvRotatedUrl = ""
                    page.sstvRotation = 0
                    page.sstvStatusText = qsTr("Sent image deleted.")
                    sstvKeepDialog.close()
                    }
                }
            }
        }
    }

    // [PC] Question before removing: really delete the file or just clear the selection?
                Popup {
                    id: sstvDeleteDialog
                    anchors.centerIn: Overlay.overlay
                    width: Math.min(Overlay.overlay ? Overlay.overlay.width - 40 : 420, 420)
                    modal: false
                    padding: 16

                    background: Rectangle {
                    radius: 12
                    color: t.surface
                    border.color: t.stroke
                    border.width: 1
                    }

                    contentItem: ColumnLayout {
                    spacing: 12

                    Label {
                    text: qsTr("Remove image")
                    font.pixelSize: t.fsBody
                    font.bold: true
                    color: t.text
                    }

                    Label {
                    Layout.fillWidth: true
                    text: qsTr("Should the file be deleted permanently or only removed from the preview?")
                    wrapMode: Text.WordWrap
                    color: t.text
                    }

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Delete")
                    tone: "danger"
                    glyph: String.fromCharCode(0xf1f8)
                    onClicked: { sstvDeleteDialog.close(); page.sstvDeleteSelected(true) }
                    }

                    AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Remove only")
                    tone: "primary"
                    glyph: String.fromCharCode(0xf00d)
                    onClicked: { sstvDeleteDialog.close(); page.sstvDeleteSelected(false) }
                    }

                    AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Cancel")
                    onClicked: sstvDeleteDialog.close()
                    }
                    }
                    }
                }

    FileDialog {
            id: sstvImagePicker
            title: qsTr("SSTV-Select an image")
            nameFilters: [ qsTr("Image (*.png *.jpg *.jpeg *.bmp)") ]
            onAccepted: page.sstvSetSelectedImage(selectedFile)
        }

        CameraPermission {
            id: sstvCameraPermission
            onStatusChanged: {
                if (status === Qt.PermissionStatus.Granted)
                    sstvCameraPopup.startCapture()
            }
        }

        Camera {
            id: sstvCamera

            onErrorOccurred: function(error, errorString) {
                console.log("SSTV: camera error:", error, "|", errorString)
                page.sstvStatusText = qsTr("Camera error: %1").arg(errorString)
            }

            onActiveChanged: {
                console.log("SSTV: camera active →", sstvCamera.active,
                    "| readyForCapture:", sstvImageCapture.readyForCapture)
            }
        }

        MediaDevices {
            id: sstvMediaDevices
        }

        CaptureSession {
            id: sstvCaptureSession
            camera: sstvCamera
            imageCapture: sstvImageCapture
            videoOutput: sstvVideoOutput
        }

        ImageCapture {
            id: sstvImageCapture

            onErrorOccurred: function(requestId, err, errStr) {
                console.log("SSTV: Recording errors", err, errStr,
                    "| active:", sstvCamera.active,
                    "| readyForCapture:", sstvImageCapture.readyForCapture)
                page.sstvStatusText = qsTr("Camera error: %1").arg(errStr)
                // Do NOT close the popup – otherwise it stops the camera mid-error
            }

            onImageCaptured: function(requestId, preview) {
                console.log("SSTV: imageCaptured – waiting for imageSaved …")
                // do NOT close here yet, the file is only written afterwards
            }

            onImageSaved: function(requestId, fileName) {
                console.log("SSTV: imageSaved →", fileName)
                sstvCameraPopup.close()          // stop the camera only now
                var u = String(fileName)
                if (u.indexOf("file:") !== 0) {
                    if (u.length > 0 && u[0] === "/")
                    u = "file://" + u
                    else
                    u = "file:///" + u
                }
                page.sstvSetSelectedImage(u)
                sstvCaptureTimer.stop()
                page.sstvPendingCapturePath = ""
            }
        }

        Popup {
            id: sstvCameraPopup

            // Counter for one-time logging and fallback diagnostics
            property int frameCount: 0
            // Last live camera frame for the fallback in case captureToFile fails
            property var lastFrame

            anchors.centerIn: Overlay.overlay
            width: Math.min(Overlay.overlay ? Overlay.overlay.width - 32 : 480, 640)
            height: Math.min(Overlay.overlay ? Overlay.overlay.height - 64 : 720, 960)
            modal: true
            padding: 0

            VideoOutput {
                id: sstvVideoOutput
                anchors.fill: parent
            }

            // QML StandardPaths returns a URL (file:///C:/...) – but Qt Multimedia and
            // the C++ save functions need the native path (C:/...).
            function nativePath(urlOrPath) {
                var s = String(urlOrPath)
                if (s.indexOf("file:///") === 0)
                    return decodeURIComponent(s.substring(8))
                if (s.indexOf("file://") === 0)
                    return decodeURIComponent(s.substring(7))
                return s
            }

            function startCapture() {
                console.log("SSTV: startCapture() called")
                open()                    // open first – the camera starts in onOpened
            }

            onOpened: {
                console.log("SSTV: popup open | cameras found:",
                    sstvMediaDevices.videoInputs.length)
                for (var i = 0; i < sstvMediaDevices.videoInputs.length; ++i)
                    console.log("SSTV:   device", i, "→",
                    sstvMediaDevices.videoInputs[i].description)
                if (sstvMediaDevices.videoInputs.length > 0) {
                    // Explicitly select the first device – the implicit
                    // default does not work on some Windows setups.
                    sstvCamera.cameraDevice = sstvMediaDevices.videoInputs[0]
                } else {
                    console.log("SSTV: Qt finds NO camera (privacy? another app?)")
                }
                if (!sstvCamera.active)
                    sstvCamera.start()
            }

            function shoot() {
                console.log("SSTV: shoot() | active:", sstvCamera.active,
                    "| readyForCapture:", sstvImageCapture.readyForCapture)
                if (!sstvCamera.active) {
                    page.sstvStatusText = qsTr("Camera not active.")
                    return
                }
                // TempLocation: guaranteed to exist – an AppDataLocation subfolder may not
                var dir = nativePath(StandardPaths.writableLocation(StandardPaths.TempLocation))
                var path = dir + "/sstv_capture_" + Date.now() + ".jpg"
                if (sstvImageCapture.readyForCapture) {
                    console.log("SSTV: captureToFile →", path, "(fallback after 3 s)")
                    page.sstvPendingCapturePath = path
                    sstvImageCapture.captureToFile(path)
                    sstvCaptureTimer.restart()
                    return
                }
                grabFallback("")
            }

            function grabFallback(frame, path) {
                // Accommodates both call forms: grabFallback(frame, path) from the timer
                // and grabFallback("") or grabFallback(path) from the shutter.
                if (typeof frame === "string") {
                    if (frame !== "" && (path === undefined || path === ""))
                    path = frame
                    frame = undefined
                }

                var p = (path !== undefined && path !== "") ? path
                    : nativePath(StandardPaths.writableLocation(StandardPaths.TempLocation))
                    + "/sstv_capture_" + Date.now() + ".jpg"

                // Guard: without a valid camera frame there is nothing to save.
                var f = (frame !== undefined && frame !== null) ? frame : sstvCameraPopup.lastFrame
                if (f === undefined || f === null) {
                    console.log("SSTV: fallback aborted - no preview frame available",
                    "| frameCount:", sstvCameraPopup.frameCount)
                    sstvCaptureTimer.stop()
                    page.sstvPendingCapturePath = ""
                    page.sstvStatusText = qsTr("Camera delivers no images - capture not possible.")
                    return
                }

                console.log("SSTV: fallback → last preview frame →", p)
                if (page.droidstarRef
                    && typeof page.droidstarRef.sstvSaveVideoFrame === "function") {
                    var ok = page.droidstarRef.sstvSaveVideoFrame(f, p)
                    if (ok) {
                    console.log("SSTV: fallback successful")
                    sstvCaptureTimer.stop()
                    page.sstvPendingCapturePath = ""
                    sstvCameraPopup.close()
                    page.sstvSetSelectedImage("file://" + p)
                    return
                    }
                    console.log("SSTV: fallback failed - frame invalid")
                }
                page.sstvStatusText = qsTr("Capture failed – no camera frame available.")
            }

            onClosed: sstvCamera.stop()

            background: Rectangle { color: "transparent" }

            Rectangle {
                id: sstvShutterButton
                width: 72
                height: 72
                radius: 36
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 14
                color: "white"
                border.color: "#ccc"
                border.width: 4
                z: 10

                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Take picture")

                TapHandler {
                    onTapped: {
                    console.log("SSTV: shutter tapped")
                    sstvCameraPopup.shoot()
                    }
                }
            }
            ToolButton {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 8
                text: String.fromCharCode(0xf00d)
                font.family: "FontAwesome"
                font.pixelSize: 18
                palette.buttonText: "white"
                onClicked: sstvCameraPopup.close()
            }
        }

        Connections {
            target: sstvVideoOutput.videoSink
            function onVideoFrameChanged(frame) {
                sstvCameraPopup.frameCount++
                if (sstvCameraPopup.frameCount === 1)
                    console.log("SSTV: first camera frame received")   // log only once
                sstvCameraPopup.lastFrame = frame
            }
        }

        Timer {
            id: sstvCaptureTimer
            interval: 3000
            onTriggered: sstvCameraPopup.grabFallback(page.sstvPendingCapturePath)
        }
    }
