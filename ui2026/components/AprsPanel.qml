import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// APRS box for the MainPage — analogous to the SSTV box, as its own block.
// MainPage sets ownCall/ownLat/ownLon to the Settings values (the same ones the
// locator is calculated from); on position change, call ap.updatePosition(lat, lon).
// Beacon symbol: collapsible selection — after choosing, the list collapses automatically.
// RX monitor: removed (no longer needed).
Rectangle {
    id: aprsPanel

    property var appRef: null

    // AprsController – same access as in the original panel
    readonly property var ap: typeof aprs !== "undefined" ? aprs : null

    readonly property var symStore: (appRef && appRef.aprsSymbolStore) ? appRef.aprsSymbolStore : null

    property double ownLat: 0.0
    property double ownLon: 0.0
    property string ownCall: ""
    property int rangeKm: 80
    property string aprsPass: ""
    property int ownSsid: 0

    // State of the symbol list: false = header only, true = list expanded
    property bool symOpen: false

    // Current beacon symbol ("" = Automatic)
    readonly property string currentSym: ap ? String(ap.aprsSymbol || "") : ""

    // Compact emergency catalogue if the aprsSymbolStore is not reachable —
    // the full catalogue lives in the aprsSymbolStore in App2026.qml.
    readonly property var symFallback: [
        { name: qsTr("Automatic (by SSID)"), sym: ""   },
        { name: qsTr("House / home station"),      sym: "/-" },
        { name: qsTr("Car"),                    sym: "/>" },
        { name: qsTr("Bicycle"),                 sym: "/b" },
        { name: qsTr("Truck"),                    sym: "/k" },
        { name: qsTr("Digipeater"),              sym: "/#" }
    ]

    function symName(sym) {
        if (symStore && typeof symStore.symbolName === "function") return symStore.symbolName(sym)
        for (var i = 0; i < symFallback.length; ++i)
            if (symFallback[i].sym === sym) return symFallback[i].name
        return sym
    }

    // Build the list fresh from the store; "Automatic" stays at position 0.
    // Symbols disabled in Settings (active === false) are not offered here.
    function reloadPanelSymbols() {
        symListModel.clear()
        symListModel.append({ name: qsTr("Automatic (by SSID)"), sym: "" })
        var list = symStore ? symStore.symbols : symFallback
        var used = { "": true }
        for (var i = 0; i < list.length; ++i) {
            var e = list[i]
            if (!e || used[e.sym] || e.active === false) continue
            used[e.sym] = true
            symListModel.append({ name: e.name, sym: e.sym })
        }
    }

    // Convert APRS weather raw data into plain text
    function decodeWx(raw) {
        var s = String(raw === undefined ? "" : raw)
        if (s === "") return ""
        var out = []

        // Wind from the mandatory prefix _ddd/fff (degrees / mph)
        var m = s.match(/_(\d{3})\/(\d{3})/)
        if (m) out.push(qsTr("Wind %1 km/h from %2°").arg(Math.round(parseInt(m[2], 10) * 1.609344))
                    .arg(parseInt(m[1], 10)))

        function num(ch, pat) {
            var r = s.match(new RegExp(ch + "(" + pat + ")"))
            return r ? parseInt(r[1], 10) : null
        }
        function komma(v) { return v.toFixed(1).replace(".", ",") }

        var g = num("g", "\\d{3}")                    // gusts, mph
        if (g !== null) out.push(qsTr("Gusts %1 km/h").arg(Math.round(g * 1.609344)))

        var t = num("t", "-?\\d{2,3}")                   // temperature, °F
        if (t !== null) out.push(komma((t - 32) * 5 / 9) + " °C")

        var h = num("h", "\\d{2}")                    // humidity, % (00 = 100%)
        if (h !== null) out.push(qsTr("Humidity %1 %").arg(h === 0 ? 100 : h))

        var b = num("b", "\\d{4,5}")                    // pressure, 0.1 hPa
        if (b !== null) out.push(komma(b / 10) + " hPa")

        var r = num("r", "\\d{3}")                    // rain 1 h, 1/100 inch
        if (r !== null) out.push(qsTr("Rain 1h %1 mm").arg(komma(r * 0.254)))

        var p = num("p", "\\d{3}")                    // rain 24 h
        if (p !== null) out.push(qsTr("Rain 24h %1 mm").arg(komma(p * 0.254)))

        var snow = num("s", "\\d{3}")                    // snow, inches
        if (snow !== null) out.push(qsTr("Snow %1 cm").arg(komma(snow * 2.54)))

        return out.length > 0 ? out.join(" · ") : s
    }

    ListModel { id: symListModel }

    implicitHeight: col.implicitHeight + 24
    clip: true
    color: "#1b2432"
    radius: 10

    Component.onCompleted: reloadPanelSymbols()

    // Every expansion reloads the list — sorting/activation
    // from the Settings is then immediately included.
    onSymOpenChanged: if (symOpen) reloadPanelSymbols()

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 8

        RowLayout {
            Layout.fillWidth: true

            Label { text: "APRS"; color: "#4da3ff"; font.bold: true; font.pixelSize: 16 }

            Label {
                Layout.leftMargin: 8
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                elide: Text.ElideRight
                text: ap ? ap.statusText : qsTr("Backend missing")
                color: {
                    if (!ap) return "#8899aa"
                    if (ap.connState === 2) return "#5dd06d"    // verified
                    if (ap.connState === 1) return "#e0a04a"    // unverified
                    return ap.connState === 0 ? "#e05a5a" : "#8899aa"
                }
            }

            Switch {
                checked: ap ? ap.running : false
                onToggled: {
                    if (!ap) return
                    if (checked) ap.start(aprsPanel.ownLat, aprsPanel.ownLon,
                    aprsPanel.ownCall, aprsPanel.rangeKm,
                    aprsPanel.ownSsid, aprsPanel.aprsPass)
                    else ap.stop()
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Button {
                text: qsTr("Send beacon")
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                enabled: ap && ap.running
                onClicked: {
                    if (!ap) return
                    if (textTarget.currentIndex === 0) ap.beaconComment = targetField.text
                    else ap.qrtText = targetField.text
                    console.log("[APRS] Panel commit:", targetField.text,
                    "| ap.beaconComment:", ap.beaconComment)
                    ap.beaconNow()
                }
            }
            Button {
                text: qsTr("QRT status")
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                enabled: ap && ap.running
                onClicked: if (ap) ap.sendQrt()
            }
            Button {
                id: trackingButton
                Layout.fillWidth: true
                text: ap && ap.routeActive ? qsTr("Tracking ON") : qsTr("Tracking")
                enabled: ap && ap.running

                onClicked: {
                    if (ap) ap.routeActive = !ap.routeActive }

                contentItem: Text {
                    text: trackingButton.text
                    color: "white"
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }

                background: Rectangle {
                    radius: 8
                    color: !trackingButton.enabled ? "#3a3f4a"
                         : (ap && ap.routeActive)  ? "#2e9e4f"   // green = tracking active
                                                   : "#1f4e8c"   // blue = tracking off
                    border.color: (ap && ap.routeActive) ? "#6fe08f" : "#4a78b5"
                    border.width: 1
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Label { color: "#8899aa"; text: qsTr("Range") }
            ComboBox {
                id: rangeBox
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                model: [10, 25, 50, 80, 100, 200, 500]
                currentIndex: {
                    var i = model.indexOf(aprsPanel.rangeKm)
                    return i >= 0 ? i : 3   // 80 as default
                }
                onActivated: function(index) {
                    aprsPanel.rangeKm = model[index]
                    if (ap && ap.running) ap.setRangeKm(model[index])
                }
            }
        }

        // ──── Transmit interval when moving (faster beacon on the go) ────
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Label { color: "#8899aa"; text: qsTr("Interval when moving") }

            ComboBox {
                id: moveBox
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                textRole: "label"
                model: ListModel { id: moveModel }

                // Suggested values; the currently set value (from the Settings)
                // is additionally added to the list when needed.
                function loadValues() {
                    const cur = ap ? ap.beaconMoveIntervalSec : 20
                    let vals = [1, 2, 5, 10, 15, 20, 30, 45, 60, 120, 300]
                    if (!vals.includes(cur)) { vals.push(cur); vals.sort(function(a, b) { return a - b }) }
                    moveModel.clear()
                    let idx = 0
                    for (let i = 0; i < vals.length; ++i) {
                    const v = vals[i]
                    const label = v >= 60 && v % 60 === 0 ? (v / 60) + " min" : v + " s"
                    moveModel.append({ label: label, sec: v })
                    if (v === cur) idx = i
                    }
                    currentIndex = idx
                }
                Component.onCompleted: loadValues()
                onActivated: function(index) {
                    if (ap) ap.beaconMoveIntervalSec = moveModel.get(index).sec
                }
            }
        }

        // ──── Beacon text (comment behind the position frame) ────
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            ComboBox {
                id: textTarget
                Layout.preferredWidth: 110
                Layout.minimumWidth: 0
                model: [qsTr("Beacon text"), qsTr("QRT text")]   // display only, logic uses currentIndex
                onActivated: function(index) {
                    targetField.text = (index === 0)
                    ? (ap ? ap.beaconComment : "")
                    : (ap ? ap.qrtText : "")
                }
            }
            TextField {
                id: targetField
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                maximumLength: 60
                placeholderText: qsTr("Text for beacon or QRT status")
                Component.onCompleted: text = ap ? ap.beaconComment : ""
                onTextChanged: {
                    if (!ap) return
                    if (textTarget.currentIndex === 0) ap.beaconComment = text
                    else ap.qrtText = text
                }
            }
        }

        // ──── Beacon symbol: collapsible selection (collapses automatically after choosing) ────
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            // Header: shows the current symbol, expands/collapses the list
            Rectangle {
                id: symHeader
                Layout.fillWidth: true
                implicitHeight: 44
                radius: 8
                color: "#243248"
                border.color: "#2a3a52"
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 8
                    spacing: 8

                    Item {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28

                    AprsSymbolIcon {
                    anchors.centerIn: parent
                    visible: aprsPanel.currentSym !== ""
                    sym: aprsPanel.currentSym
                    iconSize: 24
                    }

                    // "Automatic": badge instead of sprite
                    Rectangle {
                    anchors.fill: parent
                    visible: aprsPanel.currentSym === ""
                    radius: 14
                    color: "#26405e"
                    Text {
                    anchors.centerIn: parent
                    text: "A"
                    font.bold: true
                    color: "#4da3ff"
                    }
                    }
                    }

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    elide: Text.ElideRight
                    color: "#e6eef8"
                    text: qsTr("Beacon symbol: %1").arg(aprsPanel.currentSym === ""
                    ? qsTr("Automatic (by SSID)")
                    : aprsPanel.symName(aprsPanel.currentSym))
                    }

                    Label {
                    color: "#4da3ff"
                    font.family: "FontAwesome"
                    text: aprsPanel.symOpen ? "\uf077" : "\uf078"   // chevron up/down
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: aprsPanel.symOpen = !aprsPanel.symOpen
                }
            }

            // List — visible only while expanded
            Rectangle {
                visible: aprsPanel.symOpen
                Layout.fillWidth: true
                implicitHeight: Math.min(symList.contentHeight, 300) + 2
                radius: 8
                color: "#0d1420"
                border.color: "#2a3a52"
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
                    id: panelSymRow
                    required property int index
                    required property string name
                    required property string sym
                    readonly property bool current: aprsPanel.currentSym === sym

                    width: symList.width
                    height: 48
                    color: current ? "#243248" : "transparent"

                    MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                    if (!ap) return
                    ap.aprsSymbol = panelSymRow.sym
                    if (ap.running) ap.beaconNow()   // refresh icon immediately
                    aprsPanel.symOpen = false        // save space: collapse automatically
                    }
                    }

                    RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8

                    Item {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28

                    AprsSymbolIcon {
                    anchors.centerIn: parent
                    visible: panelSymRow.sym !== ""
                    sym: panelSymRow.sym
                    iconSize: 24
                    }

                    // "Automatic": badge instead of sprite
                    Rectangle {
                    anchors.fill: parent
                    visible: panelSymRow.sym === ""
                    radius: 14
                    color: "#26405e"
                    Text {
                    anchors.centerIn: parent
                    text: "A"
                    font.bold: true
                    color: "#4da3ff"
                    }
                    }
                    }

                    Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: panelSymRow.sym === "" ? qsTr("Automatic (by SSID)") : panelSymRow.name
                    color: panelSymRow.current ? "#4da3ff" : "#e6eef8"
                    font.bold: panelSymRow.current
                    elide: Text.ElideRight
                    }

                    Label {
                    visible: panelSymRow.sym !== ""
                    text: panelSymRow.sym
                    color: "#8899aa"
                    font.pixelSize: 11
                    }
                    }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: symListModel.count === 0
                    text: qsTr("No symbols")
                    color: "#8899aa"
                }
            }
        }

        Label {
            color: "#8899aa"
            text: qsTr("RANGE (%1)").arg(ap ? ap.stations.length : 0)
        }

        ListView {
            id: stationList
            Layout.fillWidth: true
            implicitHeight: Math.min(contentHeight, 260)
            clip: true
            spacing: 4
            model: ap ? ap.stations : 0

            delegate: RowLayout {
                width: stationList.width

                AprsSymbolIcon { sym: modelData.sym; iconSize: 20 }
                Label { text: modelData.call; color: "#e6eef8"; font.bold: true }

                Label {
                    text: {
                    var d = aprsPanel.decodeWx(modelData.wx)
                    return d !== "" ? d : modelData.comment
                    }
                    color: "#8899aa"
                    wrapMode: Text.Wrap
                    elide: Text.ElideRight
                    maximumLineCount: 2
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                }

                Label { color: "#8899aa"; text: modelData.compass + " " + modelData.bearing + "°" }

                Label {
                    color: "#4da3ff"
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 72   // fixed width → all km numbers right-aligned
                    text: modelData.distKm < 100
                    ? Number(modelData.distKm).toFixed(1) + " km"
                    : Math.round(modelData.distKm) + " km"
                }
            }

            Text {
                anchors.centerIn: parent
                visible: !ap || ap.stations.length === 0
                text: qsTr("no stations in range (APRS active?)")
                color: "#8899aa"
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            TextField {
                id: toField
                placeholderText: qsTr("Callsign")
                Layout.preferredWidth: 110
                Layout.minimumWidth: 0
            }
            TextField {
                id: msgField
                placeholderText: qsTr("Message")
                Layout.fillWidth: true
                Layout.minimumWidth: 0
            }
            Button {
                text: qsTr("Send")
                enabled: ap && ap.running && toField.text.trim() !== "" && msgField.text.trim() !== ""
                onClicked: {
                    if (!ap) return
                    ap.sendMessage(toField.text, msgField.text)
                    msgField.text = ""
                }
            }
        }

        ListView {
            id: msgList
            Layout.fillWidth: true
            implicitHeight: Math.min(contentHeight, 180)
            clip: true
            spacing: 6
            model: ap ? ap.messages : 0

            delegate: ColumnLayout {
                width: msgList.width
                spacing: 0

                Label {
                    color: "#66788c"
                    font.pixelSize: 11
                    text: (modelData.incoming ? qsTr("◀ from %1") : qsTr("▶ to %1")).arg(modelData.peer)
                    + " · " + modelData.at
                    + (modelData.incoming ? ""
                    : (modelData.acked ? qsTr(" · ACK ✓")
                    : (modelData.failed ? qsTr(" · no ACK") : qsTr(" · waiting for ACK"))))
                }
                Label {
                    text: modelData.text
                    color: modelData.incoming ? "#e6eef8" : "#9fc4ff"
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                }
            }
        }
    }
}