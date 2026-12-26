/*
    Copyright (C) 2026 Rohith Namboothiri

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

import "../components"
import "../theme"

Page {
    id: page
    title: qsTr("Scan")
    padding: 0

    property var app: null
    required property var droidstarRef
    required property var appState

    Tokens { id: t }

    background: Rectangle { color: t.bg }

    // Active tab: "hoseline" (All Live TGs) or "favourites" (Favourite TGs Scanner & Quick Switch)
    property string activeTab: "hoseline"
    property string searchQuery: ""
    // Filter mode on Hoseline tab: "all", "live", "fav"
    property string filterMode: "all"
    // Network selection: "dmr" (BrandMeister/TGIF scanner, unchanged) or "fmf" (FM-Funknetz live)
    property string scanNetwork: "dmr"
    property var fmfTalkgroups: []
    property string fmfSearchQuery: ""
    property var fmfStatus: ({})
    readonly property bool fmfLiveWanted: page.visible && page.scanNetwork === "fmf"
                    && Qt.application.state === Qt.ApplicationActive
    // EchoLink (own path): directory search + sequential scan
    property var elStations: []
    property var elStatus: ({})
    property string elSearch: ""
    property string elType: "all"          // all / link / repeater / conference / user
    property bool elOnlyBusy: false
    property bool elOnlyFavs: false       // Filter chip: only pinned EchoLink favourites
    property bool elPreferBusy: true
    property int elDwellSec: 15
    property bool elScanActive: false
    property bool elScanPaused: false
    property var elScanList: []
    property int elScanIndex: -1
    property int elScanRemain: 0
    property string elScanCall: ""

    readonly property bool compact: width < 380
    readonly property bool roomy: width >= 560
    readonly property bool stackControls: contentWrap.width < 520
    readonly property int gridCols: contentWrap.width >= 820 ? 3 : (contentWrap.width >= 520 ? 2 : 1)

    property Component headerActions: Component {
        Row {
            spacing: 2
            HeaderAction {
                visible: page.scanNetwork === "dmr"
                readonly property bool following: !!(page.appState && (page.activeTab === "favourites"
                    ? page.appState.favScanActive
                    : page.appState.allScanActive))
                glyph: following ? "\uf04c" : "\uf04b"
                label: following ? qsTr("Stop") : qsTr("Follow")
                showLabel: page.roomy
                tone: following ? t.success : t.accent
                onClicked: {
                    if (!page.app || !page.appState) return
                    if (page.activeTab === "favourites")
                    page.app.setFavScanActive(!page.appState.favScanActive)
                    else
                    page.app.setAllScanActive(!page.appState.allScanActive)
                }
            }
            HeaderAction {
                glyph: "\uf021"
                label: qsTr("Refresh")
                showLabel: false
                onClicked: {
                    if (page.scanNetwork === "echolink") {
                    if (page.droidstarRef && typeof page.droidstarRef.echolinkRefresh === "function")
                    page.droidstarRef.echolinkRefresh()
                    return
                    }
                    if (page.scanNetwork === "fmf") {
                    if (page.droidstarRef && typeof page.droidstarRef.refreshFmfLive === "function")
                    page.droidstarRef.refreshFmfLive()
                    return
                    }
                    if (page.droidstarRef) page.droidstarRef.refreshHoseline()
                    if (page.app) page.app.notify(qsTr("Refreshing live activity…"), "", null, "info")
                }
            }
        }
    }

    function tuneLabel(isTuned) {
        if (!isTuned) return qsTr("Tune")
        if (page.appState && page.appState.connecting) return qsTr("Connecting")
        if (!(page.appState && page.appState.connected)) return qsTr("Connect")
        return qsTr("Tuned")
    }

    function formatDuration(sec) {
        var s = Math.max(0, sec | 0)
        var m = Math.floor(s / 60)
        var r = s % 60
        return (m < 10 ? "0" + m : "" + m) + ":" + (r < 10 ? "0" + r : "" + r)
    }

    function formatAgo(sec) {
        var s = Math.max(0, sec | 0)
        if (s < 60) return s + "s " + qsTr("ago")
        var m = Math.floor(s / 60)
        var r = s % 60
        return m + "m " + (r > 0 ? (r + "s ") : "") + qsTr("ago")
    }

    readonly property var filteredHoselineCalls: {
        var src = (page.appState && page.appState.hoselineCalls) ? page.appState.hoselineCalls : []
        var q = (page.searchQuery || "").trim().toLowerCase()
        var fMode = page.filterMode
        var out = []
        for (var i = 0; i < src.length; i++) {
            var item = src[i]
            if (!item) continue
            if (fMode === "live" && !item.isLive) continue
            if (fMode === "fav" && !item.isFavourite) continue
            if (q !== "") {
                var tgStr = String(item.tgid || "").toLowerCase()
                var tgName = String(item.tgName || "").toLowerCase()
                var sCall = String(item.sourceCall || "").toLowerCase()
                var sName = String(item.sourceName || "").toLowerCase()
                var alias = String(item.talkerAlias || "").toLowerCase()
                if (tgStr.indexOf(q) < 0 && tgName.indexOf(q) < 0 &&
                    sCall.indexOf(q) < 0 && sName.indexOf(q) < 0 && alias.indexOf(q) < 0) {
                    continue
                }
            }
            out.push(item)
        }
        return out
    }

    readonly property var filteredFavCalls: {
        var src = (page.appState && page.appState.hoselineFavCalls) ? page.appState.hoselineFavCalls : []
        var q = (page.searchQuery || "").trim().toLowerCase()
        if (q === "") return src
        var out = []
        for (var i = 0; i < src.length; i++) {
            var item = src[i]
            if (!item) continue
            var tgStr = String(item.tgid || "").toLowerCase()
            var tgName = String(item.tgName || "").toLowerCase()
            var sCall = String(item.sourceCall || "").toLowerCase()
            var sName = String(item.sourceName || "").toLowerCase()
            if (tgStr.indexOf(q) >= 0 || tgName.indexOf(q) >= 0 ||
                sCall.indexOf(q) >= 0 || sName.indexOf(q) >= 0) {
                out.push(item)
            }
        }
        return out
    }

    ListModel { id: liveCardsModel }
    ListModel { id: favCardsModel }

    function _syncCardsModel(targetModel, sourceArray) {
        var src = sourceArray || []
        for (var i = 0; i < src.length; i++) {
            var item = src[i]
            if (!item) continue
            var row = {
                tgid: String(item.tgid || ""),
                tgName: String(item.tgName || ""),
                sourceCall: String(item.sourceCall || ""),
                sourceName: String(item.sourceName || ""),
                talkerAlias: String(item.talkerAlias || ""),
                master: String(item.master || ""),
                isLive: !!item.isLive,
                isFavourite: !!item.isFavourite,
                hasRecent: !!item.hasRecent,
                durationSec: item.durationSec | 0,
                agoSec: item.agoSec | 0
            }
            if (i < targetModel.count)
                targetModel.set(i, row)
            else
                targetModel.append(row)
        }
        while (targetModel.count > src.length)
            targetModel.remove(targetModel.count - 1)
    }

    // Hoseline pushes a fresh table every ~800 ms while live; only rewrite the card models when
    // this page is actually on screen, and catch up once when it becomes visible again.
    onFilteredHoselineCallsChanged: if (page.visible) page._syncCardsModel(liveCardsModel, page.filteredHoselineCalls)
    onFilteredFavCallsChanged: if (page.visible) page._syncCardsModel(favCardsModel, page.filteredFavCalls)
    onVisibleChanged: {
        if (!page.visible) return
        page._syncCardsModel(liveCardsModel, page.filteredHoselineCalls)
        page._syncCardsModel(favCardsModel, page.filteredFavCalls)
    }
    Component.onCompleted: {
        page._syncCardsModel(liveCardsModel, page.filteredHoselineCalls)
        page._syncCardsModel(favCardsModel, page.filteredFavCalls)
        page._applyFmfLiveActive()
    }
    Component.onDestruction: {
        if (page.droidstarRef && typeof page.droidstarRef.setFmfLiveActive === "function")
            page.droidstarRef.setFmfLiveActive(false)
        page.elScanActive = false
    }

    // ── FM-Funknetz live (display only; polling runs only while this section is visible) ──
    function _applyFmfLiveActive() {
        if (!page.droidstarRef || typeof page.droidstarRef.setFmfLiveActive !== "function") return
        page.droidstarRef.setFmfLiveActive(page.fmfLiveWanted)
        if (page.fmfLiveWanted) page._reloadFmfLive()
    }
    function _reloadFmfLive() {
        if (!page.droidstarRef || typeof page.droidstarRef.getFmfLiveTalkgroups !== "function") return
        page.fmfTalkgroups = page.droidstarRef.getFmfLiveTalkgroups()
        page.fmfStatus = page.droidstarRef.getFmfLiveStatus()
    }
    onFmfLiveWantedChanged: page._applyFmfLiveActive()

    ListModel { id: fmfCardsModel }
    function _syncFmfModel() {
        var src = page.filteredFmfTalkgroups || []
        for (var i = 0; i < src.length; i++) {
            var item = src[i]
            if (!item) continue
            var row = {
                tg: String(item.tg || ""),
                tgName: String(item.tgName || ""),
                call: String(item.call || ""),
                isLive: !!item.isLive,
                durationSec: item.durationSec | 0,
                agoSec: item.agoSec | 0
            }
            if (i < fmfCardsModel.count) fmfCardsModel.set(i, row)
            else fmfCardsModel.append(row)
        }
        while (fmfCardsModel.count > src.length)
            fmfCardsModel.remove(fmfCardsModel.count - 1)
    }
    onFilteredFmfTalkgroupsChanged: page._syncFmfModel()

    // Keep the runtime display ticking every second (the data itself arrives every ~4 s)
    Timer {
        interval: 1000
        repeat: true
        running: page.fmfLiveWanted
        onTriggered: page._reloadFmfLive()
    }

    Connections {
        target: page.droidstarRef
        ignoreUnknownSignals: true
        function onFmfLiveUpdated() { if (page.fmfLiveWanted) page._reloadFmfLive() }
    }

    readonly property var filteredFmfTalkgroups: {
        var src = page.fmfTalkgroups || []
        var q = (page.fmfSearchQuery || "").trim().toLowerCase()
        if (q === "") return src
        var out = []
        for (var i = 0; i < src.length; i++) {
            var item = src[i]
            if (!item) continue
            if (String(item.tg || "").toLowerCase().indexOf(q) >= 0 ||
                String(item.tgName || "").toLowerCase().indexOf(q) >= 0 ||
                String(item.call || "").toLowerCase().indexOf(q) >= 0)
                out.push(item)
        }
        return out
    }
    readonly property int fmfLiveCount: {
        var n = 0
        var src = page.fmfTalkgroups || []
        for (var i = 0; i < src.length; i++) if (src[i] && src[i].isLive) n++
        return n
    }

    // ── EchoLink: directory search and scan (separate from DMR/FMF) ──
    readonly property bool elWanted: page.visible && page.scanNetwork === "echolink"
    readonly property int elMaxCards: 200

    function _reloadEl() {
        if (!page.droidstarRef) return
        if (typeof page.droidstarRef.getEchoLinkStations === "function")
            page.elStations = page.droidstarRef.getEchoLinkStations()
        if (typeof page.droidstarRef.getEchoLinkStatus === "function")
            page.elStatus = page.droidstarRef.getEchoLinkStatus()
    }
    function _ensureElLoaded() {
        page._reloadEl()
        var st = page.elStatus || {}
        if ((st.count | 0) === 0 && st.hasCredentials && !st.busy
                && page.droidstarRef && typeof page.droidstarRef.echolinkRefresh === "function")
            page.droidstarRef.echolinkRefresh()
    }
    onElWantedChanged: if (page.elWanted) page._ensureElLoaded()

    // Directory status: BUSY, "in QSO" in the description, or an occupied conference ([n/m], n > 0)
    function elIsBusy(item) {
        if (!item) return false
        if (String(item.status || "").toUpperCase() === "BUSY") return true
        var d = String(item.description || "")
        if (/in\s*qso/i.test(d)) return true
        var m = d.match(/\[\s*(\d+)\s*\/\s*\d+\s*\]/)
        return !!(m && parseInt(m[1], 10) > 0)
    }
    function elTypeLabel(type) {
        if (type === "link") return "-L"
        if (type === "repeater") return "-R"
        if (type === "conference") return qsTr("Conf")
        return qsTr("User")
    }

    readonly property var filteredElStations: {
        var src = page.elStations || []
        var q = (page.elSearch || "").trim().toLowerCase()
        var ty = page.elType
        // Dependency on the favourites store: a star toggle re-sorts/re-filters the list.
        var favList = (page.app && page.app.echolinkFavStore) ? page.app.echolinkFavStore.favourites : []
        var favSet = {}
        for (var f = 0; f < favList.length; f++) favSet[favList[f]] = true
        var out = []
        for (var i = 0; i < src.length; i++) {
            var it = src[i]
            if (!it) continue
            if (ty !== "all" && String(it.type || "") !== ty) continue
            var call = String(it.call || "").trim().toUpperCase()
            var isFav = favSet[call] === true
            if (page.elOnlyFavs && !isFav) continue
            var busy = page.elIsBusy(it)
            if (page.elOnlyBusy && !busy) continue
            if (q !== "") {
                if (String(it.call || "").toLowerCase().indexOf(q) < 0 &&
                    String(it.node || "").indexOf(q) < 0 &&
                    String(it.description || "").toLowerCase().indexOf(q) < 0)
                    continue
            }
            out.push({ item: it, busy: busy, isFav: isFav, idx: i })
        }
        // Favourites always first, then (optionally) busy stations, otherwise directory order.
        out.sort(function(a, b) {
            if (a.isFav !== b.isFav) return a.isFav ? -1 : 1
            if (page.elPreferBusy && a.busy !== b.busy) return a.busy ? -1 : 1
            return a.idx - b.idx
        })
        var res = []
        for (var j = 0; j < out.length; j++) {
            var o = out[j].item
            res.push({ call: String(o.call || ""), type: String(o.type || ""), node: String(o.node || ""),
                    description: String(o.description || ""), status: String(o.status || ""),
                    time: String(o.time || ""), busy: out[j].busy, isFav: out[j].isFav })
        }
        return res
    }

    ListModel { id: elCardsModel }
    function _syncElModel() {
        var src = page.filteredElStations || []
        var n = Math.min(src.length, page.elMaxCards)
        for (var i = 0; i < n; i++) {
            var row = src[i]
            if (i < elCardsModel.count) elCardsModel.set(i, row)
            else elCardsModel.append(row)
        }
        while (elCardsModel.count > n)
            elCardsModel.remove(elCardsModel.count - 1)
    }
    onFilteredElStationsChanged: page._syncElModel()

    Connections {
        target: page.droidstarRef
        ignoreUnknownSignals: true
        function onEcholinkUpdated() { page._reloadEl() }
    }

    readonly property bool elRxActive: !!(page.appState && page.appState.mode === "ECHOLINK"
                    && page.appState.connected && page.appState.data1 !== "")

    function elStartScan() {
        var src = page.filteredElStations || []
        var list = []
        for (var i = 0; i < src.length; i++) list.push(src[i].call)
        if (list.length === 0) {
            if (page.app) page.app.notify(qsTr("No EchoLink stations match the current filter."), "", null, "warning")
            return
        }
        page.elScanList = list
        page.elScanIndex = -1
        page.elScanActive = true
        page.elScanNext()
    }
    function elStopScan() {
        page.elScanActive = false
        page.elScanPaused = false
    }
    function elScanNext() {
        if (!page.elScanActive || !page.app) return
        var list = page.elScanList || []
        // Skip stations no longer in the directory; at most one round
        for (var tries = 0; tries < list.length; tries++) {
            page.elScanIndex = (page.elScanIndex + 1) % list.length
            var c = list[page.elScanIndex]
            page.elScanCall = c
            page.elScanRemain = page.elDwellSec
            page.elScanPaused = false
            if (page.app.echolinkConnectToStation(c, true)) return
        }
        page.elStopScan()
        page.app.notify(qsTr("EchoLink scan stopped: no reachable station in the list."), "", null, "warning")
    }

    Timer {
        interval: 1000
        repeat: true
        running: page.elScanActive
        onTriggered: {
            if (page.appState && page.appState.txActive) {     // own transmission: stay on the station
                page.elScanPaused = true
                page.elScanRemain = page.elDwellSec
                return
            }
            if (page.elRxActive) {                    // RX activity: pause
                page.elScanPaused = true
                page.elScanRemain = page.elDwellSec
                return
            }
            page.elScanPaused = false
            page.elScanRemain = page.elScanRemain - 1
            if (page.elScanRemain <= 0) page.elScanNext()
        }
    }

    Flickable {
        id: scroller
        anchors.fill: parent
        contentWidth: width
        contentHeight: contentWrap.implicitHeight + 32
        boundsBehavior: Flickable.DragOverBounds
        clip: true
        ScrollIndicator.vertical: ScrollIndicator {}

        ColumnLayout {
            id: contentWrap
            x: Math.max(10, (scroller.width - width) / 2)
            y: 12
            width: Math.min(scroller.width - 20, 1080)
            spacing: 12

            // ────
            // NETWORK SELECTION: DMR scanner or FM-Funknetz (separate paths)
            // ────
            SegmentedControl {
                Layout.fillWidth: true
                options: [
                    { label: qsTr("DMR"), value: "dmr" },
                    {
                    label: qsTr("FM-Funknetz") + (page.fmfLiveCount > 0 ? (" (" + page.fmfLiveCount + ")") : ""),
                    value: "fmf"
                    },
                    { label: qsTr("EchoLink"), value: "echolink" }
                ]
                currentValue: page.scanNetwork
                onSelected: function(val) { page.scanNetwork = val }
            }

            // ────
            // TOP TAB SWITCHER + LIVE STREAM STATUS BAR
            // ────
            AppCard {
                Layout.fillWidth: true
                visible: page.scanNetwork === "dmr"
                radius: t.rMd

                ColumnLayout {
                    width: parent.width
                    spacing: 10

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    AppButton {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: t.controlHeight
                    tone: (page.appState && page.appState.connected) ? "danger"
                    : ((page.appState && page.appState.connecting) ? "warning" : "primary")
                    busy: !!(page.appState && page.appState.connecting)
                    glyph: (page.appState && page.appState.connected) ? "\uf011" : "\uf1e6"
                    text: (page.appState && page.appState.connecting) ? qsTr("Cancel")
                    : ((page.appState && page.appState.connected) ? qsTr("Disconnect") : qsTr("Connect"))
                    onClicked: if (page.app) page.app.connectOrDisconnect()
                    }

                    TxButton {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: t.controlHeight
                    compact: true
                    app: page.app
                    appState: page.appState
                    }
                    }

                    Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 8
                    radius: 4
                    color: t.surface
                    border.color: t.stroke
                    border.width: 1
                    Accessible.role: Accessible.ProgressBar
                    Accessible.name: qsTr("Audio level")

                    Rectangle {
                    readonly property real level: Math.min(1, (page.appState ? page.appState.outputLevel : 0) / 32767.0)
                    height: parent.height - 2
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 1
                    radius: height / 2
                    width: Math.max(height, (parent.width - 2) * level)
                    color: (page.appState && page.appState.txActive) ? t.danger : (level > 0.85 ? t.warning : t.success)
                    }
                    }

                    SegmentedControl {
                    Layout.fillWidth: true
                    options: [
                    {
                    label: qsTr("Live") + ((page.appState && page.appState.hoselineLiveCount > 0)
                    ? (" (" + page.appState.hoselineLiveCount + ")") : ""),
                    value: "hoseline"
                    },
                    {
                    label: (page.compact ? qsTr("Favourites") : qsTr("Favourite Scan"))
                    + ((page.appState && page.appState.hoselineActiveFavCount > 0)
                    ? (" (" + page.appState.hoselineActiveFavCount + " " + qsTr("Live") + ")")
                    : ((page.appState && page.appState.favouriteTgids && page.appState.favouriteTgids.length > 0)
                    ? (" (" + page.appState.favouriteTgids.length + ")") : "")),
                    value: "favourites"
                    }
                    ]
                    currentValue: page.activeTab
                    onSelected: function(val) { page.activeTab = val }
                    }

                    Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: scannerCtrlCol.implicitHeight + 16
                    radius: 12
                    color: {
                    var scanning = page.appState && (page.appState.favScanActive || page.appState.allScanActive)
                    return scanning ? t.tint(t.success, 0.12) : t.surface2
                    }
                    border.color: {
                    var scanning = page.appState && (page.appState.favScanActive || page.appState.allScanActive)
                    return scanning ? t.tint(t.success, 0.65) : t.stroke
                    }
                    border.width: 1

                    ColumnLayout {
                    id: scannerCtrlCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    anchors.topMargin: 8
                    spacing: 8

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                    Layout.preferredWidth: 9
                    Layout.preferredHeight: 9
                    Layout.alignment: Qt.AlignVCenter
                    radius: 4.5
                    color: (page.appState && page.appState.hoselineConnected) ? t.success : t.warning

                    SequentialAnimation on opacity {
                    // Hoseline stays connected while on other pages; only animate when this page is actually shown.
                    running: !!(page.appState && (page.appState.hoselineConnected || page.appState.favScanActive || page.appState.allScanActive))
                    && page.visible && Qt.application.state === Qt.ApplicationActive
                    loops: Animation.Infinite
                    alwaysRunToEnd: true
                    NumberAnimation { to: 0.3; duration: 550; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0; duration: 550; easing.type: Easing.InOutSine }
                    }
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 1

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: {
                    if (!page.appState) return qsTr("Scan")
                    var curTg = page.appState.dmrtgid || ""
                    var curName = (curTg !== "" && page.app) ? page.app.getTalkgroupName(curTg) : ""
                    if (page.appState.favScanActive) {
                    return qsTr("Following favourites") + (curTg !== "" ? (" • TG " + curTg + (curName !== "" ? (" • " + curName) : "")) : "")
                    }
                    if (page.appState.allScanActive) {
                    return qsTr("Following live") + (curTg !== "" ? (" • TG " + curTg + (curName !== "" ? (" • " + curName) : "")) : "")
                    }
                    if (curTg !== "") {
                    return qsTr("Tuned: TG %1").arg(curTg) + (curName !== "" ? (" • " + curName) : "")
                    }
                    return qsTr("Scan")
                    }
                    font.pixelSize: t.fsBody
                    font.bold: true
                    color: t.text
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                    }

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: {
                    if (!page.appState) return ""
                    if (page.appState.txActive) {
                    return qsTr("Transmitting on TG %1").arg(page.appState.dmrtgid || "")
                    }
                    if (page.appState.connected && page.appState.data1 !== "") {
                    return qsTr("Receiving: %1").arg(page.appState.data1) +
                    (page.appState.fetchedFirstName !== "" ? (" (" + page.appState.fetchedFirstName + ")") : "")
                    }
                    if (!page.appState.hoselineConnected) {
                    return qsTr("Connecting to live activity…")
                    }
                    return qsTr("%1 on air • %2 active")
                    .arg(page.appState.hoselineLiveCount || 0)
                    .arg(page.appState.hoselineCalls ? page.appState.hoselineCalls.length : 0)
                    }
                    font.pixelSize: t.fsCaption
                    color: (page.appState && page.appState.txActive) ? t.danger
                    : ((page.appState && page.appState.connected && page.appState.data1 !== "") ? t.success : t.textMuted)
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                    }
                    }
                    }

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                    id: scanToggleBtn
                    readonly property bool isFavTab: page.activeTab === "favourites"
                    readonly property bool scanOn: !!(page.appState && (isFavTab ? page.appState.favScanActive : page.appState.allScanActive))
                    implicitHeight: 36
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    Layout.minimumWidth: 0
                    radius: 10
                    clip: true
                    color: scanOn ? t.tint(t.success, 0.24) : t.tint(t.accent, 0.18)
                    border.color: scanOn ? t.success : t.accent
                    border.width: 1

                    Row {
                    anchors.centerIn: parent
                    spacing: 6
                    Label {
                    text: scanToggleBtn.scanOn ? "\uf04c" : "\uf04b"
                    font.family: "FontAwesome"
                    font.pixelSize: 11
                    color: scanToggleBtn.scanOn ? t.success : t.accent
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                    text: scanToggleBtn.scanOn
                    ? qsTr("Stop")
                    : (scanToggleBtn.isFavTab ? qsTr("Follow Favs") : qsTr("Follow Live"))
                    font.pixelSize: t.fsSmall
                    font.bold: true
                    color: t.text
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    }

                    MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                    if (!page.app || !page.appState) return
                    if (scanToggleBtn.isFavTab) {
                    page.app.setFavScanActive(!page.appState.favScanActive)
                    } else {
                    page.app.setAllScanActive(!page.appState.allScanActive)
                    }
                    }
                    }
                    }

                    Rectangle {
                    visible: !!(page.appState && (page.appState.favScanActive || page.appState.allScanActive ||
                    (page.activeTab === "favourites" && page.appState.hoselineActiveFavCount > 0) ||
                    (page.activeTab === "hoseline" && page.appState.hoselineLiveCount > 0)))
                    implicitHeight: 36
                    Layout.preferredHeight: 36
                    Layout.preferredWidth: page.stackControls ? 72 : 96
                    Layout.minimumWidth: 72
                    radius: 10
                    color: nextMouse.pressed ? t.surface3 : t.surface
                    border.color: t.stroke
                    border.width: 1

                    Row {
                    anchors.centerIn: parent
                    spacing: 5
                    Label {
                    text: "\uf051"
                    font.family: "FontAwesome"
                    font.pixelSize: 11
                    color: t.accent
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                    visible: !page.stackControls
                    text: qsTr("Next")
                    font.pixelSize: t.fsSmall
                    font.bold: true
                    color: t.text
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    }

                    MouseArea {
                    id: nextMouse
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                    if (page.app) {
                    page.app.scanHopNext(page.activeTab === "favourites" || !!(page.appState && page.appState.favScanActive))
                    }
                    }
                    }
                    }

                    Rectangle {
                    visible: !!(page.appState && page.appState.connected &&
                    page.appState.dmrtgid !== "" && page.appState.dmrtgid !== "4000")
                    implicitHeight: 36
                    Layout.preferredHeight: 36
                    Layout.preferredWidth: page.stackControls ? 72 : 96
                    Layout.minimumWidth: 72
                    radius: 10
                    color: unlinkMouse.pressed ? t.surface3 : t.surface
                    border.color: t.stroke
                    border.width: 1

                    Row {
                    anchors.centerIn: parent
                    spacing: 5
                    Label {
                    text: "\uf127"
                    font.family: "FontAwesome"
                    font.pixelSize: 11
                    color: t.warning
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                    visible: !page.stackControls
                    text: qsTr("Unlink")
                    font.pixelSize: t.fsSmall
                    font.bold: true
                    color: t.text
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    }

                    MouseArea {
                    id: unlinkMouse
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                    if (page.app) {
                    page.app.setFavScanActive(false)
                    page.app.setAllScanActive(false)
                    page.app.quickSwitchToTalkgroup("4000", false)
                    }
                    }
                    }
                    }
                    }

                    Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    text: {
                    var fav = page.activeTab === "favourites"
                    var on = !!(page.appState && (fav ? page.appState.favScanActive : page.appState.allScanActive))
                    if (on && fav)
                    return qsTr("Following pinned talkgroups. Stays while one is on air, then moves to the next live favourite. Disconnect stops following.")
                    if (on)
                    return qsTr("Following live activity. Stays while a talkgroup is on air, then moves to the next. Disconnect stops following.")
                    if (fav)
                    return qsTr("Follow Favs moves between pinned talkgroups that are on air. Tune joins that talkgroup and connects if you are offline.")
                    return qsTr("Follow Live moves to the next talkgroup that is on air. Tune joins that talkgroup and connects if you are offline.")
                    }
                    }
                    }
                    }

                    // Search & Filter Row
                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    AppTextField {
                    id: scanSearchField
                    Layout.fillWidth: true
                    Layout.minimumWidth: 80
                    placeholderText: page.activeTab === "favourites"
                    ? qsTr("Search favourite TGs or type TG ID to add…")
                    : qsTr("Search TG number, name, country or callsign…")
                    inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                    rightPadding: clearSearchBtn.visible ? 34 : 12
                    onTextChanged: page.searchQuery = text

                    ToolButton {
                    id: clearSearchBtn
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: scanSearchField.text.length > 0
                    text: "\uf057"
                    font.family: "FontAwesome"
                    font.pixelSize: 14
                    opacity: 0.75
                    Accessible.name: qsTr("Clear search")
                    onClicked: {
                    scanSearchField.clear()
                    page.searchQuery = ""
                    }
                    }
                    }

                    // Quick "+ Fav" button when a numeric TG ID is typed in search
                    AppButton {
                    visible: /^[0-9]{1,7}$/.test(page.searchQuery.trim()) &&
                    !(page.app && page.app.isFavouriteTalkgroup(page.searchQuery.trim()))
                    Layout.preferredHeight: t.controlHeight
                    glyph: "\uf005"
                    text: page.compact ? qsTr("Pin") : qsTr("Pin TG %1").arg(page.searchQuery.trim())
                    tone: "primary"
                    onClicked: {
                    var tg = page.searchQuery.trim()
                    if (page.app && tg !== "") {
                    page.app.addFavouriteTalkgroup(tg)
                    scanSearchField.clear()
                    page.searchQuery = ""
                    }
                    }
                    }
                    }

                    // Filter chips on the Live tab
                    RowLayout {
                    Layout.fillWidth: true
                    visible: page.activeTab === "hoseline"
                    spacing: 8

                    ChipToggle {
                    text: qsTr("All (%1)").arg(page.appState && page.appState.hoselineCalls ? page.appState.hoselineCalls.length : 0)
                    checked: page.filterMode === "all"
                    onClicked: page.filterMode = "all"
                    }
                    ChipToggle {
                    text: qsTr("On Air (%1)").arg(page.appState ? (page.appState.hoselineLiveCount || 0) : 0)
                    glyph: "\uf111"
                    activeColor: t.success
                    checked: page.filterMode === "live"
                    onClicked: page.filterMode = (page.filterMode === "live" ? "all" : "live")
                    }
                    ChipToggle {
                    text: qsTr("Starred (%1)").arg(page.appState ? (page.appState.hoselineActiveFavCount || 0) : 0)
                    glyph: "\uf005"
                    activeColor: t.warning
                    checked: page.filterMode === "fav"
                    onClicked: page.filterMode = (page.filterMode === "fav" ? "all" : "fav")
                    }
                    }
                }
            }

            // ────
            // TAB 1: LIVE BRANDMEISTER HOSELINE REALTIME ACTIVE TGs
            // ────
            ColumnLayout {
                Layout.fillWidth: true
                visible: page.scanNetwork === "dmr" && page.activeTab === "hoseline"
                spacing: 10

                // Empty / Loading State
                AppCard {
                    Layout.fillWidth: true
                    visible: page.filteredHoselineCalls.length === 0
                    radius: t.rMd

                    ColumnLayout {
                    // Pane children are not laid out by the parent Layout: bind the width explicitly
                    width: parent.width
                    spacing: 8

                    Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: "\uf002"
                    font.family: "FontAwesome"
                    font.pixelSize: 26
                    color: t.textMuted
                    opacity: 0.65
                    }
                    Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: !(page.appState && page.appState.hoselineConnected)
                    ? qsTr("Connecting to live activity…")
                    : (page.searchQuery !== ""
                    ? qsTr("No active talkgroups match \"%1\"").arg(page.searchQuery)
                    : qsTr("Waiting for active Talkgroup transmissions…"))
                    font.pixelSize: t.fsBody
                    color: t.text
                    wrapMode: Text.WordWrap
                    }
                    Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("Tap any active Talkgroup card to quick-switch your radio, or tap the star to pin it to your Favourites.")
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }
                    }
                }

                // Responsive Multi-Column Grid of Live Hoseline Cards
                GridLayout {
                    Layout.fillWidth: true
                    visible: liveCardsModel.count > 0
                    columns: page.gridCols
                    columnSpacing: 10
                    rowSpacing: 10

                    Repeater {
                    model: liveCardsModel

                    delegate: Rectangle {
                    id: tgCard
                    required property string tgid
                    required property string tgName
                    required property string sourceCall
                    required property string sourceName
                    required property string talkerAlias
                    required property string master
                    required property bool isLive
                    required property bool isFavourite
                    required property bool hasRecent
                    required property int durationSec
                    required property int agoSec

                    readonly property bool isFav: isFavourite
                    readonly property bool isTuned: !!(page.appState && String(page.appState.dmrtgid) === String(tgid))

                    Layout.fillWidth: true
                    Layout.preferredWidth: 100
                    Layout.minimumWidth: 0
                    implicitHeight: cardInnerCol.implicitHeight + 20
                    radius: 14
                    clip: true
                    scale: (cardTapMouse.pressed || tuneMouse.pressed) ? 0.99 : 1.0
                    color: isTuned ? t.tint(t.accent, 0.14)
                    : (isLive ? t.tint(t.success, 0.08) : (cardTapMouse.pressed ? t.surface2 : t.surface))
                    border.color: isTuned ? t.accent
                    : (isLive ? t.tint(t.success, 0.75) : t.stroke)
                    border.width: (isTuned || isLive) ? 1.5 : 1

                    MouseArea {
                    id: cardTapMouse
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                    if (page.app) {
                    page.app.quickSwitchToTalkgroup(String(tgCard.tgid), false)
                    }
                    }
                    }

                    ColumnLayout {
                    id: cardInnerCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 6

                    // Top Row: TG Badge + TG Name + Live/Ago Pill + Star Button
                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    // TG Number Badge
                    Rectangle {
                    radius: 7
                    implicitHeight: 24
                    implicitWidth: tgNumLabel.implicitWidth + 12
                    Layout.preferredWidth: implicitWidth
                    Layout.minimumWidth: implicitWidth
                    color: tgCard.isLive ? t.tint(t.success, 0.22) : t.surface3
                    border.color: tgCard.isLive ? t.success : t.stroke
                    border.width: 1

                    Row {
                    id: tgNumLabel
                    anchors.centerIn: parent
                    spacing: 5
                    Rectangle {
                    visible: tgCard.isLive
                    width: 6
                    height: 6
                    radius: 3
                    color: t.success
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                    text: "TG " + tgCard.tgid
                    font.pixelSize: t.fsSmall
                    font.bold: true
                    color: t.text
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    }
                    }

                    // Talkgroup Name (wraps to a second line before eliding)
                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    text: tgCard.tgName || qsTr("Talkgroup %1").arg(tgCard.tgid)
                    font.pixelSize: t.fsBody
                    font.bold: true
                    color: t.text
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    }

                    // Live Duration or Time Ago
                    Label {
                    text: tgCard.isLive
                    ? page.formatDuration(tgCard.durationSec)
                    : page.formatAgo(tgCard.agoSec)
                    font.pixelSize: t.fsCaption
                    font.bold: tgCard.isLive
                    font.family: (page.appState && page.appState.monoFont !== "") ? page.appState.monoFont : Qt.application.font.family
                    color: tgCard.isLive ? t.success : t.textMuted
                    }

                    // Star / Pin Favourite Button
                    Rectangle {
                    id: starBtn
                    implicitWidth: 28
                    implicitHeight: 28
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    radius: 8
                    color: tgCard.isFav ? t.tint(t.warning, 0.20) : t.surface2
                    border.color: tgCard.isFav ? t.tint(t.warning, 0.65) : t.stroke
                    border.width: 1

                    Label {
                    anchors.centerIn: parent
                    text: tgCard.isFav ? "\uf005" : "\uf006"
                    font.family: "FontAwesome"
                    font.pixelSize: 13
                    color: tgCard.isFav ? t.warning : t.textMuted
                    }

                    MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                    if (page.app) {
                    page.app.toggleFavouriteTalkgroup(String(tgCard.tgid))
                    }
                    }
                    }
                    }
                    }

                    // Bottom Row: Active Callsign + Name + TalkerAlias + Quick Tune Pill
                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 1

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: {
                    var cs = tgCard.sourceCall || ""
                    var nm = tgCard.sourceName || ""
                    if (cs === "" && nm === "") return qsTr("Active Group Call")
                    return cs + (nm !== "" ? (" • " + nm) : "")
                    }
                    font.pixelSize: t.fsSmall
                    font.bold: true
                    color: tgCard.isLive ? t.text : t.textMuted
                    elide: Text.ElideRight
                    }

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    visible: text !== ""
                    text: {
                    var parts = []
                    if (tgCard.talkerAlias && tgCard.talkerAlias !== tgCard.sourceCall) {
                    parts.push(tgCard.talkerAlias)
                    }
                    if (tgCard.master) {
                    parts.push(qsTr("Master %1").arg(tgCard.master))
                    }
                    return parts.join(" • ")
                    }
                    font.pixelSize: t.fsCaption - 1
                    color: t.textMuted
                    elide: Text.ElideRight
                    }
                    }

                    // 1-Tap Quick Switch / Tune Pill
                    Rectangle {
                    id: tunePill
                    implicitHeight: 28
                    implicitWidth: tuneRow.implicitWidth + 16
                    Layout.preferredHeight: 28
                    Layout.preferredWidth: implicitWidth
                    radius: 8
                    color: tgCard.isTuned ? t.tint(t.accent, 0.28)
                    : (tuneMouse.pressed ? t.surface3 : t.tint(t.accent, 0.16))
                    border.color: t.accent
                    border.width: 1

                    Row {
                    id: tuneRow
                    anchors.centerIn: parent
                    spacing: 5
                    Label {
                    text: tgCard.isTuned ? "\uf00c" : "\uf028"
                    font.family: "FontAwesome"
                    font.pixelSize: 11
                    color: t.accent
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                    text: page.tuneLabel(tgCard.isTuned)
                    font.pixelSize: t.fsCaption
                    font.bold: true
                    color: t.text
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    }

                    MouseArea {
                    id: tuneMouse
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                    if (page.app) {
                    page.app.quickSwitchToTalkgroup(String(tgCard.tgid), false)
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

            // ────
            // TAB 2: FAVOURITE TG SCANNER & QUICK SWITCH
            // ────
            ColumnLayout {
                Layout.fillWidth: true
                visible: page.scanNetwork === "dmr" && page.activeTab === "favourites"
                spacing: 12

                // Quick-Add Popular / Custom Favourite Talkgroups Bar
                AppCard {
                    Layout.fillWidth: true
                    radius: t.rMd

                    ColumnLayout {
                    width: parent.width
                    spacing: 8

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Label {
                    text: "\uf005"
                    font.family: "FontAwesome"
                    font.pixelSize: 14
                    color: t.warning
                    }
                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: qsTr("Pinned Favourite Talkgroups")
                    font.pixelSize: t.fsBody
                    font.bold: true
                    color: t.text
                    elide: Text.ElideRight
                    }
                    Label {
                    text: qsTr("%1 pinned").arg(page.appState && page.appState.favouriteTgids ? page.appState.favouriteTgids.length : 0)
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    }
                    }

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    AppTextField {
                    id: addFavField
                    Layout.fillWidth: true
                    Layout.minimumWidth: 80
                    placeholderText: qsTr("Enter TG ID to pin (e.g. 91, 93, 3100, 404)…")
                    inputMethodHints: Qt.ImhDigitsOnly
                    validator: RegularExpressionValidator { regularExpression: /[0-9]{0,8}/ }
                    onAccepted: addFavBtn.clicked()
                    }

                    AppButton {
                    id: addFavBtn
                    Layout.preferredHeight: t.controlHeight
                    glyph: "\uf067"
                    text: qsTr("Pin TG")
                    tone: "primary"
                    enabled: addFavField.text.trim().length > 0 && parseInt(addFavField.text.trim()) > 0
                    onClicked: {
                    var tg = addFavField.text.trim()
                    if (page.app && tg !== "") {
                    page.app.addFavouriteTalkgroup(tg)
                    addFavField.clear()
                    }
                    }
                    }
                    }
                    }
                }

                // Empty State when user has no Favourite TGs yet
                AppCard {
                    Layout.fillWidth: true
                    visible: page.filteredFavCalls.length === 0
                    radius: t.rMd

                    ColumnLayout {
                    width: parent.width
                    spacing: 10

                    Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: "\uf006"
                    font.family: "FontAwesome"
                    font.pixelSize: 26
                    color: t.warning
                    opacity: 0.8
                    }
                    Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: page.searchQuery !== ""
                    ? qsTr("No favourite talkgroups match \"%1\"").arg(page.searchQuery)
                    : qsTr("No Favourite Talkgroups pinned yet")
                    font.pixelSize: t.fsBody
                    font.bold: true
                    color: t.text
                    wrapMode: Text.WordWrap
                    }
                    Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("Pin talkgroups from Recent TGs on the Main page, star any live card on the Live tab, or tap a starter Talkgroup below:")
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }

                    // Quick starter pills (Worldwide 91, North America 93, Europe 92, USA 3100, India 404, UK 235)
                    Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    visible: page.searchQuery === ""

                    Repeater {
                    model: [
                    { tg: "91",   label: qsTr("TG 91 • World-wide") },
                    { tg: "93",   label: qsTr("TG 93 • North America") },
                    { tg: "92",   label: qsTr("TG 92 • Europe") },
                    { tg: "3100", label: qsTr("TG 3100 • USA") },
                    { tg: "404",  label: qsTr("TG 404 • India") },
                    { tg: "235",  label: qsTr("TG 235 • UK") }
                    ]
                    delegate: Rectangle {
                    required property var modelData
                    radius: 9
                    implicitHeight: 30
                    implicitWidth: starterChipRow.implicitWidth + 16
                    color: t.surface3
                    border.color: t.stroke
                    border.width: 1

                    Row {
                    id: starterChipRow
                    anchors.centerIn: parent
                    spacing: 5
                    Label {
                    text: "\uf067"
                    font.family: "FontAwesome"
                    font.pixelSize: 10
                    color: t.warning
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                    text: modelData.label
                    font.pixelSize: t.fsCaption
                    font.bold: true
                    color: t.text
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    }

                    MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (page.app) page.app.addFavouriteTalkgroup(modelData.tg)
                    }
                    }
                    }
                    }
                    }
                }

                // Responsive Grid of Favourite Talkgroups (Live ON AIR sorted first!)
                GridLayout {
                    Layout.fillWidth: true
                    visible: favCardsModel.count > 0
                    columns: page.gridCols
                    columnSpacing: 10
                    rowSpacing: 10

                    Repeater {
                    model: favCardsModel

                    delegate: Rectangle {
                    id: favCard
                    required property string tgid
                    required property string tgName
                    required property string sourceCall
                    required property string sourceName
                    required property string talkerAlias
                    required property string master
                    required property bool isLive
                    required property bool isFavourite
                    required property bool hasRecent
                    required property int durationSec
                    required property int agoSec

                    readonly property bool isTuned: !!(page.appState && String(page.appState.dmrtgid) === String(tgid))

                    Layout.fillWidth: true
                    Layout.preferredWidth: 100
                    Layout.minimumWidth: 0
                    implicitHeight: favInnerCol.implicitHeight + 22
                    radius: 14
                    clip: true
                    scale: (favCardTapMouse.pressed || favTuneMouse.pressed) ? 0.99 : 1.0
                    color: isLive ? t.tint(t.success, 0.12)
                    : (isTuned ? t.tint(t.accent, 0.14) : (favCardTapMouse.pressed ? t.surface2 : t.surface))
                    border.color: isLive ? t.success
                    : (isTuned ? t.accent : t.stroke)
                    border.width: (isLive || isTuned) ? 1.5 : 1

                    MouseArea {
                    id: favCardTapMouse
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                    if (page.app) {
                    page.app.quickSwitchToTalkgroup(String(favCard.tgid), false)
                    }
                    }
                    }

                    ColumnLayout {
                    id: favInnerCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 7

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    // TG Badge with Live Indicator
                    Rectangle {
                    radius: 7
                    implicitHeight: 24
                    implicitWidth: favTgRow.implicitWidth + 12
                    Layout.preferredWidth: implicitWidth
                    Layout.minimumWidth: implicitWidth
                    color: favCard.isLive ? t.tint(t.success, 0.25) : t.tint(t.warning, 0.16)
                    border.color: favCard.isLive ? t.success : t.tint(t.warning, 0.55)
                    border.width: 1

                    Row {
                    id: favTgRow
                    anchors.centerIn: parent
                    spacing: 5
                    Label {
                    text: favCard.isLive ? "\uf111" : "\uf005"
                    font.family: "FontAwesome"
                    font.pixelSize: 10
                    color: favCard.isLive ? t.success : t.warning
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                    text: "TG " + favCard.tgid
                    font.pixelSize: t.fsSmall
                    font.bold: true
                    color: t.text
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    }
                    }

                    // TG Name (wraps to a second line before eliding)
                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    text: favCard.tgName || qsTr("Talkgroup %1").arg(favCard.tgid)
                    font.pixelSize: t.fsBody
                    font.bold: true
                    color: t.text
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    }

                    // Status Badge (LIVE timer / Recent ago / Standby)
                    Rectangle {
                    radius: 6
                    implicitHeight: 20
                    implicitWidth: favStatusTxt.implicitWidth + 10
                    color: favCard.isLive ? t.tint(t.success, 0.20) : t.surface2
                    border.color: favCard.isLive ? t.success : t.stroke
                    border.width: 1

                    Label {
                    id: favStatusTxt
                    anchors.centerIn: parent
                    text: favCard.isLive
                    ? (qsTr("ON AIR") + " · " + page.formatDuration(favCard.durationSec))
                    : (favCard.hasRecent
                    ? page.formatAgo(favCard.agoSec)
                    : qsTr("Standby"))
                    font.pixelSize: t.fsCaption - 1
                    font.bold: favCard.isLive
                    color: favCard.isLive ? t.success : t.textMuted
                    }
                    }

                    // Unpin / Unstar button (28pt minimum tap target)
                    ToolButton {
                    implicitWidth: 30
                    implicitHeight: 30
                    padding: 0
                    text: "\uf005"
                    font.family: "FontAwesome"
                    font.pixelSize: 13
                    palette.buttonText: t.warning
                    Accessible.name: qsTr("Remove from favourites")
                    onClicked: {
                    if (page.app) {
                    page.app.removeFavouriteTalkgroup(String(favCard.tgid))
                    }
                    }
                    }
                    }

                    // Bottom Row: Active or Last Heard Callsign + 1-Tap Quick Switch Button
                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: {
                    if (favCard.isLive || favCard.hasRecent) {
                    var cs = favCard.sourceCall || ""
                    var nm = favCard.sourceName || ""
                    if (cs !== "") {
                    return (favCard.isLive ? qsTr("Talking: ") : qsTr("Last: ")) +
                    cs + (nm !== "" ? (" (" + nm + ")") : "")
                    }
                    }
                    return qsTr("Monitoring on Scan")
                    }
                    font.pixelSize: t.fsSmall
                    font.bold: favCard.isLive
                    color: favCard.isLive ? t.text : t.textMuted
                    elide: Text.ElideRight
                    }

                    // 1-Tap Quick Switch Button
                    Rectangle {
                    implicitHeight: 30
                    implicitWidth: favTuneRow.implicitWidth + 18
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: implicitWidth
                    radius: 9
                    color: favCard.isTuned ? t.tint(t.accent, 0.28)
                    : (favCard.isLive ? t.tint(t.success, 0.24)
                    : (favTuneMouse.pressed ? t.surface3 : t.tint(t.accent, 0.16)))
                    border.color: favCard.isLive && !favCard.isTuned ? t.success : t.accent
                    border.width: 1

                    Row {
                    id: favTuneRow
                    anchors.centerIn: parent
                    spacing: 5
                    Label {
                    text: favCard.isTuned ? "\uf00c" : "\uf0ec"
                    font.family: "FontAwesome"
                    font.pixelSize: 11
                    color: favCard.isLive && !favCard.isTuned ? t.success : t.accent
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                    text: page.tuneLabel(favCard.isTuned)
                    font.pixelSize: t.fsCaption
                    font.bold: true
                    color: t.text
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    }

                    MouseArea {
                    id: favTuneMouse
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                    if (page.app) {
                    page.app.quickSwitchToTalkgroup(String(favCard.tgid), false)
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

            // ────
            // FM-FUNKNETZ: active talkgroups (dashboard.fm-funknetz.de)
            // Tap = FMF mode, this TG, connect, main page. No TX (only via PTT).
            // ────
            ColumnLayout {
                Layout.fillWidth: true
                visible: page.scanNetwork === "fmf"
                spacing: 10

                AppCard {
                    Layout.fillWidth: true
                    radius: t.rMd

                    ColumnLayout {
                    width: parent.width
                    spacing: 8

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                    Layout.preferredWidth: 9
                    Layout.preferredHeight: 9
                    Layout.alignment: Qt.AlignVCenter
                    radius: 4.5
                    color: page.fmfStatus && page.fmfStatus.ok ? t.success : t.textMuted
                    }
                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: qsTr("FM-Funknetz – active talkgroups")
                    font.pixelSize: t.fsBody
                    font.bold: true
                    color: t.text
                    elide: Text.ElideRight
                    }
                    Label {
                    text: qsTr("%1 live").arg(page.fmfLiveCount)
                    font.pixelSize: t.fsCaption
                    color: page.fmfLiveCount > 0 ? t.success : t.textMuted
                    }
                    }

                    Label {
                    Layout.fillWidth: true
                    text: {
                    if (page.appState && page.appState.mode === "FMF" && page.appState.connected)
                    return qsTr("Connected: FM-Funknetz TG %1").arg(page.appState.dmrtgid || "")
                    return qsTr("Tap a talkgroup to connect in the FM-Funknetz network. Nothing is transmitted until you press PTT.")
                    }
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }

                    AppTextField {
                    Layout.fillWidth: true
                    placeholderText: qsTr("Search TG number, name or callsign…")
                    inputMethodHints: Qt.ImhNoPredictiveText
                    onTextChanged: page.fmfSearchQuery = text
                    }
                    }
                }

                // Empty / error / loading
                AppCard {
                    Layout.fillWidth: true
                    visible: page.filteredFmfTalkgroups.length === 0
                    radius: t.rMd

                    ColumnLayout {
                    width: parent.width
                    spacing: 8

                    Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: "\uf130"
                    font.family: "FontAwesome"
                    font.pixelSize: 26
                    color: t.textMuted
                    opacity: 0.65
                    }
                    Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: {
                    var st = page.fmfStatus || {}
                    if (st.error && st.error !== "") return qsTr("No live data available")
                    if (!st.ok) return qsTr("Loading live data…")
                    if (page.fmfSearchQuery !== "") return qsTr("No active talkgroup matches \"%1\"").arg(page.fmfSearchQuery)
                    return qsTr("No talkgroup is active right now.")
                    }
                    font.pixelSize: t.fsBody
                    color: t.text
                    wrapMode: Text.WordWrap
                    }
                    Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    visible: text !== ""
                    text: (page.fmfStatus && page.fmfStatus.error) ? String(page.fmfStatus.error) : ""
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    visible: fmfCardsModel.count > 0
                    columns: page.gridCols
                    columnSpacing: 10
                    rowSpacing: 10

                    Repeater {
                    model: fmfCardsModel

                    delegate: Rectangle {
                    id: fmfCard
                    required property string tg
                    required property string tgName
                    required property string call
                    required property bool isLive
                    required property int durationSec
                    required property int agoSec
                    readonly property bool isTuned: !!(page.appState && page.appState.mode === "FMF"
                    && String(page.appState.dmrtgid) === tg)

                    Layout.fillWidth: true
                    Layout.preferredWidth: 100
                    Layout.minimumWidth: 0
                    implicitHeight: fmfInnerCol.implicitHeight + 20
                    radius: 14
                    clip: true
                    scale: fmfTapMouse.pressed ? 0.99 : 1.0
                    color: isTuned ? t.tint(t.accent, 0.14)
                    : (isLive ? t.tint(t.success, 0.08) : (fmfTapMouse.pressed ? t.surface2 : t.surface))
                    border.color: isTuned ? t.accent : (isLive ? t.tint(t.success, 0.75) : t.stroke)
                    border.width: (isTuned || isLive) ? 1.5 : 1

                    MouseArea {
                    id: fmfTapMouse
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (page.app) page.app.fmfSwitchToTalkgroup(fmfCard.tg)
                    }

                    ColumnLayout {
                    id: fmfInnerCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 6

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                    radius: 7
                    implicitHeight: 24
                    implicitWidth: fmfTgLabel.implicitWidth + 12
                    Layout.preferredWidth: implicitWidth
                    Layout.minimumWidth: implicitWidth
                    color: fmfCard.isLive ? t.tint(t.success, 0.22) : t.surface3
                    border.color: fmfCard.isLive ? t.success : t.stroke
                    border.width: 1

                    Row {
                    id: fmfTgLabel
                    anchors.centerIn: parent
                    spacing: 5
                    Rectangle {
                    visible: fmfCard.isLive
                    width: 6
                    height: 6
                    radius: 3
                    color: t.success
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                    text: "TG " + fmfCard.tg
                    font.pixelSize: t.fsSmall
                    font.bold: true
                    color: t.text
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    }
                    }

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    text: fmfCard.tgName || qsTr("Talkgroup %1").arg(fmfCard.tg)
                    font.pixelSize: t.fsBody
                    font.bold: true
                    color: t.text
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    }

                    Label {
                    text: fmfCard.isLive ? page.formatDuration(fmfCard.durationSec)
                    : page.formatAgo(fmfCard.agoSec)
                    font.pixelSize: t.fsCaption
                    font.bold: fmfCard.isLive
                    font.family: (page.appState && page.appState.monoFont !== "") ? page.appState.monoFont : Qt.application.font.family
                    color: fmfCard.isLive ? t.success : t.textMuted
                    }
                    }

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: (fmfCard.isLive ? qsTr("Talking: ") : qsTr("Last: "))
                    + (fmfCard.call !== "" ? fmfCard.call : "—")
                    font.pixelSize: t.fsSmall
                    font.bold: true
                    color: fmfCard.isLive ? t.text : t.textMuted
                    elide: Text.ElideRight
                    }

                    Rectangle {
                    implicitHeight: 28
                    implicitWidth: fmfTuneRow.implicitWidth + 16
                    Layout.preferredHeight: 28
                    Layout.preferredWidth: implicitWidth
                    radius: 8
                    color: fmfCard.isTuned ? t.tint(t.accent, 0.28) : t.tint(t.accent, 0.16)
                    border.color: t.accent
                    border.width: 1

                    Row {
                    id: fmfTuneRow
                    anchors.centerIn: parent
                    spacing: 5
                    Label {
                    text: fmfCard.isTuned ? "\uf00c" : "\uf028"
                    font.family: "FontAwesome"
                    font.pixelSize: 11
                    color: t.accent
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                    text: !fmfCard.isTuned ? qsTr("Connect")
                    : ((page.appState && page.appState.connecting) ? qsTr("Connecting…")
                    : ((page.appState && page.appState.connected) ? qsTr("Connected") : qsTr("Connect")))
                    font.pixelSize: t.fsCaption
                    font.bold: true
                    color: t.text
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    }
                    }
                    }
                    }
                    }
                    }
                }
            }

            // ────
            // ECHOLINK: directory search + scan (own path, DMR/FMF untouched)
            // Tap = ECHOLINK mode, station, connect, main page. No TX (only via PTT).
            // ────
            ColumnLayout {
                Layout.fillWidth: true
                visible: page.scanNetwork === "echolink"
                spacing: 10

                AppCard {
                    Layout.fillWidth: true
                    radius: t.rMd

                    ColumnLayout {
                    width: parent.width
                    spacing: 8

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                    Layout.preferredWidth: 9
                    Layout.preferredHeight: 9
                    Layout.alignment: Qt.AlignVCenter
                    radius: 4.5
                    color: page.elStatus && page.elStatus.ok ? t.success
                    : ((page.elStatus && page.elStatus.busy) ? t.accent : t.textMuted)
                    }
                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: qsTr("EchoLink directory")
                    font.pixelSize: t.fsBody
                    font.bold: true
                    color: t.text
                    elide: Text.ElideRight
                    }
                    Label {
                    text: page.filteredElStations.length + " / " + ((page.elStatus && page.elStatus.count) | 0)
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    }
                    }

                    Label {
                    Layout.fillWidth: true
                    text: {
                    if (page.appState && page.appState.mode === "ECHOLINK" && page.appState.connected)
                    return qsTr("Connected: %1").arg(page.appState.selectedHost || "")
                    return qsTr("Tap a station to connect. Nothing is transmitted until you press PTT.")
                    }
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }

                    AppTextField {
                    Layout.fillWidth: true
                    placeholderText: qsTr("Search callsign, node number or location…")
                    inputMethodHints: Qt.ImhNoPredictiveText
                    onTextChanged: page.elSearch = text
                    }

                    Flow {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                    model: [
                    { label: qsTr("All"), value: "all" },
                    { label: qsTr("Links -L"), value: "link" },
                    { label: qsTr("Repeaters -R"), value: "repeater" },
                    { label: qsTr("Conferences"), value: "conference" },
                    { label: qsTr("Users"), value: "user" }
                    ]
                    delegate: ChipToggle {
                    required property var modelData
                    text: modelData.label
                    checked: page.elType === modelData.value
                    onClicked: page.elType = modelData.value
                    }
                    }
                    ChipToggle {
                    text: qsTr("Busy / in QSO only")
                    glyph: "\uf130"
                    checked: page.elOnlyBusy
                    activeColor: t.success
                    onClicked: page.elOnlyBusy = !page.elOnlyBusy
                    }
                    ChipToggle {
                    readonly property int favCount: (page.app && page.app.echolinkFavStore)
                    ? page.app.echolinkFavStore.favourites.length : 0
                    text: qsTr("Starred (%1)").arg(favCount)
                    glyph: "\uf005"
                    checked: page.elOnlyFavs
                    activeColor: t.warning
                    onClicked: page.elOnlyFavs = !page.elOnlyFavs
                    }
                    }

                    ToggleRow {
                    Layout.fillWidth: true
                    text: qsTr("Busy stations first")
                    description: qsTr("Uses the directory status (BUSY / in QSO) to sort the list and the scan order.")
                    checked: page.elPreferBusy
                    onToggled: function(v) { page.elPreferBusy = v }
                    }
                    }
                }

                // Scan control
                AppCard {
                    Layout.fillWidth: true
                    radius: t.rMd

                    ColumnLayout {
                    width: parent.width
                    spacing: 8

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: {
                    if (!page.elScanActive) return qsTr("Scan: steps through the filtered list")
                    if (page.elScanPaused) return qsTr("Scan paused on %1 (activity)").arg(page.elScanCall)
                    return qsTr("Scanning %1 (%2/%3) – next in %4 s")
                    .arg(page.elScanCall).arg(page.elScanIndex + 1)
                    .arg((page.elScanList || []).length).arg(Math.max(0, page.elScanRemain))
                    }
                    font.pixelSize: t.fsCaption
                    font.bold: page.elScanActive
                    color: page.elScanActive ? (page.elScanPaused ? t.success : t.accent) : t.textMuted
                    wrapMode: Text.WordWrap
                    }
                    }

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Label {
                    text: qsTr("Dwell time")
                    font.pixelSize: t.fsCaption
                    color: t.text
                    }
                    Slider {
                    Layout.fillWidth: true
                    from: 5
                    to: 60
                    stepSize: 1
                    value: page.elDwellSec
                    onMoved: page.elDwellSec = Math.round(value)
                    }
                    Label {
                    text: page.elDwellSec + " s"
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    }
                    }

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    AppButton {
                    Layout.fillWidth: true
                    visible: !page.elScanActive
                    text: qsTr("Start scan")
                    glyph: "\uf04b"
                    tone: "primary"
                    onClicked: page.elStartScan()
                    }
                    AppButton {
                    Layout.fillWidth: true
                    visible: page.elScanActive
                    text: qsTr("Next")
                    glyph: "\uf051"
                    onClicked: page.elScanNext()
                    }
                    AppButton {
                    Layout.fillWidth: true
                    visible: page.elScanActive
                    text: qsTr("Stop")
                    glyph: "\uf04d"
                    onClicked: page.elStopScan()
                    }
                    }
                    }
                }

                // Empty / error / loading / missing credentials
                AppCard {
                    Layout.fillWidth: true
                    visible: page.filteredElStations.length === 0
                    radius: t.rMd

                    ColumnLayout {
                    width: parent.width
                    spacing: 8

                    Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: {
                    var st = page.elStatus || {}
                    if (!st.hasCredentials) return qsTr("Enter your callsign and EchoLink password in Settings to load the directory.")
                    if (st.busy) return qsTr("Loading EchoLink directory…")
                    if (st.error && st.error !== "") return qsTr("EchoLink directory not available")
                    if ((st.count | 0) === 0) return qsTr("Directory not loaded yet. Tap refresh.")
                    return qsTr("No station matches the current filter.")
                    }
                    font.pixelSize: t.fsBody
                    color: t.text
                    wrapMode: Text.WordWrap
                    }
                    Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    visible: text !== ""
                    text: (page.elStatus && page.elStatus.error) ? String(page.elStatus.error)
                    : ((page.elStatus && page.elStatus.message) ? String(page.elStatus.message) : "")
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }
                    AppButton {
                    Layout.alignment: Qt.AlignHCenter
                    visible: !(page.elStatus && page.elStatus.hasCredentials)
                    text: qsTr("Settings")
                    glyph: "\uf013"
                    onClicked: if (page.app) page.app.navigate("settings")
                    }
                    }
                }

                Label {
                    Layout.fillWidth: true
                    visible: page.filteredElStations.length > page.elMaxCards
                    text: qsTr("Showing the first %1 of %2 stations. Refine the search to see more (the scan uses the full list).")
                    .arg(page.elMaxCards).arg(page.filteredElStations.length)
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                }

                GridLayout {
                    Layout.fillWidth: true
                    visible: elCardsModel.count > 0
                    columns: page.gridCols
                    columnSpacing: 10
                    rowSpacing: 10

                    Repeater {
                    model: elCardsModel

                    delegate: Rectangle {
                    id: elCard
                    required property string call
                    required property string type
                    required property string node
                    required property string description
                    required property string status
                    required property bool busy
                    required property bool isFav
                    readonly property bool isTuned: !!(page.appState && page.appState.mode === "ECHOLINK"
                    && String(page.appState.selectedHost) === call)
                    readonly property bool isScanTarget: page.elScanActive && page.elScanCall === call
                    // Red X: the last connection attempt to this station failed
                    // (UDP handshake failed). Set and cleared by App2026 (elUnreachable).
                    readonly property bool isUnreachable: !!(page.app &&
                    page.app.elUnreachable && page.app.elUnreachable[String(call).trim().toUpperCase()])

                    Layout.fillWidth: true
                    Layout.preferredWidth: 100
                    Layout.minimumWidth: 0
                    implicitHeight: elInnerCol.implicitHeight + 20
                    radius: 14
                    clip: true
                    scale: elTapMouse.pressed ? 0.99 : 1.0
                    color: (isTuned || isScanTarget) ? t.tint(t.accent, 0.14)
                    : (isUnreachable ? t.tint(t.danger, 0.10)
                    : (busy ? t.tint(t.success, 0.08) : (elTapMouse.pressed ? t.surface2 : t.surface)))
                    border.color: isUnreachable ? t.danger
                    : ((isTuned || isScanTarget) ? t.accent : (busy ? t.tint(t.success, 0.75) : t.stroke))
                    border.width: (isTuned || busy || isScanTarget || isUnreachable) ? 1.5 : 1

                    MouseArea {
                    id: elTapMouse
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                    if (!page.app) return
                    page.elStopScan()
                    page.app.echolinkConnectToStation(elCard.call, false)
                    }
                    }

                    ColumnLayout {
                    id: elInnerCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 6

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                    radius: 7
                    implicitHeight: 24
                    implicitWidth: elTypeText.implicitWidth + 12
                    Layout.preferredWidth: implicitWidth
                    Layout.minimumWidth: implicitWidth
                    color: elCard.busy ? t.tint(t.success, 0.22) : t.surface3
                    border.color: elCard.busy ? t.success : t.stroke
                    border.width: 1
                    Label {
                    id: elTypeText
                    anchors.centerIn: parent
                    text: page.elTypeLabel(elCard.type)
                    font.pixelSize: t.fsSmall
                    font.bold: true
                    color: t.text
                    }
                    }

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    text: elCard.call
                    font.pixelSize: t.fsBody
                    font.bold: true
                    color: t.text
                    elide: Text.ElideRight
                    }

                    Label {
                    visible: elCard.node !== ""
                    text: "#" + elCard.node
                    font.pixelSize: t.fsCaption
                    font.family: (page.appState && page.appState.monoFont !== "") ? page.appState.monoFont : Qt.application.font.family
                    color: t.textMuted
                    }

                    // Red X: the last connection to this station failed
                    Label {
                    visible: elCard.isUnreachable
                    text: "\uf057"
                    font.family: "FontAwesome"
                    font.pixelSize: 15
                    color: t.danger
                    Accessible.name: qsTr("Unreachable")
                    }

                    // Star: pin/remove the station as an EchoLink favourite
                    Rectangle {
                    id: elStarBtn
                    implicitWidth: 28
                    implicitHeight: 28
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    radius: 8
                    color: elCard.isFav ? t.tint(t.warning, 0.20) : t.surface2
                    border.color: elCard.isFav ? t.tint(t.warning, 0.65) : t.stroke
                    border.width: 1

                    Label {
                    anchors.centerIn: parent
                    text: elCard.isFav ? "\uf005" : "\uf006"
                    font.family: "FontAwesome"
                    font.pixelSize: 13
                    color: elCard.isFav ? t.warning : t.textMuted
                    }

                    MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                    if (page.app && typeof page.app.toggleFavouriteEchoLinkStation === "function")
                    page.app.toggleFavouriteEchoLinkStation(elCard.call)
                    }
                    }
                    }
                    }

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: elCard.description !== "" ? elCard.description : "—"
                    font.pixelSize: t.fsSmall
                    color: elCard.busy ? t.text : t.textMuted
                    elide: Text.ElideRight
                    }

                    Label {
                    visible: elCard.busy && !elCard.isUnreachable
                    text: qsTr("BUSY")
                    font.pixelSize: t.fsCaption
                    font.bold: true
                    color: t.success
                    }

                    Label {
                    text: elCard.isUnreachable ? qsTr("Unreachable")
                    : (!elCard.isTuned ? qsTr("Connect")
                    : ((page.appState && page.appState.connecting) ? qsTr("Connecting…")
                    : ((page.appState && page.appState.connected) ? qsTr("Connected") : qsTr("Connect"))))
                    font.pixelSize: t.fsCaption
                    font.bold: true
                    color: elCard.isUnreachable ? t.danger : t.accent
                    }
                    }
                    }
                    }
                    }
                }
            }
        }
    }

    // Short notice at the top of the scan page: appears when an EchoLink connection attempt
    // fails (UDP handshake failed) and hides itself after ~3.5 s.
    Rectangle {
        id: elUnreachBanner
        z: 50
        visible: opacity > 0
        opacity: (page.scanNetwork === "echolink" && page.app && page.app.elUnreachableMsg !== "") ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 250 } }
        anchors.top: parent.top
        anchors.topMargin: 12
        anchors.horizontalCenter: parent.horizontalCenter
        radius: 12
        implicitWidth: Math.min(page.width - 24, bannerRow.implicitWidth + 28)
        implicitHeight: bannerRow.implicitHeight + 16
        color: t.tint(t.danger, 0.16)
        border.color: t.danger
        border.width: 1

        Row {
            id: bannerRow
            anchors.centerIn: parent
            spacing: 8

            Label {
                text: "\uf057"
                font.family: "FontAwesome"
                font.pixelSize: 15
                color: t.danger
                anchors.verticalCenter: parent.verticalCenter
            }
            Label {
                text: page.app ? page.app.elUnreachableMsg : ""
                font.pixelSize: t.fsSmall
                font.bold: true
                color: t.text
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        // Auto-hide: resets the message after 3.5 s (in case App2026
        // has not already cleared it beforehand).
        Timer {
            interval: 3500
            running: !!(page.app && page.app.elUnreachableMsg !== "")
            onTriggered: { if (page.app) page.app.elUnreachableMsg = "" }
        }

        Accessible.role: Accessible.AlertMessage
        Accessible.name: page.app ? page.app.elUnreachableMsg : ""
    }
}