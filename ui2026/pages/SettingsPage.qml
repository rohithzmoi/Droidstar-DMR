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
import QtCore

import "../components"
import "../theme"

Page {
    id: page
    title: qsTr("Settings")
    padding: 0

    property var app: null
    property var droidstarRef: null
    property var appState: null
    property var smsManagerRef: null
    property string initialThreadKey: ""
    property var pttButtonsRef: null

    // Compatibility alias: all old symModel references now read from the aprsSymbolStore
        readonly property var symModel: (page.app && page.app.aprsSymbolStore) ? page.app.aprsSymbolStore.symbols : []

    Tokens { id: t }

    // [PC] Saved card order for MainPage and this page
        Settings {
            id: layoutSettings
            category: "LayoutArrangement"
            property string mainPageOrder: ""       // MainPage: comma-separated keys
            property string settingsPageOrder: ""   // Settings: card positions
    }

    // APRS symbol management: shared list model,
    // filled by aprsSection.loadSymbols() from the store
    ListModel { id: symListModel }

    background: Rectangle { color: t.bg }

    // Usable width inside a CollapsibleSection (outer margins + content padding)
    readonly property real formWidth: contentLayout.width - 32
    readonly property int cols3: formWidth >= 520 ? 3 : (formWidth >= 300 ? 2 : 1)
    readonly property int cols2: formWidth >= 300 ? 2 : 1
    // Password fields carry long placeholders plus a reveal button
    readonly property int colsSecrets: formWidth >= 640 ? 3 : (formWidth >= 420 ? 2 : 1)
    // Switch tiles need room for label + description + switch
    readonly property int colsToggle: formWidth >= 480 ? 2 : 1

    readonly property bool ttsAvailable: (typeof USE_FLITE !== "undefined" && USE_FLITE)

    function editState(prop, v) { if (page.appState) page.appState[prop] = v }

    function commitState(prop, setter, v) {
        if (!page.appState) return
        page.appState[prop] = v
        if (page.droidstarRef && typeof page.droidstarRef[setter] === "function") page.droidstarRef[setter](v)
    }

    function fillLocatorFromCoords() {
        var lat = parseFloat(page.appState ? page.appState.latitude : "")
        var lon = parseFloat(page.appState ? page.appState.longitude : "")
        if (isNaN(lat) || isNaN(lon)) {
            if (page.app) page.app.notify(qsTr("Please enter Latitude and Longitude first"), "", null, "warning")
            return
        }
        page.commitState("locator", "set_locator", page.maidenheadFromCoords(lat, lon))
    }

    function maidenheadFromCoords(lat, lon) {
        lon += 180.0
        lat += 90.0
        var c1 = String.fromCharCode(65 + Math.floor(lon / 20))
        var c2 = String.fromCharCode(65 + Math.floor(lat / 10))
        var c3 = String.fromCharCode(48 + Math.floor((lon % 20) / 2))
        var c4 = String.fromCharCode(48 + Math.floor(lat % 10))
        var c5 = String.fromCharCode(97 + Math.floor(((lon % 20) % 2) * 12))
        var c6 = String.fromCharCode(97 + Math.floor((lat % 1) * 24))
        return c1 + c2 + c3 + c4 + c5 + c6
    }

    readonly property var transcriptionLangList: [
        { code: "auto", label: qsTr("Auto-Detect") },
        { code: "en",   label: qsTr("English") },
        { code: "es",   label: qsTr("Spanish (Español)") },
        { code: "de",   label: qsTr("German (Deutsch)") },
        { code: "fr",   label: qsTr("French (Français)") },
        { code: "ja",   label: qsTr("Japanese (日本語)") },
        { code: "it",   label: qsTr("Italian (Italiano)") },
        { code: "pt",   label: qsTr("Portuguese (Português)") },
        { code: "ru",   label: qsTr("Russian (Русский)") },
        { code: "zh",   label: qsTr("Chinese (中文)") },
        { code: "hi",   label: qsTr("Hindi (हिन्दी)") },
        { code: "ar",   label: qsTr("Arabic (العربية)") },
        { code: "nl",   label: qsTr("Dutch (Nederlands)") },
        { code: "pl",   label: qsTr("Polish (Polski)") },
        { code: "ko",   label: qsTr("Korean (한국어)") },
        { code: "tr",   label: qsTr("Turkish (Türkçe)") }
    ]
    readonly property var transcriptionLangLabels: (function() {
        var out = []
        for (var i = 0; i < transcriptionLangList.length; i++) out.push(transcriptionLangList[i].label)
        return out
    })()
    function langLabelForCode(code) {
        var c = (code || "auto").toLowerCase()
        for (var i = 0; i < transcriptionLangList.length; i++) {
            if (transcriptionLangList[i].code === c) return transcriptionLangList[i].label
        }
        return transcriptionLangList[0].label
    }

    // Models (legacy parity)
    readonly property var essidModel: (function() {
        var ids = ["None"]
        for (var i = 0; i < 100; i++) ids.push(i.toString().padStart(2, "0"))
        return ids
    })()

    readonly property var modemFields: [
        { label: qsTr("RX Freq"),         prop: "modemRxFreq",       setter: "set_modemRxFreq" },
        { label: qsTr("TX Freq"),         prop: "modemTxFreq",       setter: "set_modemTxFreq" },
        { label: qsTr("RX Offset"),       prop: "modemRxOffset",     setter: "set_modemRxOffset" },
        { label: qsTr("TX Offset"),       prop: "modemTxOffset",     setter: "set_modemTxOffset" },
        { label: qsTr("RX DC Offset"),    prop: "modemRxDCOffset",   setter: "set_modemRxDCOffset" },
        { label: qsTr("TX DC Offset"),    prop: "modemTxDCOffset",   setter: "set_modemTxDCOffset" },
        { label: qsTr("RX Level"),        prop: "modemRxLevel",      setter: "set_modemRxLevel" },
        { label: qsTr("TX Level"),        prop: "modemTxLevel",      setter: "set_modemTxLevel" },
        { label: qsTr("RF Level"),        prop: "modemRFLevel",      setter: "set_modemRFLevel" },
        { label: qsTr("TX Delay"),        prop: "modemTxDelay",      setter: "set_modemTxDelay" },
        { label: qsTr("CWID TX Level"),   prop: "modemCWIdTxLevel",  setter: "set_modemCWIdTxLevel" },
        { label: qsTr("D-STAR TX Level"), prop: "modemDstarTxLevel", setter: "set_modemDstarTxLevel" },
        { label: qsTr("DMR TX Level"),    prop: "modemDMRTxLevel",   setter: "set_modemDMRTxLevel" },
        { label: qsTr("YSF TX Level"),    prop: "modemYSFTxLevel",   setter: "set_modemYSFTxLevel" },
        { label: qsTr("P25 TX Level"),    prop: "modemP25TxLevel",   setter: "set_modemP25TxLevel" },
        { label: qsTr("NXDN TX Level"),   prop: "modemNXDNTxLevel",  setter: "set_modemNXDNTxLevel" },
        { label: qsTr("Baud"),            prop: "modemBaud",         setter: "set_modemBaud" }
    ]

    // BrandMeister / TGIF login check (state and sheet live in App2026)
    readonly property bool hasDmrId: !!(appState && parseInt(appState.dmrid) > 0)
    readonly property var authNets: {
        var n = []
        if (appState && appState.bmPass) n.push("BM")
        if (appState && appState.tgifPass) n.push("TGIF")
        return n
    }
    function autoVerify(nets) {
        if (page.app && typeof page.app.verifyDmrAuth === "function") page.app.verifyDmrAuth(nets, true)
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: contentLayout.implicitHeight + 40
        boundsBehavior: Flickable.DragOverBounds
        ScrollIndicator.vertical: ScrollIndicator {}

        ColumnLayout {
            id: contentLayout
            x: Math.max(10, (flick.width - width) / 2)
            y: 12
            width: Math.min(flick.width - 20, t.maxContentWidth)
            spacing: 12

            // ────
            // IDENTITY
            // ────
            CollapsibleSection {
                title: qsTr("Identity")
                statusText: page.appState ? page.appState.callsign : ""
                expanded: true

                content: ColumnLayout {
                    spacing: 12

                    GridLayout {
                    Layout.fillWidth: true
                    columns: page.cols3
                    columnSpacing: 10
                    rowSpacing: 10

                    FormField {
                    Layout.columnSpan: page.cols3 === 2 ? 2 : 1
                    label: qsTr("Callsign")
                    value: page.appState ? page.appState.callsign : ""
                    uppercase: true
                    placeholderText: qsTr("e.g. W1AW")
                    validator: RegularExpressionValidator { regularExpression: /[A-Za-z0-9\/]{0,10}/ }
                    onEdited: function(v) { page.editState("callsign", v) }
                    onCommitted: function(v) { page.commitState("callsign", "set_callsign", v) }
                    }

                    FormField {
                    label: qsTr("DMR ID")
                    value: page.appState ? page.appState.dmrid : ""
                    placeholderText: qsTr("7 digits")
                    inputMethodHints: Qt.ImhDigitsOnly
                    validator: RegularExpressionValidator { regularExpression: /[0-9]{0,8}/ }
                    onEdited: function(v) { page.editState("dmrid", v) }
                    onCommitted: function(v) { page.commitState("dmrid", "set_dmrid", v); page.autoVerify(["BM", "TGIF"]) }
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 4
                    Label { text: qsTr("ESSID"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    SearchableComboSheet {
                    model: page.essidModel
                    sheetTitle: qsTr("Select ESSID")
                    currentText: page.appState ? page.appState.essid : "None"
                    onActivated: function(index, text) { page.commitState("essid", "set_essid", text) }
                    }
                    }
                    }

                    GridLayout {
                    Layout.fillWidth: true
                    columns: page.colsSecrets
                    columnSpacing: 10
                    rowSpacing: 10

                    FormField {
                    label: qsTr("BM Password")
                    value: page.appState ? page.appState.bmPass : ""
                    password: true
                    placeholderText: qsTr("Brandmeister hotspot password")
                    onEdited: function(v) { page.editState("bmPass", v) }
                    onCommitted: function(v) { page.commitState("bmPass", "set_bm_password", v); page.autoVerify(["BM"]) }
                    }
                    FormField {
                    label: qsTr("TGIF Password")
                    value: page.appState ? page.appState.tgifPass : ""
                    password: true
                    placeholderText: qsTr("TGIF hotspot password")
                    onEdited: function(v) { page.editState("tgifPass", v) }
                    onCommitted: function(v) { page.commitState("tgifPass", "set_tgif_password", v); page.autoVerify(["TGIF"]) }
                    }
                    FormField {
                    Layout.columnSpan: page.colsSecrets === 2 ? 2 : 1
                    label: qsTr("ASL Password")
                    value: page.appState ? page.appState.aslPass : ""
                    password: true
                    placeholderText: qsTr("AllStarLink portal password (IAX wt)")
                    onEdited: function(v) { page.editState("aslPass", v) }
                    onCommitted: function(v) { page.commitState("aslPass", "set_asl_password", v) }
                    }
                    }

                    // Login check for the saved BrandMeister / TGIF hotspot passwords
                    Rectangle {
                    id: authBar
                    Layout.fillWidth: true
                    visible: page.hasDmrId && page.authNets.length > 0
                    implicitHeight: 52
                    radius: 12
                    color: t.surface2
                    border.color: t.stroke
                    border.width: 1

                    readonly property var st: (page.app && page.app.authStatus) ? page.app.authStatus : ({})
                    readonly property bool checking: st.BM === "checking" || st.TGIF === "checking"

                    RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 6
                    spacing: 8

                    Label {
                    visible: authBar.width >= 330
                    text: qsTr("Login")
                    font.pixelSize: t.fsSmall
                    color: t.textMuted
                    }
                    Repeater {
                    model: page.authNets
                    delegate: Rectangle {
                    id: chip
                    required property string modelData
                    readonly property string s: authBar.st[modelData] || ""
                    readonly property color c: s === "rejected" ? t.danger
                    : s === "unreachable" ? t.warning
                    : (s === "ok" || s === "default") ? t.success : t.textMuted
                    implicitHeight: 28
                    implicitWidth: chipRow.implicitWidth + 18
                    Layout.minimumWidth: 0
                    radius: 14
                    color: t.tint(c, 0.14)
                    border.color: t.tint(c, 0.5)
                    border.width: 1
                    Row {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: 5
                    Label {
                    text: chip.modelData === "TGIF" ? "TGIF" : "BM"
                    font.pixelSize: t.fsSmall
                    font.bold: true
                    color: t.text
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    BusyIndicator {
                    visible: chip.s === "checking"
                    running: visible
                    width: 12; height: 12; padding: 0
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                    visible: chip.s !== "checking"
                    text: chip.s === "rejected" ? "\uf00d" : chip.s === "unreachable" ? "\uf071"
                    : (chip.s === "ok" || chip.s === "default") ? "\uf00c" : "\uf128"
                    font.family: "FontAwesome"
                    font.pixelSize: 11
                    color: chip.c
                    anchors.verticalCenter: parent.verticalCenter
                    }
                    }
                    MouseArea {
                    anchors.fill: parent
                    enabled: chip.s === "rejected" || chip.s === "unreachable"
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: if (page.app) page.app.showAuthSheet([chip.modelData])
                    }
                    }
                    }
                    Item { Layout.fillWidth: true }
                    AppButton {
                    text: qsTr("Verify")
                    glyph: "\uf00c"
                    busy: authBar.checking
                    enabled: !authBar.checking
                    implicitHeight: 38
                    font.pixelSize: t.fsSmall + 1
                    onClicked: {
                    // Push any half-typed password first
                    page.forceActiveFocus()
                    if (page.app) page.app.verifyDmrAuth(page.authNets, false)
                    }
                    }
                    }
                    }
                }
            }

            // ────
            // LIVE TRANSCRIPTION (Apple Neural Engine streaming or local Whisper)
            // ────
            CollapsibleSection {
                id: transcriptionSection
                readonly property bool appleSupported: !!(page.appState && page.appState.transcriptionAppleSupported)
                readonly property bool parakeetSupported: !!(page.appState && page.appState.transcriptionParakeetSupported)
                readonly property string curEngine: page.appState ? (page.appState.transcriptionEngine || "apple") : "apple"
                readonly property bool usingParakeet: parakeetSupported && (curEngine === "parakeet")
                readonly property bool usingWhisper: (!appleSupported && !usingParakeet) || (curEngine === "whisper")
                readonly property var modelSizes: ({ tiny: "~31 MB", base: "~57 MB", small: "~181 MB", turbo: "~547 MB" })
                readonly property string parakeetDisabledReason: page.appState ? (page.appState.transcriptionParakeetDisabledReason || "") : ""
                readonly property string smallDisabledReason: page.appState ? (page.appState.transcriptionSmallDisabledReason || "") : ""
                readonly property string turboDisabledReason: page.appState ? (page.appState.transcriptionTurboDisabledReason || "") : ""
                property string guardrailWarning: ""

                function showGuardrailWarning(reason) {
                    var msg = reason || qsTr("This model is disabled on your iPhone model to prevent memory crashes.")
                    transcriptionSection.guardrailWarning = msg
                    if (page.app) page.app.notify(msg, "", null, "warning")
                }

                readonly property string shortCollapsedBadge: {
                    if (!(page.appState && page.appState.transcriptionEnabled)) return qsTr("Off")
                    if (transcriptionSection.usingParakeet) return qsTr("Parakeet v3")
                    if (transcriptionSection.usingWhisper) {
                    var m = (page.appState.transcriptionModel || "base").toLowerCase()
                    var tierName = m === "turbo" ? "Turbo"
                    : (m === "small" ? "Small"
                    : (m === "tiny" ? "Tiny" : "Base"))
                    return qsTr("Whisper - %1").arg(tierName)
                    }
                    return qsTr("Apple Neural")
                }

                title: qsTr("Live Transcription")
                statusText: transcriptionSection.shortCollapsedBadge
                statusColor: (page.appState && page.appState.transcriptionEnabled) ? t.success : t.textMuted
                expanded: false

                content: ColumnLayout {
                    spacing: 12

                    ToggleRow {
                    text: qsTr("Enable Live RX Transcription")
                    description: qsTr("Transcribes incoming radio audio locally on-device with zero audio delay.")
                    checked: !!(page.appState && page.appState.transcriptionEnabled)
                    onToggled: function(on) {
                    if (page.app) page.app.setTranscriptionEnabled(on)
                    }
                    }

                    // Home page card visibility (decoupled from the engine: hiding the card never stops transcription)
                    ToggleRow {
                    text: qsTr("Show Live Captions on Home")
                    description: qsTr("Displays the Live Captions card on the main page. Transcription keeps running while the card is hidden; turn it off here to show the card again.")
                    checked: page.app ? page.app.captionsOnHome : false
                    onToggled: function(on) {
                    if (page.app) page.app.captionsOnHome = on
                    }
                    }

                    ToggleRow {
                    text: qsTr("Save Transcripts to QSO Log")
                    description: qsTr("Stores each finished over's transcript with its QSO entry. Applies to every engine and model.")
                    checked: !!(page.appState && page.appState.transcriptionLogEnabled)
                    onToggled: function(on) {
                    if (page.app) page.app.setTranscriptionLogEnabled(on)
                    }
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    visible: transcriptionSection.appleSupported
                    spacing: 4
                    Label { text: qsTr("Recognition Engine"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    SegmentedControl {
                    options: transcriptionSection.parakeetSupported
                    ? [
                    { label: qsTr("Apple Neural"), value: "apple" },
                    {
                    label: qsTr("Parakeet v3"),
                    value: "parakeet",
                    disabled: transcriptionSection.parakeetDisabledReason !== "",
                    disabledReason: transcriptionSection.parakeetDisabledReason
                    },
                    { label: qsTr("Whisper AI"), value: "whisper" }
                    ]
                    : [
                    { label: qsTr("Apple Neural"), value: "apple" },
                    { label: qsTr("Whisper AI"), value: "whisper" }
                    ]
                    currentValue: transcriptionSection.curEngine
                    onSelected: function(value) {
                    transcriptionSection.guardrailWarning = ""
                    if (page.app) page.app.setTranscriptionEngine(value)
                    }
                    onDisabledSelected: function(value, reason) {
                    transcriptionSection.showGuardrailWarning(reason)
                    }
                    }
                    Label {
                    Layout.fillWidth: true
                    text: transcriptionSection.usingParakeet
                    ? qsTr("NVIDIA Parakeet TDT 0.6B v3 (~640 MB INT8 transducer). Auto-detects 25 European languages (EN, ES, IT, DE, FR, PT, NL, PL, RU, UK, etc.) with frame-aligned NATO phonetic & Ham Q-code decoding.")
                    : (transcriptionSection.usingWhisper
                    ? qsTr("Local multilingual Whisper AI (99 languages + Auto-Detect with NATO phonetic & Ham Q-code decoding). Turbo (~547 MB) and Small (~181 MB) are most accurate on muffled DMR audio.")
                    : qsTr("Uses Apple's built-in iOS Speech Recognition (Whisper & Parakeet are disabled & unloaded). Supports English, Spanish, Italian, German, French, and 10+ languages."))
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }
                    }

                    GridLayout {
                    Layout.fillWidth: true
                    columns: (transcriptionSection.usingWhisper && page.formWidth >= 520) ? 2 : 1
                    columnSpacing: 10
                    rowSpacing: 10

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 4
                    Label { text: qsTr("Spoken Language"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    SearchableComboSheet {
                    model: page.transcriptionLangLabels
                    currentText: page.langLabelForCode(page.appState ? page.appState.transcriptionLanguage : "auto")
                    sheetTitle: qsTr("Transcription Language")
                    searchable: true
                    onActivated: function(index) {
                    if (index >= 0 && index < page.transcriptionLangList.length && page.app) {
                    page.app.setTranscriptionLanguage(page.transcriptionLangList[index].code)
                    }
                    }
                    }
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    visible: transcriptionSection.usingWhisper
                    spacing: 4
                    Label { text: qsTr("Multilingual Whisper Model"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    SegmentedControl {
                    options: [
                    { label: qsTr("Tiny"), value: "tiny" },
                    { label: qsTr("Base"), value: "base" },
                    {
                    label: qsTr("Small"),
                    value: "small",
                    disabled: transcriptionSection.smallDisabledReason !== "",
                    disabledReason: transcriptionSection.smallDisabledReason
                    },
                    {
                    label: qsTr("Turbo"),
                    value: "turbo",
                    disabled: transcriptionSection.turboDisabledReason !== "",
                    disabledReason: transcriptionSection.turboDisabledReason
                    }
                    ]
                    currentValue: page.appState ? page.appState.transcriptionModel : "base"
                    onSelected: function(value) {
                    transcriptionSection.guardrailWarning = ""
                    if (page.app) page.app.setTranscriptionModel(value)
                    }
                    onDisabledSelected: function(value, reason) {
                    transcriptionSection.showGuardrailWarning(reason)
                    }
                    }
                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: {
                    var tier = page.appState ? page.appState.transcriptionModel : "base"
                    var name = page.appState ? page.appState.transcriptionModelName : ""
                    return qsTr("Whisper - %1").arg(name || tier) + " • " + (transcriptionSection.modelSizes[tier] || "")
                    }
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    elide: Text.ElideRight
                    }
                    }
                    }

                    GridLayout {
                    Layout.fillWidth: true
                    columns: (page.formWidth >= 440 || !downloadModelBtn.visible) ? 2 : 1
                    columnSpacing: 10
                    rowSpacing: 8

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: qsTr("Status: %1").arg(page.appState ? page.appState.transcriptionStatus : qsTr("Off"))
                    font.pixelSize: t.fsSmall
                    color: (page.appState && page.appState.transcriptionModelReady) ? t.success : t.textMuted
                    wrapMode: Text.WordWrap
                    }

                    AppButton {
                    id: downloadModelBtn
                    visible: (transcriptionSection.usingWhisper || transcriptionSection.usingParakeet) &&
                    !(page.appState && page.appState.transcriptionModelReady) &&
                    !(page.appState && page.appState.transcriptionDownloading)
                    Layout.fillWidth: page.formWidth < 440
                    text: qsTr("Download Model")
                    glyph: "\uf019"
                    tone: "primary"
                    onClicked: if (page.app) page.app.downloadTranscriptionModel()
                    }
                    }

                    // Dynamic device guardrail warning banner (shown when a disabled model is clicked)
                    Rectangle {
                    Layout.fillWidth: true
                    visible: transcriptionSection.guardrailWarning !== ""
                    implicitHeight: guardrailRow.implicitHeight + 16
                    radius: 10
                    clip: true
                    color: t.tint(t.warning, 0.14)
                    border.color: t.tint(t.warning, 0.55)
                    border.width: 1

                    RowLayout {
                    id: guardrailRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 8
                    spacing: 8

                    Label {
                    text: "\uf071"
                    font.family: "FontAwesome"
                    font.pixelSize: 13
                    color: t.warning
                    Layout.alignment: Qt.AlignTop
                    }

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: transcriptionSection.guardrailWarning
                    font.pixelSize: t.fsCaption
                    color: t.text
                    wrapMode: Text.WordWrap
                    }

                    ToolButton {
                    implicitWidth: 22
                    implicitHeight: 22
                    padding: 0
                    text: "\uf00d"
                    font.family: "FontAwesome"
                    font.pixelSize: 10
                    Accessible.name: qsTr("Dismiss warning")
                    onClicked: transcriptionSection.guardrailWarning = ""
                    }
                    }
                    }

                    // Active parallel / queued model downloads list (persists across engine switches & tab changes)
                    ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    visible: !!(page.appState && page.appState.transcriptionActiveDownloads &&
                    page.appState.transcriptionActiveDownloads.length > 0)

                    Repeater {
                    model: page.appState ? page.appState.transcriptionActiveDownloads : []
                    delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: dlItemCol.implicitHeight + 14
                    radius: 10
                    clip: true
                    color: t.surface3
                    border.color: t.stroke
                    border.width: 1

                    ColumnLayout {
                    id: dlItemCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 7
                    spacing: 5

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: qsTr("Downloading %1 (%2%)…")
                    .arg(modelData.label || modelData.key || "")
                    .arg(modelData.percent !== undefined ? modelData.percent : 0)
                    font.pixelSize: t.fsCaption
                    font.bold: true
                    color: t.text
                    elide: Text.ElideRight
                    }

                    ToolButton {
                    implicitWidth: 24
                    implicitHeight: 24
                    padding: 0
                    text: "\uf00d"
                    font.family: "FontAwesome"
                    font.pixelSize: 11
                    Accessible.name: qsTr("Cancel download")
                    onClicked: {
                    if (page.app && modelData.key) {
                    page.app.cancelTranscriptionDownload(modelData.key)
                    }
                    }
                    }
                    }

                    Rectangle {
                    Layout.fillWidth: true
                    height: 5
                    radius: 2.5
                    color: t.surface2

                    Rectangle {
                    width: parent.width * Math.max(0.03, Math.min(1.0, modelData.progress || 0))
                    height: parent.height
                    radius: 2.5
                    color: t.accent
                    Behavior on width { NumberAnimation { duration: t.durFast } }
                    }
                    }
                    }
                    }
                    }
                    }
                }
            }

            // ────
            // QSO REPLAY
            // ────
            CollapsibleSection {
                id: replaySection
                readonly property bool on: !!(page.appState && page.appState.replayEnabled)
                readonly property var budgetOptions: [50, 100, 250, 500]
                readonly property bool customBudget: page.appState ? budgetOptions.indexOf(page.appState.replayStorageMb) < 0 : false

                title: qsTr("QSO Replay")
                statusText: on
                    ? ((page.appState && page.app && page.appState.replayCount > 0)
                    ? qsTr("On · %1").arg(page.app.formatReplayBytes(page.appState.replayUsedBytes))
                    : qsTr("On"))
                    : qsTr("Off")
                statusColor: on ? t.success : t.textMuted
                expanded: false

                content: ColumnLayout {
                    spacing: 12

                    ToggleRow {
                    text: qsTr("QSO Replay")
                    description: qsTr("Keeps a replay of every received over with its QSO log entry, so you can listen again any time. Replays stay on this device: never exported, shared or backed up.")
                    checked: replaySection.on
                    activeColor: t.success
                    onToggled: function(on) { if (page.app) page.app.setReplayEnabled(on) }
                    }

                    ToggleRow {
                    text: qsTr("Replay my own transmissions")
                    description: (page.appState && page.appState.disableSelfLog)
                    ? qsTr("Turn off \"Exclude my own transmissions\" in the QSO log settings to record your TX.")
                    : qsTr("Also keeps a replay of each over you transmit, logged under your callsign.")
                    enabled: replaySection.on && !!(page.appState && !page.appState.disableSelfLog)
                    checked: !!(page.appState && page.appState.replayRecordTx)
                    activeColor: t.success
                    onToggled: function(on) { if (page.app) page.app.setReplayRecordTx(on) }
                    }

                    // Storage budget: oldest replays are removed first once it is reached
                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 6

                    Label { text: qsTr("Storage budget"); font.pixelSize: t.fsCaption; color: t.textMuted }

                    GridLayout {
                    Layout.fillWidth: true
                    columns: page.colsToggle === 2 ? 4 : 2
                    columnSpacing: 8
                    rowSpacing: 8
                    Repeater {
                    model: replaySection.budgetOptions
                    delegate: ChipToggle {
                    required property int modelData
                    Layout.fillWidth: true
                    text: qsTr("%1 MB · %2").arg(modelData).arg(page.app ? page.app.replayHoursText(modelData) : "")
                    checked: !!(page.appState && page.appState.replayStorageMb === modelData)
                    activeColor: t.success
                    onClicked: {
                    if (page.app) page.app.setReplayStorageMb(modelData)
                    customBudgetField.text = ""
                    }
                    }
                    }
                    }

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: qsTr("Custom (50–2000 MB)")
                    font.pixelSize: t.fsSmall
                    color: t.text
                    wrapMode: Text.WordWrap
                    }
                    Label {
                    visible: customBudgetField.text !== "" && page.app
                    text: page.app ? page.app.replayHoursText(parseInt(customBudgetField.text) || 0) : ""
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    }
                    AppTextField {
                    id: customBudgetField
                    Layout.preferredWidth: 96
                    inputMethodHints: Qt.ImhDigitsOnly
                    horizontalAlignment: TextInput.AlignHCenter
                    validator: IntValidator { bottom: 50; top: 2000 }
                    placeholderText: qsTr("MB")
                    Component.onCompleted: if (replaySection.customBudget && page.appState) text = "" + page.appState.replayStorageMb
                    Connections {
                    target: page.appState
                    function onReplayStorageMbChanged() {
                    if (!customBudgetField.activeFocus)
                    customBudgetField.text = replaySection.customBudget ? ("" + page.appState.replayStorageMb) : ""
                    }
                    }
                    function commit() {
                    var n = parseInt(text || "0")
                    if (isNaN(n) || n <= 0) { text = ""; return }
                    n = Math.max(50, Math.min(2000, n))
                    if (page.app) page.app.setReplayStorageMb(n)
                    text = replaySection.budgetOptions.indexOf(n) < 0 ? ("" + n) : ""
                    }
                    onAccepted: { commit(); focus = false }
                    onEditingFinished: commit()
                    Label { text: qsTr("Beacon interval when moving (seconds)"); color: t.textMuted; font.pixelSize: t.fsSmall }
                    AppTextField {
                    Layout.fillWidth: true
                    placeholderText: "20"
                    inputMethodHints: Qt.ImhDigitsOnly
                    Component.onCompleted: if (aprsSection.ap) text = String(aprsSection.ap.beaconMoveIntervalSec)
                    onEditingFinished: {
                    if (!aprsSection.ap) return
                    var v = parseInt(text)
                    if (!isNaN(v)) aprsSection.ap.beaconMoveIntervalSec = v
                    }
                    }
                    }
                    }

                    Label {
                    Layout.fillWidth: true
                    text: (page.appState && page.app)
                    ? (page.appState.replayCount === 0
                    ? qsTr("No replays stored yet.")
                    : qsTr("Using %1 · %2 replays · %3 left")
                    .arg(page.app.formatReplayBytes(page.appState.replayUsedBytes))
                    .arg(page.appState.replayCount)
                    .arg(page.app.replayHoursText(Math.max(0, page.appState.replayStorageMb - page.appState.replayUsedBytes / 1048576))))
                    : ""
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }

                    Label {
                    Layout.fillWidth: true
                    visible: !!(page.appState && page.appState.replayLastError !== "" && replaySection.on)
                    text: page.appState ? page.appState.replayLastError : ""
                    font.pixelSize: t.fsCaption
                    color: t.warning
                    wrapMode: Text.WordWrap
                    }
                    }

                    AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Clear all replays")
                    glyph: "\uf1f8"
                    tone: "danger"
                    enabled: !!(page.appState && page.appState.replayCount > 0)
                    onClicked: confirmClearReplaysDialog.open()
                    }
                }
            }

            CollapsibleSection {
                title: qsTr("Audio & Devices")
                expanded: false

                content: ColumnLayout {
                    spacing: 12

                    GridLayout {
                    Layout.fillWidth: true
                    columns: page.cols2
                    columnSpacing: 10
                    rowSpacing: 10

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 4
                    Label { text: qsTr("Playback"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    SearchableComboSheet {
                    model: page.appState ? page.appState.playbacksModel : []
                    currentText: page.appState ? page.appState.playback : ""
                    sheetTitle: qsTr("Playback device")
                    onActivated: function(index, text) {
                    page.appState.playback = text
                    page.droidstarRef.setPlaybackDevice(text)
                    page.droidstarRef.set_playback(text)
                    }
                    }
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 4
                    Label { text: qsTr("Capture"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    SearchableComboSheet {
                    model: page.appState ? page.appState.capturesModel : []
                    currentText: page.appState ? page.appState.capture : ""
                    sheetTitle: qsTr("Capture device")
                    onActivated: function(index, text) {
                    page.appState.capture = text
                    page.droidstarRef.setCaptureDevice(text)
                    page.droidstarRef.set_capture(text)
                    }
                    }
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 4
                    Label { text: qsTr("Vocoder"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    SearchableComboSheet {
                    model: page.appState ? page.appState.vocodersModel : []
                    currentText: page.appState ? page.appState.vocoder : ""
                    sheetTitle: qsTr("Vocoder")
                    enabled: !(page.appState && (page.appState.connected || page.appState.connecting))
                    onActivated: function(index, text) {
                    page.appState.vocoder = text
                    page.droidstarRef.set_vocoder(text)
                    }
                    }
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 4
                    Label { text: qsTr("Modem"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    SearchableComboSheet {
                    model: page.appState ? page.appState.modemsModel : []
                    currentText: page.appState ? page.appState.modem : ""
                    sheetTitle: qsTr("Modem")
                    enabled: !(page.appState && (page.appState.connected || page.appState.connecting))
                    onActivated: function(index, text) {
                    page.appState.modem = text
                    page.droidstarRef.set_modem(text)
                    }
                    }
                    }
                    }

                    Label {
                    Layout.fillWidth: true
                    visible: !!(page.appState && (page.appState.connected || page.appState.connecting))
                    text: qsTr("Vocoder and modem are applied when connecting. Disconnect to change them.")
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }

                    AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Rescan devices")
                    glyph: "\uf021"
                    onClicked: {
                    if (!page.app) return
                    page.app.refreshAudioDevices()
                    page.app.refreshSerialDevices()
                    page.app.notify(qsTr("Device list refreshed"), "", null, "success")
                    }
                    }

                    GridLayout {
                    Layout.fillWidth: true
                    columns: page.colsToggle
                    columnSpacing: 10
                    rowSpacing: 10

                    ToggleRow {
                    Layout.columnSpan: page.colsToggle
                    text: qsTr("Extended level meter")
                    description: qsTr("Shows the larger needle meter with dBFS value and peak hold on the main page. When off, the compact bar meter is used.")
                    checked: page.app ? page.app.extendedMeter : false
                    onToggled: function(on) {
                    if (page.app) page.app.extendedMeter = on
                    }
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.columnSpan: page.colsToggle
                    spacing: 4
                    RowLayout {
                    Layout.fillWidth: true
                    Label {
                    Layout.fillWidth: true
                    text: qsTr("Speaker Clean Pre-Amp (Post-Processing Gain)")
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    }
                    Label {
                    text: (Math.round(settingsPreampSlider.value) > 0 ? "+" : "") + Math.round(settingsPreampSlider.value) + " dB"
                    font.pixelSize: t.fsCaption
                    font.bold: true
                    color: (settingsPreampSlider.value > 0) ? t.accent : t.textMuted
                    }
                    }
                    Slider {
                    id: settingsPreampSlider
                    Layout.fillWidth: true
                    from: 0
                    to: 24
                    stepSize: 1
                    value: page.appState ? page.appState.spkPreampDb : 6
                    onMoved: if (page.app) page.app.setSpkPreampDb(value)
                    onValueChanged: if (pressed && page.app) page.app.setSpkPreampDb(value)
                    }
                    }

                    ToggleRow {

                    text: qsTr("Software TX (built-in vocoder)")
                    description: qsTr("Encodes your microphone audio with the built-in software vocoder when transmitting. Keep enabled unless an external USB hardware vocoder is plugged in.")
                    checked: !!(page.appState && page.appState.swtx)
                    onToggled: function(on) { if (page.app) page.app.setSwtx(on) }
                    }

                    ToggleRow {
                    text: qsTr("Software RX (built-in vocoder)")
                    description: qsTr("Decodes incoming digital voice streams with the built-in software vocoder. Keep enabled unless an external USB hardware vocoder is plugged in.")
                    checked: !!(page.appState && page.appState.swrx)
                    onToggled: function(on) { if (page.app) page.app.setSwrx(on) }
                    }

                    ToggleRow {
                    text: qsTr("Auto Gain Control (AGC)")
                    description: qsTr("Automatically balances quiet and loud stations to a comfortable listening volume and keeps background noise down during pauses.")
                    checked: !!(page.appState && page.appState.agc)
                    onToggled: function(on) { if (page.app) page.app.setAgc(on) }
                    }

                    ToggleRow {
                    Layout.columnSpan: page.colsToggle
                    text: qsTr("RX Clarity & Light Noise Reduction")
                    description: qsTr("Applies zero latency dynamic de-hissing, soft inter-word noise reduction, and gentle vocal clarity to incoming received audio")
                    checked: !!(page.appState && page.appState.rxClean)
                    onToggled: function(on) { if (page.app) page.app.setRxClean(on) }
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.columnSpan: page.colsToggle
                    spacing: 4
                    Label { text: qsTr("TX Mic Noise Reduction"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    SegmentedControl {
                    options: [
                    { label: qsTr("Off"), value: 0 },
                    { label: qsTr("Natural Gate"), value: 1 },
                    { label: qsTr("Neural AI"), value: 2 }
                    ]
                    currentValue: page.appState ? page.appState.noiseReductionMode : 2
                    onSelected: function(value) { if (page.app) page.app.setNoiseReductionMode(value) }
                    }
                    }

                    ToggleRow {
                    text: qsTr("TX HD Voice Clarity")
                    description: qsTr("Shapes outgoing microphone vocal presence and removes muddiness")
                    checked: !!(page.appState && page.appState.hdUpscale)
                    onToggled: function(on) { if (page.app) page.app.setHdUpscale(on) }
                    }
                    ToggleRow {
                    text: qsTr("TX Mic Leveler & Gate")
                    description: qsTr("Gates background noise between words and keeps your transmit voice level steady")
                    checked: !!(page.appState && page.appState.txEnhance)
                    onToggled: function(on) { if (page.app) page.app.setTxEnhance(on) }
                    }
                    ToggleRow {
                    text: qsTr("MMDVM Direct")
                    description: qsTr("M17 only")
                    checked: !!(page.appState && page.appState.mmdvmDirect)
                    onToggled: function(on) {
                    page.appState.mmdvmDirect = on
                    page.droidstarRef.set_mmdvm_direct(on)
                    }
                    }
                    ToggleRow {
                    text: qsTr("Debug")
                    description: qsTr("Verbose protocol log")
                    activeColor: t.warning
                    checked: !!(page.appState && page.appState.debug)
                    onToggled: function(on) {
                    page.appState.debug = on
                    page.droidstarRef.set_debug(on)
                    }
                    }
                    }

                    Label {
                    Layout.fillWidth: true
                    text: page.appState ? page.appState.ambestatus : ""
                    color: t.textMuted
                    font.pixelSize: t.fsSmall
                    wrapMode: Text.WordWrap
                    visible: text !== ""
                    }
                    Label {
                    Layout.fillWidth: true
                    text: page.appState ? page.appState.mmdvmstatus : ""
                    color: t.textMuted
                    font.pixelSize: t.fsSmall
                    wrapMode: Text.WordWrap
                    visible: text !== ""
                    }
                }
            }

            // ────
            // D-STAR / ROUTING
            // ────
            CollapsibleSection {
                title: qsTr("D-STAR / Routing")
                expanded: false

                content: ColumnLayout {
                    spacing: 12

                    GridLayout {
                    Layout.fillWidth: true
                    columns: page.cols2
                    columnSpacing: 10
                    rowSpacing: 10

                    Repeater {
                    model: [
                    { label: "MYCALL", prop: "mycall", setter: "set_mycall" },
                    { label: "URCALL", prop: "urcall", setter: "set_urcall" },
                    { label: "RPTR1",  prop: "rptr1",  setter: "set_rptr1" },
                    { label: "RPTR2",  prop: "rptr2",  setter: "set_rptr2" }
                    ]
                    delegate: FormField {
                    required property var modelData
                    label: modelData.label
                    value: page.appState ? page.appState[modelData.prop] : ""
                    uppercase: true
                    maximumLength: 8
                    onEdited: function(v) { page.editState(modelData.prop, v) }
                    onCommitted: function(v) { page.commitState(modelData.prop, modelData.setter, v) }
                    }
                    }
                    }

                    FormField {
                    label: qsTr("User Text")
                    value: page.appState ? page.appState.usrtxt : ""
                    maximumLength: 20
                    placeholderText: qsTr("Up to 20 characters")
                    onEdited: function(v) { page.editState("usrtxt", v) }
                    onCommitted: function(v) { page.commitState("usrtxt", "set_usrtxt", v) }
                    }
                }   // end of content
            }       // end of CollapsibleSection "D-STAR / Routing"

            // ────
            // PROFILE
            // ────
            CollapsibleSection {
                title: qsTr("Profile / Location")
                expanded: false

                content: ColumnLayout {
                    spacing: 12

                    GridLayout {
                    Layout.fillWidth: true
                    columns: page.cols2
                    columnSpacing: 10
                    rowSpacing: 10

                    FormField {
                    label: qsTr("Latitude")
                    value: page.appState ? page.appState.latitude : ""
                    placeholderText: qsTr("e.g. 40.7128")
                    inputMethodHints: Qt.ImhFormattedNumbersOnly
                    validator: RegularExpressionValidator { regularExpression: /-?[0-9]{0,2}(\.[0-9]{0,6})?/ }
                    onEdited: function(v) { page.editState("latitude", v) }
                    onCommitted: function(v) { page.commitState("latitude", "set_latitude", v) }
                    }
                    FormField {
                    label: qsTr("Longitude")
                    value: page.appState ? page.appState.longitude : ""
                    placeholderText: qsTr("e.g. -74.0060")
                    inputMethodHints: Qt.ImhFormattedNumbersOnly
                    validator: RegularExpressionValidator { regularExpression: /-?[0-9]{0,3}(\.[0-9]{0,6})?/ }
                    onEdited: function(v) { page.editState("longitude", v) }
                    onCommitted: function(v) { page.commitState("longitude", "set_longitude", v) }
                    }
                    FormField {
                    label: qsTr("Location")
                    value: page.appState ? page.appState.location : ""
                    placeholderText: qsTr("City, State/Country")
                    onEdited: function(v) { page.editState("location", v) }
                    onCommitted: function(v) { page.commitState("location", "set_location", v) }
                    }
                    FormField {
                    label: qsTr("Description")
                    value: page.appState ? page.appState.description : ""
                    onEdited: function(v) { page.editState("description", v) }
                    onCommitted: function(v) { page.commitState("description", "set_description", v) }
                    }
                    FormField {
                    Layout.columnSpan: page.cols2
                    label: qsTr("URL")
                    value: page.appState ? page.appState.url : ""
                    placeholderText: qsTr("https://…")
                    inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase
                    onEdited: function(v) { page.editState("url", v) }
                    onCommitted: function(v) { page.commitState("url", "set_url", v) }
                    }
                    FormField {
                    label: qsTr("Software ID")
                    value: page.appState ? page.appState.swid : ""
                    onEdited: function(v) { page.editState("swid", v) }
                    onCommitted: function(v) { page.commitState("swid", "set_swid", v) }
                    }
                    FormField {
                    label: qsTr("Package ID")
                    value: page.appState ? page.appState.pkgid : ""
                    onEdited: function(v) { page.editState("pkgid", v) }
                    onCommitted: function(v) { page.commitState("pkgid", "set_pkgid", v) }
                    }
                    FormField {
                    label: qsTr("Locator")
                    value: page.appState ? page.appState.locator : ""
                    uppercase: true
                    maximumLength: 8
                    placeholderText: qsTr("e.g. JO40AB")
                    validator: RegularExpressionValidator { regularExpression: /[A-Xa-x0-9]{0,8}/ }
                    onEdited: function(v) { page.editState("locator", v) }
                    onCommitted: function(v) { page.commitState("locator", "set_locator", v) }
                    }
                    }

                    AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Calculate locator from coordinates")
                    glyph: "\uf0ac"
                    onClicked: page.fillLocatorFromCoords()
                    }
                }   // end of content
            }       // end of CollapsibleSection "Profile / Location"

            // ────
            // DMR / TX OPTIONS
            // ────
            CollapsibleSection {
                title: qsTr("DMR / TX Options")
                expanded: false

                content: ColumnLayout {
                    spacing: 12

                    ToggleRow {
                    text: qsTr("BrandMeister ODTP (Instant TG Switch)")
                    description: qsTr("Uses Open DMR Terminal Protocol (UDP 54006) on BrandMeister masters to switch and scan talkgroups instantly without keying TX")
                    checked: !!(page.appState && page.appState.bmOdtp)
                    onToggled: function(on) {
                    page.appState.bmOdtp = on
                    if (page.droidstarRef && typeof page.droidstarRef.set_bm_odtp === "function") {
                    page.droidstarRef.set_bm_odtp(on)
                    }
                    }
                    }

                    Rectangle { Layout.fillWidth: true; height: 1; color: t.stroke }

                    ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Label {
                    text: qsTr("DMR Messaging Format")
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    }
                    SearchableComboSheet {
                    Layout.fillWidth: true
                    model: [
                    qsTr("Motorola M-SMS"),
                    qsTr("AnyTone / DMR Standard (UTF-16LE)"),
                    qsTr("ETSI Standard (UTF-16BE)"),
                    qsTr("Chinese / Hytera Short Data")
                    ]
                    currentText: {
                    var i = page.smsManagerRef ? page.smsManagerRef.defaultFormat : 0
                    return model[Math.max(0, Math.min(model.length - 1, i))]
                    }
                    sheetTitle: qsTr("Default HomeBrew SMS Format")
                    searchable: false
                    onActivated: function(index) {
                    if (page.smsManagerRef) page.smsManagerRef.defaultFormat = index
                    }
                    }
                    Label {
                    Layout.fillWidth: true
                    text: qsTr("BrandMeister ODTP automatically translates messages for the recipient's radio. This format is used for HomeBrew, TGIF, FreeDMR, and ODTP fallback.")
                    color: t.textMuted
                    font.pixelSize: t.fsCaption
                    wrapMode: Text.WordWrap
                    }
                    ToggleRow {
                    visible: page.smsManagerRef !== null
                    text: qsTr("CSBK Radio Wake-up Preamble")
                    description: qsTr("Recommended. Sends three preamble blocks before HomeBrew SMS so sleeping handheld radios can synchronize.")
                    checked: page.smsManagerRef ? page.smsManagerRef.sendPreambleCsbk : true
                    onToggled: function(on) {
                    if (page.smsManagerRef) page.smsManagerRef.sendPreambleCsbk = on
                    }
                    }
                    }

                    GridLayout {
                    Layout.fillWidth: true
                    columns: page.cols2
                    columnSpacing: 10
                    rowSpacing: 10

                    FormField {
                    label: qsTr("DMR Options")
                    value: page.appState ? page.appState.dmrOptions : ""
                    placeholderText: qsTr("Options string")
                    inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                    onEdited: function(v) { page.editState("dmrOptions", v) }
                    onCommitted: function(v) { page.commitState("dmrOptions", "set_dmr_options", v) }
                    }
                    FormField {
                    label: qsTr("TX Time-out (seconds, 0 = off)")
                    value: page.appState ? page.appState.txTimeout : ""
                    inputMethodHints: Qt.ImhDigitsOnly
                    validator: RegularExpressionValidator { regularExpression: /[0-9]{0,4}/ }
                    onEdited: function(v) { page.editState("txTimeout", v) }
                    onCommitted: function(v) { page.commitState("txTimeout", "set_txtimeout", v === "" ? "0" : v) }
                    }
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Label { text: qsTr("M17 / YSF Rate"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    SegmentedControl {
                    options: [
                    { label: qsTr("Voice Full"), value: true },
                    { label: qsTr("Voice + Data"), value: false }
                    ]
                    currentValue: page.appState ? page.appState.m17VoiceFull : true
                    onSelected: function(value) { if (page.app) page.app.setM17VoiceFull(value) }
                    }
                    }
                }   // end of content
            }       // end of CollapsibleSection "DMR / TX Options"

            // ────
            // NETWORK
            // ────
            CollapsibleSection {
                title: qsTr("Network")
                expanded: false

                content: ColumnLayout {
                    spacing: 12

                    GridLayout {
                    Layout.fillWidth: true
                    columns: page.colsToggle
                    columnSpacing: 10
                    rowSpacing: 10

                    ToggleRow {
                    text: qsTr("IPv6")
                    description: qsTr("Prefer IPv6 hosts when available")
                    checked: !!(page.appState && page.appState.ipv6)
                    onToggled: function(on) {
                    page.appState.ipv6 = on
                    page.droidstarRef.set_ipv6(on)
                    }
                    }
                    ToggleRow {
                    text: qsTr("XRF → REF")
                    description: qsTr("Use REF protocol for XRF reflectors")
                    checked: !!(page.appState && page.appState.xrf2ref)
                    onToggled: function(on) {
                    page.appState.xrf2ref = on
                    page.droidstarRef.set_xrf2ref(on)
                    }
                    }
                    ToggleRow {
                    Layout.columnSpan: page.colsToggle
                    text: qsTr("Toggle TX Mode")
                    description: qsTr("Tap once to start and again to stop, instead of hold-to-talk")
                    checked: !!(page.appState && page.appState.toggleTx)
                    onToggled: function(on) {
                    if (page.appState.txActive && page.app) {
                    if (page.appState.toggleTx) page.app.txSet(false)
                    else page.app.txRelease()
                    }
                    page.appState.toggleTx = on
                    page.droidstarRef.set_toggletx(on)
                    }
                    }
                    }
                }   // end of content ColumnLayout
            }       // end of CollapsibleSection "Network"

            // ────
            // FMF LOGIN (separate expandable tile: login details + additional hosts)
            // ────
            CollapsibleSection {
                title: qsTr("FMF Login")
                expanded: false

                content: ColumnLayout {
                    spacing: 12

                    // ── FM-Funknetz login details ──
                    Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: fmfCard.implicitHeight + 24
                    radius: 12
                    color: t.surface
                    border.color: t.stroke
                    border.width: 1

                    ColumnLayout {
                    id: fmfCard
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    spacing: 10

                    Label {
                    text: qsTr("FM-Funknetz access")
                    font.pixelSize: t.fsBody
                    font.bold: true
                    color: t.text
                    }

                    Label {
                    Layout.fillWidth: true
                    text: qsTr("The display name can be chosen freely and is independent of your amateur radio callsign.")
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }

                    GridLayout {
                    Layout.fillWidth: true
                    columns: page.cols2
                    columnSpacing: 10
                    rowSpacing: 8

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 4
                    Label { text: qsTr("Display name"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    AppTextField {
                    id: fmfNameField
                    Layout.fillWidth: true
                    placeholderText: qsTr("e.g. My FMF")
                    inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                    }
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 4
                    Label { text: qsTr("Server address"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    AppTextField {
                    id: fmfAddressField
                    Layout.fillWidth: true
                    placeholderText: qsTr("reflector-network.eu")
                    inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                    }
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 4
                    Label { text: qsTr("Port"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    AppTextField {
                    id: fmfPortField
                    Layout.fillWidth: true
                    placeholderText: "5308"
                    inputMethodHints: Qt.ImhDigitsOnly
                    validator: IntValidator { bottom: 1; top: 65535 }
                    }
                    }
                    }

                    Label { text: qsTr("FMF password"); font.pixelSize: t.fsCaption; color: t.textMuted }

                    AppTextField {
                    id: fmfPasswordField
                    Layout.fillWidth: true
                    placeholderText: qsTr("FM-Funknetz password")
                    echoMode: TextInput.Password
                    inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                    }

                    AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Save FMF host")
                    glyph: "\uf0c7"
                    tone: "primary"
                    // The address and port fields may be left blank: in that case, the default values (placeholders) will apply.
                    enabled: fmfNameField.text.trim() !== ""
                    onClicked: {
                    var name = fmfNameField.text.trim().replace(/\s+/g, "-")
                    var address = fmfAddressField.text.trim()
                    if (address === "") address = "reflector-network.eu"
                    var port = fmfPortField.text.trim()
                    if (port === "") port = "5308"
                    fmfAddressField.text = address
                    fmfPortField.text = port
                    var current = page.droidstarRef ? page.droidstarRef.get_local_hosts() : ""
                    var lines = current.split(/\r?\n/)
                    var kept = []
                    for (var i = 0; i < lines.length; ++i) {
                    var line = lines[i].trim()
                    if (line !== "" && !/^FMF\s+/i.test(line)) kept.push(lines[i])
                    }
                    kept.push("FMF " + name + " " + address + " " + port)
                    var joined = kept.join("\n")
                    if (page.droidstarRef) page.droidstarRef.update_custom_hosts(joined)
                    if (page.droidstarRef && typeof page.droidstarRef.set_fmf_password === "function")
                    page.droidstarRef.set_fmf_password(fmfPasswordField.text)
                    localHostsField.text = joined
                    localHostsField.lastCommitted = joined
                    fmfStatusLabel.saved = [name, address, port]
                    if (page.app) page.app.notify(qsTr("FMF access saved"), "", null, "success")
                    }
                    }

                    Label {
                    id: fmfStatusLabel
                    // [name, address, port] of the saved FMF access; a binding so it follows language switches
                    property var saved: null
                    Layout.fillWidth: true
                    text: saved ? qsTr("Saved: %1 (%2:%3)").arg(saved[0]).arg(saved[1]).arg(saved[2]) : ""
                    visible: text !== ""
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }

                    // Pre-populate fields from the saved settings when opening
                    // (LOCALHOSTS line "FMF <name> <address> <port>" + FMFPASSWORD).
                    Component.onCompleted: {
                    var ds = page.droidstarRef
                    var hosts = ds ? ds.get_local_hosts() : ""
                    var lines = hosts ? hosts.split(/\r?\n/) : []
                    for (var i = 0; i < lines.length; ++i) {
                    var parts = lines[i].trim().split(/\s+/)
                    if (parts.length >= 4 && parts[0].toUpperCase() === "FMF") {
                    fmfNameField.text = parts[1]
                    fmfAddressField.text = parts[2]
                    fmfPortField.text = parts[3]
                    fmfStatusLabel.saved = [parts[1], parts[2], parts[3]]
                    }
                    }
                    if (fmfAddressField.text === "") fmfAddressField.text = "reflector-network.eu"
                    if (fmfPortField.text === "") fmfPortField.text = "5308"
                    if (ds && typeof ds.get_fmf_password === "function")
                    fmfPasswordField.text = ds.get_fmf_password()
                    }
                    }
                    }

                    // ── Additional hosts (viewing/editing saved host entries) ──
                    ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Label { text: qsTr("Additional custom hosts"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 100
                    radius: 10
                    color: t.surface2
                    border.color: t.stroke
                    border.width: 1
                    ScrollView {
                    anchors.fill: parent
                    anchors.margins: 6
                    TextArea {
                    id: localHostsField
                    property string lastCommitted: ""
                    wrapMode: TextArea.Wrap
                    color: t.text
                    font.pixelSize: t.fsSmall
                    background: null
                    placeholderText: qsTr("Only for additional or other protocol hosts")
                    Component.onCompleted: {
                    text = page.droidstarRef ? page.droidstarRef.get_local_hosts() : ""
                    lastCommitted = text
                    }
                    onActiveFocusChanged: {
                    if (!activeFocus && text !== lastCommitted) {
                    lastCommitted = text
                    if (page.droidstarRef) page.droidstarRef.update_custom_hosts(text)
                    }
                    }
                    }
                    }
                    }
                    Label {
                    Layout.fillWidth: true
                    text: qsTr("Host lines are stored internally as <protocol> <name> <address> <port>. The callsign for the connection still comes from the Identity section.")
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }
                    }
                }   // end of content
            }       // end of CollapsibleSection "FMF Login"

            // ────
                    // APRS (login + beacon comment + symbol/SSID management)
                    // Symbols come from the central aprsSymbolStore in App2026.qml
                    // (single source of truth); symFallback is only used when the
                    // store is not reachable. The RX monitor for incoming lines lives
                    // exclusively in the AprsPanel (MainPage) — not here.
                    // ────
                    CollapsibleSection {
                    id: aprsSection

                    // AprsController – same access as in AprsPanel.qml
                    readonly property var ap: typeof aprs !== "undefined" ? aprs : null
                    readonly property string currentSym: ap ? String(ap.aprsSymbol || "") : ""

                    // Central symbol catalog (App2026.qml)
                    readonly property var store: (page.app && page.app.aprsSymbolStore) ? page.app.aprsSymbolStore : null

                    // Model of the symbol list — declared exactly ONCE per file!
                    ListModel { id: symListModel }

                    title: qsTr("APRS")
                    expanded: false
                    statusText: {
                    // symListModel.count as a dependency so that the header
                    // shows the correct name after loadSymbols()
                    var n = symListModel.count
                    return currentSym === ""
                    ? qsTr("Symbol: Automatic")
                    : qsTr("Symbol: %1").arg(symbolName(currentSym))
                    }

                    // Emergency list in case the aprsSymbolStore is not (yet) reachable
                    readonly property var symFallback: [
                    { name: qsTr("Automatic (by SSID)"), sym: ""   },
                    { name: qsTr("House / Home station"),      sym: "/-" },
                    { name: qsTr("Car"),                    sym: "/>" },
                    { name: qsTr("Bicycle"),                 sym: "/b" },
                    { name: qsTr("Truck"),                    sym: "/k" },
                    { name: qsTr("Digipeater"),              sym: "/#" }
                    ]

                    function symbolName(sym) {
                    if (aprsSection.store) return aprsSection.store.symbolName(sym)
                    for (var i = 1; i < symListModel.count; ++i) {
                    var it = symListModel.get(i)
                    if (it.sym === sym) return it.name
                    }
                    return sym
                    }

                    // SSID for the symbol (from ssidBySymbol in the store); -1 = none
                    function ssidOf(sym) {
                    if (sym === "") return -1
                    if (aprsSection.store && typeof aprsSection.store.symbolSsid === "function")
                    return aprsSection.store.symbolSsid(sym)
                    return -1
                    }

                    // Build the list from the store; "Automatic" always stays at position 0.
                    function loadSymbols() {
                    symListModel.clear()
                    symListModel.append({ name: qsTr("Automatic (by SSID)"), sym: "", active: true })
                    var list = aprsSection.store ? aprsSection.store.symbols : aprsSection.symFallback
                    var used = { "": true }
                    for (var i = 0; i < list.length; ++i) {
                    var e = list[i]
                    if (!e || used[e.sym]) continue
                    used[e.sym] = true
                    symListModel.append({ name: e.name, sym: e.sym, active: e.active !== false })
                    }
                    }

                    // Write order + active symbols to the store; the symbol selection
                    // itself is persisted by the AprsController (QSettings APRS/SYMBOL).
                    function persistSymState() {
                    if (!aprsSection.store) return
                    var order = [], dis = []
                    for (var i = 1; i < symListModel.count; ++i) {
                    var it = symListModel.get(i)
                    order.push(it.sym)
                    if (!it.active) dis.push(it.sym)
                    }
                    aprsSection.store.setSymbolOrder(order.join("|"), dis.join("|"))
                    }

                    function resetSymbols() {
                    if (aprsSection.store) aprsSection.store.resetSymbols()
                    loadSymbols()
                    }

                    Component.onCompleted: loadSymbols()

                    content: ColumnLayout {
                    spacing: 12

                    // ── Login ──
                    Label { text: qsTr("Call sign"); color: t.textMuted; font.pixelSize: t.fsSmall }
                    AppTextField {
                    Layout.fillWidth: true
                    placeholderText: qsTr("empty = call sign")
                    text: droidstar ? droidstar.aprsCall : ""
                    onEditingFinished: if (droidstar) droidstar.aprsCall = text
                    }

                    // ── Beacon comment ──
                    Label { text: qsTr("Beacon comment (optional)"); color: t.textMuted; font.pixelSize: t.fsSmall }
                    AppTextField {
                    id: aprsCommentField
                    Layout.fillWidth: true
                    maximumLength: 60
                    placeholderText: qsTr("e.g. antenna, elevation …")
                    Component.onCompleted: if (aprsSection.ap) text = aprsSection.ap.beaconComment || ""
                    onEditingFinished: if (aprsSection.ap) aprsSection.ap.beaconComment = text
                    }

                    // ── GPS tracking on/off ──
                    ToggleRow {
                    text: qsTr("GPS for APRS (movement beacon)")
                    description: qsTr("Beacon position comes from the GPS receiver; without a valid fix (max. 10 min old), beacons are discarded. Off = the coordinate from the profile applies.")
                    checked: aprsSection.ap ? aprsSection.ap.aprsUseGps : false
                    onToggled: function(on) {
                    if (aprsSection.ap) aprsSection.ap.aprsUseGps = on
                    }
                    }

                    Label {
                    id: aprsGpsStatus
                    Layout.fillWidth: true
                    text: aprsSection.ap ? String(aprsSection.ap.gpsStatus || "") : ""
                    visible: text !== ""
                    color: t.textMuted
                    font.pixelSize: t.fsCaption
                    wrapMode: Text.WordWrap
                    }

                    Connections {
                    target: aprsSection.ap
                    ignoreUnknownSignals: true
                    function onGpsChanged() {
                    aprsGpsStatus.text = aprsSection.ap ? String(aprsSection.ap.gpsStatus || "") : ""
                    }
                    }

                    // ── Symbol/SSID management (sort, show/hide, select) ──
                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Label {
                    Layout.fillWidth: true
                    text: qsTr("Beacon symbols (device type/SSID)")
                    color: t.textMuted
                    font.pixelSize: t.fsSmall
                    }
                    AppButton {
                    text: qsTr("Reset")
                    glyph: "\uf021"
                    onClicked: aprsSection.resetSymbols()
                    }
                    }

                    Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.min(symList.contentHeight, 360) + 2
                    radius: 10
                    color: t.surface2
                    border.color: t.stroke
                    border.width: 1
                    clip: true

                    ListView {
                    id: symList
                    anchors.fill: parent
                    anchors.margins: 1
                    model: symListModel
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollIndicator.vertical: ScrollIndicator {}

                    delegate: Rectangle {
                    id: symRow
                    required property int index
                    required property string name
                    required property string sym
                    required property bool active
                    readonly property bool current: aprsSection.currentSym === sym
                    readonly property int ssid: aprsSection.ssidOf(sym)

                    width: symList.width
                    height: 54
                    color: current ? t.tint(t.accent, 0.14) : "transparent"
                    opacity: active ? 1.0 : 0.4
                    Behavior on color { ColorAnimation { duration: t.durFast } }

                    // Tap = select the beacon symbol (placed below so that
                    // the switch and arrow buttons keep their own clicks)
                    MouseArea {
                    anchors.fill: parent
                    enabled: symRow.active
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (aprsSection.ap) aprsSection.ap.aprsSymbol = symRow.sym
                    }

                    RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 6
                    spacing: 10

                    Item {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34

                    AprsSymbolIcon {
                    anchors.centerIn: parent
                    visible: symRow.sym !== ""
                    sym: symRow.sym
                    iconSize: 30
                    }

                    // "Automatic": badge instead of sprite
                    Rectangle {
                    anchors.fill: parent
                    visible: symRow.sym === ""
                    radius: 17
                    color: t.tint(t.accent, 0.2)
                    Label {
                    anchors.centerIn: parent
                    text: "A"
                    font.bold: true
                    color: t.accent
                    }
                    }
                    }

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: symRow.sym === "" ? qsTr("Automatic (by SSID)") : symRow.name
                    font.pixelSize: t.fsBody
                    font.bold: symRow.current
                    color: symRow.current ? t.accent : t.text
                    elide: Text.ElideRight
                    }

                    Label {
                    visible: symRow.sym !== ""
                    text: symRow.ssid >= 0
                    ? symRow.sym + " · SSID " + symRow.ssid
                    : symRow.sym
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    }

                    ToolButton {
                    visible: symRow.sym !== "" && symRow.index > 1
                    enabled: symRow.index > 1
                    width: 36; height: 36
                    text: "\uf077"
                    font.family: "FontAwesome"
                    Accessible.name: qsTr("Move up")
                    onClicked: {
                    symListModel.move(symRow.index, symRow.index - 1, 1)
                    aprsSection.persistSymState()
                    }
                    }

                    ToolButton {
                    visible: symRow.sym !== ""
                    enabled: symRow.index >= 1 && symRow.index < symListModel.count - 1
                    width: 36; height: 36
                    text: "\uf078"
                    font.family: "FontAwesome"
                    Accessible.name: qsTr("Move down")
                    onClicked: {
                    symListModel.move(symRow.index, symRow.index + 1, 1)
                    aprsSection.persistSymState()
                    }
                    }

                    Switch {
                    visible: symRow.sym !== ""
                    checked: symRow.active
                    Accessible.name: qsTr("Symbol active")
                    onToggled: {
                    symListModel.setProperty(symRow.index, "active", checked)
                    if (!checked && symRow.current && aprsSection.ap)
                    aprsSection.ap.aprsSymbol = ""   // falls back to automatic
                    aprsSection.persistSymState()
                    }
                    }
                    }
                    }
                    }

                    Text {
                    anchors.centerIn: parent
                    visible: symListModel.count === 0
                    text: qsTr("No symbols")
                    color: t.textMuted
                    }
                    }

                    Label {
                    Layout.fillWidth: true
                    text: qsTr("Tap selects the beacon symbol (\"A\" = automatic by SSID), the switch hides a symbol, the arrows sort the list. The selection is saved immediately and sent with the next beacon.")
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }
                    }   // end of content
                    }       // end of CollapsibleSection "APRS"

            // ────
            // ECHOLINK (password, location/description; the call sign comes from the "Identity" section)
            // ────
            CollapsibleSection {
                title: qsTr("EchoLink")
                expanded: false

                content: ColumnLayout {
                    spacing: 12

                    Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: elSettingsCard.implicitHeight + 24
                    radius: 12
                    color: t.surface
                    border.color: t.stroke
                    border.width: 1

                    ColumnLayout {
                    id: elSettingsCard
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    spacing: 10

                    function refreshStatus() {
                    var ds = page.droidstarRef
                    if (!ds || typeof ds.getEchoLinkStatus !== "function") { elStatusLabel.text = ""; return }
                    var st = ds.getEchoLinkStatus()
                    if (st.busy) elStatusLabel.text = qsTr("Directory: logging in…")
                    else if (st.error && st.error !== "") elStatusLabel.text = qsTr("Directory error: %1").arg(st.error)
                    else if (st.ok) elStatusLabel.text = qsTr("Directory: logged in, %1 stations").arg(st.count)
                    else elStatusLabel.text = st.hasCredentials ? qsTr("Directory: not logged in yet") : ""
                    }

                    Connections {
                    target: (typeof languageManager !== "undefined") ? languageManager : null
                    ignoreUnknownSignals: true
                    function onLanguageChanged() { elSettingsCard.refreshStatus() }
                    }

                    Label {
                    text: qsTr("EchoLink access")
                    font.pixelSize: t.fsBody
                    font.bold: true
                    color: t.text
                    }

                    Label {
                    Layout.fillWidth: true
                    text: qsTr("EchoLink requires a callsign that has been validated at echolink.org (validation). The callsign from the Identity section is used; append -L or -R there only if your node was validated that way.")
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }

                    Label { text: qsTr("EchoLink password"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    AppTextField {
                    id: elPasswordField
                    Layout.fillWidth: true
                    placeholderText: qsTr("EchoLink password")
                    echoMode: TextInput.Password
                    inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                    }

                    Label { text: qsTr("Location / description"); font.pixelSize: t.fsCaption; color: t.textMuted }
                    AppTextField {
                    id: elLocationField
                    Layout.fillWidth: true
                    placeholderText: qsTr("e.g. Berlin JO62")
                    maximumLength: 27
                    inputMethodHints: Qt.ImhNoPredictiveText
                    }
                    Connections {
                    target: ap
                    function onBeaconCommentChanged() {
                    if (textTarget.currentIndex === 0 && targetField.text !== ap.beaconComment)
                    targetField.text = ap.beaconComment
                    }
                    function onQrtTextChanged() {
                    if (textTarget.currentIndex === 1 && targetField.text !== ap.qrtText)
                    targetField.text = ap.qrtText
                    }
                    }
                    AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Save and log in")
                    glyph: "\uf0c7"
                    tone: "primary"
                    onClicked: {
                    var ds = page.droidstarRef
                    if (!ds) return
                    if (typeof ds.set_echolink_location === "function")
                    ds.set_echolink_location(elLocationField.text.trim())
                    if (typeof ds.set_echolink_password === "function")
                    ds.set_echolink_password(elPasswordField.text)
                    if (typeof ds.echolinkRefresh === "function" && elPasswordField.text !== "")
                    ds.echolinkRefresh()
                    elSettingsCard.refreshStatus()
                    if (page.app) page.app.notify(qsTr("EchoLink settings saved"), "", null, "success")
                    }
                    }

                    Label {
                    id: elStatusLabel
                    Layout.fillWidth: true
                    text: ""
                    visible: text !== ""
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }

                    Label {
                    Layout.fillWidth: true
                    text: qsTr("Firewall/router: UDP 5198 and 5199 must reach this device; the directory uses TCP 5200.")
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }

                    Connections {
                    target: page.droidstarRef
                    ignoreUnknownSignals: true
                    function onEcholinkUpdated() { elSettingsCard.refreshStatus() }
                    }

                    Component.onCompleted: {
                    var ds = page.droidstarRef
                    if (ds && typeof ds.get_echolink_password === "function")
                    elPasswordField.text = ds.get_echolink_password()
                    if (ds && typeof ds.get_echolink_location === "function")
                    elLocationField.text = ds.get_echolink_location()
                    elSettingsCard.refreshStatus()
                    }
                    }
                    }
                }   // end of content
            }       // end of CollapsibleSection "EchoLink"

            // ────
            // OPERATING MODES (Visibility + Order in the dialogue box "Select Mode")
            // ────
            CollapsibleSection {
                id: modesSection
                title: qsTr("Operating modes")
                expanded: false
                statusText: (typeof modeConfig !== "undefined" && modeConfig !== null)
                    ? qsTr("%1 of %2 enabled").arg(modeConfig.enabledModes.length).arg(modeConfig.allModes.length)
                    : ""

                content: ColumnLayout {
                    spacing: 10
                    ModeOrderSettings {
                    Layout.fillWidth: true
                    }
                }
            }

            // ────
            // LOGIN \ WAVELOG (Logbook integration via API key)
            // ────
            CollapsibleSection {
                id: wavelogSection
                title: qsTr("Login \\ Wavelog")
                expanded: false
                statusText: (typeof wavelogClient !== "undefined" && wavelogClient !== null)
                    ? (wavelogClient.loggedIn ? qsTr("Active") : qsTr("Not set up"))
                    : ""

                content: ColumnLayout {
                    spacing: 10
                    WavelogSettings {
                    Layout.fillWidth: true
                    columns: page.cols2
                    }
                }
            }

            // ────
            // CALL SIGN LINKS (Logo buttons in the Live Activity)
            // ────
            CollapsibleSection {
                id: callsignLinksSection
                title: qsTr("Callsign links")
                expanded: false
                statusText: (typeof callsignLinks !== "undefined" && callsignLinks !== null)
                    ? qsTr("%1 active").arg(callsignLinks.enabledLinks.length)
                    : ""

                content: ColumnLayout {
                    spacing: 10
                    CallsignLinksSettings {
                    Layout.fillWidth: true
                    }
                }
            }

            // ────
            // PTT BUTTON (headset / Bluetooth / keyboard-type)
            // ────
            CollapsibleSection {
                id: pttSection
                title: qsTr("PTT Button")
                expanded: false
                statusText: page.pttButtonsRef ? page.pttButtonsRef.statusText : ""

                readonly property var mgr: page.pttButtonsRef
                readonly property string btState: mgr ? mgr.bluetoothState : "unsupported"
                readonly property bool btReady: btState === "poweredOn"

                content: ColumnLayout {
                    spacing: 10

                    ToggleRow {
                    text: qsTr("Headset button")
                    description: qsTr("Earbud play/pause taps TX on and off. Turn off if TX keys by itself when earbuds connect or are worn")
                    checked: !!(pttSection.mgr && pttSection.mgr.mediaButtonEnabled)
                    onToggled: function(on) { if (pttSection.mgr) pttSection.mgr.mediaButtonEnabled = on }
                    }
                    ToggleRow {
                    text: qsTr("Track buttons")
                    description: qsTr("Next and previous track keys on car steering wheels and headsets also tap TX")
                    enabled: !!(pttSection.mgr && pttSection.mgr.mediaButtonEnabled)
                    checked: !!(pttSection.mgr && pttSection.mgr.mediaTrackButtonsEnabled)
                    onToggled: function(on) { if (pttSection.mgr) pttSection.mgr.mediaTrackButtonsEnabled = on }
                    }

                    // Bluetooth availability banner
                    Rectangle {
                    Layout.fillWidth: true
                    visible: !!pttSection.mgr && pttSection.mgr.bleSupported && !pttSection.btReady
                    && (pttSection.btState !== "unknown" || pttSection.mgr.deviceCount > 0)
                    implicitHeight: btBanner.implicitHeight + 20
                    radius: 12
                    color: t.tint(t.warning, 0.12)
                    border.color: t.tint(t.warning, 0.5)
                    border.width: 1

                    RowLayout {
                    id: btBanner
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: 12
                    spacing: 10
                    Label {
                    text: "\uf294"
                    font.family: "FontAwesome"
                    font.pixelSize: 16
                    color: t.warning
                    }
                    Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    font.pixelSize: t.fsSmall + 1
                    color: t.text
                    text: pttSection.btState === "unauthorized"
                    ? qsTr("Bluetooth permission is needed for PTT buttons.")
                    : pttSection.btState === "poweredOff"
                    ? qsTr("Bluetooth is off.")
                    : pttSection.btState === "unsupported"
                    ? qsTr("Bluetooth LE is not available on this device.")
                    : qsTr("Waiting for Bluetooth…")
                    }
                    AppButton {
                    visible: pttSection.btState === "unauthorized"
                    text: qsTr("Open Settings")
                    onClicked: if (pttSection.mgr) pttSection.mgr.openBluetoothSettings()
                    }
                    }
                    }

                    // Saved buttons
                    Repeater {
                    model: pttSection.mgr ? pttSection.mgr.devices : []
                    delegate: Rectangle {
                    id: devRow
                    required property var modelData
                    required property int index
                    readonly property bool isBle: modelData.kind === "ble"
                    readonly property bool clickOnly: modelData.capability !== "hold"
                    readonly property color dotColor: modelData.statusKey === "connected" || modelData.statusKey === "ready" ? t.success
                    : modelData.statusKey === "connecting" ? t.accent
                    : modelData.statusKey === "sleeping" ? t.warning
                    : t.textMuted

                    Layout.fillWidth: true
                    implicitHeight: devCol.implicitHeight + 24
                    radius: 12
                    color: modelData.pressed ? t.tint(t.txLiveBorder, 0.18) : t.surface
                    border.color: modelData.pressed ? t.txLiveBorder : t.stroke
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: t.durFast } }

                    ColumnLayout {
                    id: devCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    spacing: 8

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Rectangle { width: 9; height: 9; radius: 4.5; color: devRow.dotColor }
                    Label {
                    Layout.fillWidth: true
                    text: modelData.name
                    font.pixelSize: t.fsBody
                    font.bold: true
                    color: t.text
                    elide: Text.ElideRight
                    }
                    Rectangle {
                    radius: 8
                    color: t.tint(t.accent, 0.14)
                    border.color: t.tint(t.accent, 0.5)
                    implicitWidth: kindLabel.implicitWidth + 14
                    implicitHeight: 20
                    Label {
                    id: kindLabel
                    anchors.centerIn: parent
                    text: devRow.isBle ? qsTr("Bluetooth") : qsTr("Keyboard")
                    font.pixelSize: t.fsCaption
                    color: t.accent
                    }
                    }
                    Switch {
                    checked: modelData.enabled
                    Accessible.name: qsTr("Enabled")
                    onToggled: if (pttSection.mgr) pttSection.mgr.setDeviceEnabled(modelData.id, checked)
                    }
                    }

                    Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    font.pixelSize: t.fsSmall
                    color: t.textMuted
                    text: modelData.status
                    + (modelData.signatureName !== "" ? "  •  " + modelData.signatureName : "")
                    + (devRow.clickOnly ? "  •  " + qsTr("click-only") : "  •  " + qsTr("press and release"))
                    + (modelData.tentative ? "  •  " + qsTr("needs confirming") : "")
                    }

                    RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Label {
                    text: qsTr("Behaviour")
                    font.pixelSize: t.fsSmall
                    color: t.textMuted
                    }
                    SegmentedControl {
                    Layout.fillWidth: true
                    options: [
                    { label: qsTr("Auto"), value: "auto" },
                    { label: qsTr("Hold"), value: "hold", disabled: devRow.clickOnly,
                    disabledReason: qsTr("This button only sends clicks, so it can only toggle") },
                    { label: qsTr("Toggle"), value: "toggle" }
                    ]
                    currentValue: modelData.behaviour
                    onSelected: function(value) { if (pttSection.mgr) pttSection.mgr.setDeviceBehaviour(modelData.id, value) }
                    onDisabledSelected: function(value, reason) { if (page.app) page.app.notify(reason, "", null, "info") }
                    }
                    }

                    Label {
                    Layout.fillWidth: true
                    text: modelData.effective === "hold" ? qsTr("Now: hold to talk") : qsTr("Now: tap to toggle")
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    elide: Text.ElideRight
                    }
                    // Wraps onto two lines on narrow phones instead of overflowing
                    Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    AppButton {
                    visible: devRow.isBle
                    text: qsTr("Re-learn")
                    glyph: "\uf021"
                    onClicked: {
                    if (!pttSection.mgr) return
                    pttSection.mgr.relearnDevice(modelData.id)
                    pttAddSheet.openForRelearn()
                    }
                    }
                    AppButton {
                    text: qsTr("Remove")
                    tone: "danger"
                    glyph: "\uf1f8"
                    onClicked: {
                    pttRemoveDialog.targetId = modelData.id
                    pttRemoveDialog.targetName = modelData.name
                    pttRemoveDialog.open()
                    }
                    }
                    }
                    }
                    }
                    }

                    GridLayout {
                    Layout.fillWidth: true
                    columns: page.colsToggle
                    columnSpacing: 8
                    rowSpacing: 8
                    AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Add Bluetooth button")
                    tone: "primary"
                    glyph: "\uf294"
                    enabled: !!pttSection.mgr && pttSection.mgr.bleSupported
                    onClicked: pttAddSheet.openForScan()
                    }
                    AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Add keyboard button")
                    glyph: "\uf11c"
                    enabled: !!pttSection.mgr
                    onClicked: pttAddSheet.openForKey()
                    }
                    }

                    Label {
                    Layout.fillWidth: true
                    visible: !!pttSection.mgr && pttSection.mgr.lastEventText !== ""
                    text: qsTr("Last event: %1").arg(pttSection.mgr ? pttSection.mgr.lastEventText : "")
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    elide: Text.ElideRight
                    }

                    Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    text: qsTr("Bluetooth buttons work with the screen off. Keyboard buttons work only while the app is open. For the iPhone Action Button, Siri or Shortcuts, use the DroidStar \"Push to Talk\" shortcut.")
                    }
                }
            }

            // ────
            // MODEM TUNING (Advanced)
            // ────
            CollapsibleSection {
                title: qsTr("Modem Tuning (Advanced)")
                expanded: false

                content: GridLayout {
                    columns: page.cols3
                    columnSpacing: 10
                    rowSpacing: 10

                    Repeater {
                    model: page.modemFields
                    delegate: FormField {
                    required property var modelData
                    label: modelData.label
                    value: page.appState ? page.appState[modelData.prop] : ""
                    inputMethodHints: Qt.ImhFormattedNumbersOnly
                    onEdited: function(v) { page.editState(modelData.prop, v) }
                    onCommitted: function(v) { page.commitState(modelData.prop, modelData.setter, v) }
                    }
                    }
                }
            }

            // ────
            // MAINTENANCE
            // ────
            CollapsibleSection {
                title: qsTr("Maintenance")
                expanded: false

                content: ColumnLayout {
                    spacing: 12

                    GridLayout {
                    Layout.fillWidth: true
                    columns: page.cols2
                    columnSpacing: 10
                    rowSpacing: 10

                    AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Update Hosts")
                    glyph: "\uf233"
                    onClicked: if (page.app) page.app.updateHostFiles()
                    }
                    AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Update ID Files")
                    glyph: "\uf2c2"
                    onClicked: if (page.app) page.app.updateIdFiles()
                    }
                    AppButton {
                    Layout.fillWidth: true
                    Layout.columnSpan: page.cols2
                    text: qsTr("Clear recent talkgroups")
                    glyph: "\uf1da"
                    enabled: !!(page.appState && page.appState.recentTgids && page.appState.recentTgids.length > 0)
                    onClicked: {
                    if (!page.app) return
                    page.app.clearRecentTalkgroups()
                    page.app.notify(qsTr("Recent talkgroups cleared"), "", null, "success")
                    }
                    }
                    }

                    AppButton {
                    id: downloadButton
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: qsTr("Download")
                    glyph: "\uf019"
                    tone: "primary"
                    onClicked: {
                    if (page.droidstarRef) {
                    page.droidstarRef.update_host_files()
                    page.droidstarRef.update_dmr_ids()
                    }
                    if (page.app) page.app.notify(qsTr("Download started"), "", null, "info")
                    }
                    }
                }
            }

            // ────
            // TTS (only if USE_FLITE)
            // ────
            CollapsibleSection {
                title: qsTr("Text-to-Speech")
                expanded: false
                visible: page.ttsAvailable

                content: ColumnLayout {
                    spacing: 12

                    SegmentedControl {
                    options: [
                    { label: qsTr("Mic"),  value: "Mic" },
                    { label: qsTr("TTS1"), value: "TTS1" },
                    { label: qsTr("TTS2"), value: "TTS2" },
                    { label: qsTr("TTS3"), value: "TTS3" }
                    ]
                    currentValue: page.appState ? page.appState.ttsVoice : "Mic"
                    onSelected: function(value) { if (page.app) page.app.setTtsVoice(value) }
                    }

                    FormField {
                    label: qsTr("TTS Text")
                    value: page.appState ? page.appState.ttsText : ""
                    placeholderText: qsTr("Text to speak on TX")
                    onEdited: function(v) { page.editState("ttsText", v) }
                    onCommitted: function(v) { if (page.app) page.app.setTtsText(v) }
                    }
                }
            }

            // ────
            // LANGUAGE — UI language, switched live via LanguageManager (C++).
            // Only languages with an embedded translation are listed.
            // ────
            CollapsibleSection {
                id: languageSection
                title: qsTr("Language")
                expanded: false

                readonly property var lm: (typeof languageManager !== "undefined") ? languageManager : null
                // [{ code, label }]; "" = follow the system language
                readonly property var entries: {
                    var e = [{ code: "", label: qsTr("System default") }]
                    var langs = lm ? lm.availableLanguages : []
                    for (var i = 0; i < langs.length; i++)
                        e.push({ code: langs[i].code, label: langs[i].nativeName })
                    return e
                }
                readonly property var labels: entries.map(function(x) { return x.label })
                function labelFor(code) {
                    for (var i = 0; i < entries.length; i++)
                        if (entries[i].code === code) return entries[i].label
                    return entries[0].label
                }
                statusText: lm ? labelFor(lm.language) : ""

                content: ColumnLayout {
                    spacing: 12

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 4
                        Label { text: qsTr("App language"); font.pixelSize: t.fsCaption; color: t.textMuted }
                        SearchableComboSheet {
                            Layout.fillWidth: true
                            enabled: languageSection.lm !== null
                            model: languageSection.labels
                            sheetTitle: qsTr("Select language")
                            currentText: languageSection.lm ? languageSection.labelFor(languageSection.lm.language) : ""
                            onActivated: function(index, text) {
                                if (!languageSection.lm) return
                                for (var i = 0; i < languageSection.entries.length; i++) {
                                    if (languageSection.entries[i].label === text) {
                                        languageSection.lm.setLanguage(languageSection.entries[i].code)
                                        return
                                    }
                                }
                            }
                        }
                    }

                    Label {
                        Layout.fillWidth: true
                        text: qsTr("The change takes effect immediately. Only languages with a complete translation are listed; callsigns, modes and protocol terms stay unchanged.")
                        font.pixelSize: t.fsCaption
                        color: t.textMuted
                        wrapMode: Text.WordWrap
                    }
                }
            }

            // ────
                    // LAYOUT ARRANGEMENT — card order (MainPage & Settings)
                    // ────
                    CollapsibleSection {
                    id: layoutSection
                    title: qsTr("Layout arrangement")
                    statusText: qsTr("MainPage · Settings")
                    expanded: false

                    // [PC] MainPage cards with fixed keys (as in MainPage.qml)
                    readonly property var mainDefs: [
                    { key: "connection", label: qsTr("Connection") },
                    { key: "sstv",       label: qsTr("SSTV") },
                    { key: "aprs",       label: qsTr("APRS") },
                    { key: "rxtx",       label: qsTr("RX.TX Controls") },
                    { key: "live",       label: qsTr("Live Activity") }
                    ]

                    // [PC] Settings cards: snapshot of all sibling cards
                    property var settingsCards: []
                    property var settingsOrder: []
                    property var mainOrder: []

                    function mainLabel(key) {
                    for (var i = 0; i < mainDefs.length; i++)
                    if (mainDefs[i].key === key) return mainDefs[i].label
                    return key
                    }

                    function persistMain() {
                    // [PC] Write to the app's SHARED layoutSettings (App2026.qml).
                    // MainPage listens to this object and re-attaches immediately.
                    if (page.app && page.app.layoutSettingsRef)
                    page.app.layoutSettingsRef.mainPageOrder = layoutSection.mainOrder.join(",")
                    }

                    function persistSettings() {
                    layoutSettings.settingsPageOrder = layoutSection.settingsOrder.join(",")
                    }

                    // [PC] Re-attach this page's cards in the saved order
                    function applySettingsCardOrder() {
                    var cards = layoutSection.settingsCards
                    var others = []
                    var kids = contentLayout.children
                    for (var i = 0; i < kids.length; i++)
                    if (cards.indexOf(kids[i]) < 0) others.push(kids[i])
                    for (var j = 0; j < layoutSection.settingsOrder.length; j++) {
                    var card = cards[layoutSection.settingsOrder[j]]
                    if (!card) continue
                    card.parent = null
                    card.parent = contentLayout
                    }
                    // The rest (spacers, this card) stays at the end
                    for (var k = 0; k < others.length; k++) {
                    others[k].parent = null
                    others[k].parent = contentLayout
                    }
                    }

                    function moveMain(pos, dir) {
                    var o = layoutSection.mainOrder.slice()
                    var j = pos + dir
                    if (j < 0 || j >= o.length) return
                    var tmp = o[pos]; o[pos] = o[j]; o[j] = tmp
                    layoutSection.mainOrder = o
                    persistMain()
                    }

                    function moveSettings(pos, dir) {
                    var o = layoutSection.settingsOrder.slice()
                    var j = pos + dir
                    if (j < 0 || j >= o.length) return
                    var tmp = o[pos]; o[pos] = o[j]; o[j] = tmp
                    layoutSection.settingsOrder = o
                    persistSettings()
                    applySettingsCardOrder()
                    }

                    function resetMain() {
                    var o = []
                    for (var i = 0; i < mainDefs.length; i++) o.push(mainDefs[i].key)
                    layoutSection.mainOrder = o
                    persistMain()
                    }

                    function resetSettings() {
                    var o = []
                    for (var i = 0; i < settingsCards.length; i++) o.push(i)
                    layoutSection.settingsOrder = o
                    persistSettings()
                    applySettingsCardOrder()
                    }

                    Component.onCompleted: {
                    // [PC] Snapshot: all card siblings with a title
                    var cards = []
                    var kids = contentLayout.children
                    for (var i = 0; i < kids.length; i++) {
                    var c = kids[i]
                    if (c !== layoutSection && c.title !== undefined)
                    cards.push(c)
                    }
                    settingsCards = cards

                    // Load the saved MainPage order, close gaps at the end
                    var mo = []
                    var savedMain = String(layoutSettings.mainPageOrder || "").split(",")
                    for (var s = 0; s < savedMain.length; s++) {
                    var key = String(savedMain[s]).trim()
                    var known = false
                    for (var d = 0; d < mainDefs.length; d++)
                    if (mainDefs[d].key === key) known = true
                    if (known && mo.indexOf(key) < 0) mo.push(key)
                    }
                    for (var m = 0; m < mainDefs.length; m++)
                    if (mo.indexOf(mainDefs[m].key) < 0) mo.push(mainDefs[m].key)
                    mainOrder = mo

                    // Load the saved Settings positions, validate, close gaps
                    var so = []
                    var savedSet = String(layoutSettings.settingsPageOrder || "").split(",")
                    for (var p = 0; p < savedSet.length; p++) {
                    var v = parseInt(savedSet[p])
                    if (!isNaN(v) && v >= 0 && v < cards.length && so.indexOf(v) < 0)
                    so.push(v)
                    }
                    for (var r = 0; r < cards.length; r++)
                    if (so.indexOf(r) < 0) so.push(r)
                    settingsOrder = so

                    applySettingsCardOrder()
                    }

                    content: ColumnLayout {
                    spacing: 12

                    Label {
                    Layout.fillWidth: true
                    text: qsTr("Change the card order with the arrows. Applies here immediately, and on the MainPage the next time it is shown.")
                    font.pixelSize: t.fsCaption
                    color: t.textMuted
                    wrapMode: Text.WordWrap
                    }

                    // ── Subsection: MainPage ──
                    Label {
                    text: qsTr("MainPage")
                    font.pixelSize: t.fsBody
                    font.bold: true
                    color: t.text
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                    model: layoutSection.mainOrder
                    delegate: Rectangle {
                    id: mainCardRow
                    required property int index
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 46
                    radius: 10
                    color: t.surface2
                    border.color: t.stroke
                    border.width: 1

                    RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 6
                    spacing: 8

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: layoutSection.mainLabel(mainCardRow.modelData)
                    font.pixelSize: t.fsSmall
                    color: t.text
                    elide: Text.ElideRight
                    }

                    ToolButton {
                    width: 40; height: 40
                    enabled: mainCardRow.index > 0
                    opacity: enabled ? 1.0 : 0.35
                    text: String.fromCharCode(0xf077)
                    font.family: "FontAwesome"
                    font.pixelSize: 13
                    Accessible.name: qsTr("Move up")
                    onClicked: layoutSection.moveMain(mainCardRow.index, -1)
                    }

                    ToolButton {
                    width: 40; height: 40
                    enabled: mainCardRow.index < layoutSection.mainOrder.length - 1
                    opacity: enabled ? 1.0 : 0.35
                    text: String.fromCharCode(0xf078)
                    font.family: "FontAwesome"
                    font.pixelSize: 13
                    Accessible.name: qsTr("Move down")
                    onClicked: layoutSection.moveMain(mainCardRow.index, 1)
                    }
                    }
                    }
                    }

                    AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Reset MainPage")
                    glyph: String.fromCharCode(0xf021)
                    onClicked: layoutSection.resetMain()
                    }
                    }

                    // ── Subsection: Settings ──
                    Label {
                    text: qsTr("Settings")
                    font.pixelSize: t.fsBody
                    font.bold: true
                    color: t.text
                    }

                    ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                    model: layoutSection.settingsOrder
                    delegate: Rectangle {
                    id: settingsCardRow
                    required property int index
                    required property var modelData
                    readonly property var card: layoutSection.settingsCards[modelData] || null
                    Layout.fillWidth: true
                    implicitHeight: 46
                    radius: 10
                    color: t.surface2
                    border.color: t.stroke
                    border.width: 1

                    RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 6
                    spacing: 8

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: settingsCardRow.card ? String(settingsCardRow.card.title) : "?"
                    font.pixelSize: t.fsSmall
                    color: t.text
                    elide: Text.ElideRight
                    }

                    ToolButton {
                    width: 40; height: 40
                    enabled: settingsCardRow.index > 0
                    opacity: enabled ? 1.0 : 0.35
                    text: String.fromCharCode(0xf077)
                    font.family: "FontAwesome"
                    font.pixelSize: 13
                    Accessible.name: qsTr("Move up")
                    onClicked: layoutSection.moveSettings(settingsCardRow.index, -1)
                    }

                    ToolButton {
                    width: 40; height: 40
                    enabled: settingsCardRow.index < layoutSection.settingsOrder.length - 1
                    opacity: enabled ? 1.0 : 0.35
                    text: String.fromCharCode(0xf078)
                    font.family: "FontAwesome"
                    font.pixelSize: 13
                    Accessible.name: qsTr("Move down")
                    onClicked: layoutSection.moveSettings(settingsCardRow.index, 1)
                    }
                    }
                    }
                    }

                    AppButton {
                    Layout.fillWidth: true
                    text: qsTr("Reset Settings")
                    glyph: String.fromCharCode(0xf021)
                    onClicked: layoutSection.resetSettings()
                    }
                    }
                    }
                    }

            Item { Layout.preferredHeight: 24 }
        }          // closes the ColumnLayout
    }              // closes the Flickable

    // PTT button helpers
        PttButtonAddSheet {
        id: pttAddSheet
        manager: page.pttButtonsRef
        app: page.app
    }

    AppDialog {
        id: confirmClearReplaysDialog
        maxWidth: 400
        title: qsTr("Clear all replays?")
        destructiveText: qsTr("Clear replays")
        standardButtons: Dialog.Cancel | Dialog.Discard

        ColumnLayout {
            width: parent.width
            Label {
                Layout.fillWidth: true
                text: (page.appState && page.app)
                    ? qsTr("All %1 replays (%2) will be permanently removed from this device. Your QSO log entries stay.")
                    .arg(page.appState.replayCount).arg(page.app.formatReplayBytes(page.appState.replayUsedBytes))
                    : ""
                wrapMode: Text.WordWrap
                color: t.text
            }
        }

        onDiscarded: {
            if (page.app) page.app.clearAllReplays()
            close()
            if (page.app) page.app.notify(qsTr("All replays cleared"), "", null, "success")
        }
    }

    AppDialog {
        id: pttRemoveDialog
        maxWidth: 400
        title: qsTr("Remove PTT button?")
        destructiveText: qsTr("Remove")
        standardButtons: Dialog.Cancel | Dialog.Discard

        property string targetId: ""
        property string targetName: ""

        ColumnLayout {
            width: parent.width
            Label {
                Layout.fillWidth: true
                text: qsTr("Remove \"%1\"? You can add it again later.").arg(pttRemoveDialog.targetName)
                wrapMode: Text.WordWrap
                color: t.text
            }
        }

        onDiscarded: {
            if (page.pttButtonsRef && targetId !== "") page.pttButtonsRef.forgetDevice(targetId)
            close()
            if (page.app) page.app.notify(qsTr("PTT button removed"), "", null, "info")
        }
    }
}