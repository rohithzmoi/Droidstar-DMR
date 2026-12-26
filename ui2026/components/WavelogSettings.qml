/*
    Card "Login \ Wavelog": Wavelog URL + API key (rw) + station profile.
    Logic/network: C++ object "wavelogClient" (wavelog.h/.cpp).
    The API key is never displayed; an empty field keeps the saved key.
    GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import "../theme"

Rectangle {
    id: root

    Tokens { id: t }

    property int columns: 2
    readonly property bool available: typeof wavelogClient !== "undefined" && wavelogClient !== null

    // Currently selected station profile (before saving)
    property string selStationId: available ? wavelogClient.stationId : ""
    property string selStationName: available ? wavelogClient.stationName : ""

    readonly property var stationLabels: {
        var out = []
        if (!available) return out
        var list = wavelogClient.stations
        for (var i = 0; i < list.length; ++i) out.push(list[i].label)
        return out
    }
    readonly property string selStationLabel: {
        if (!available) return ""
        var list = wavelogClient.stations
        for (var i = 0; i < list.length; ++i)
            if (String(list[i].id) === selStationId) return list[i].label
        if (selStationId === "") return ""
        return (selStationName !== "" ? selStationName : qsTr("Station")) + " (ID " + selStationId + ")"
    }

    function reloadFields() {
        if (!available) return
        urlField.text = wavelogClient.url
        keyField.text = ""
        bandField.text = wavelogClient.band
        freqField.text = wavelogClient.freq
        rstField.text = wavelogClient.rstDefault
        selStationId = wavelogClient.stationId
        selStationName = wavelogClient.stationName
    }

    Component.onCompleted: reloadFields()

    implicitHeight: card.implicitHeight + 24
    radius: 12
    color: t.surface
    border.color: t.stroke
    border.width: 1

    Connections {
        target: root.available ? wavelogClient : null
        ignoreUnknownSignals: true
        function onStationsResult(ok, message) {
            // After a successful test, automatically suggest the first active profile
            if (!ok || root.selStationId !== "") return
            var list = wavelogClient.stations
            for (var i = 0; i < list.length; ++i) {
                if (list[i].active) { root.selStationId = String(list[i].id); root.selStationName = list[i].name; return }
            }
            if (list.length > 0) { root.selStationId = String(list[0].id); root.selStationName = list[0].name }
        }
    }

    ColumnLayout {
        id: card
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Label {
                Layout.fillWidth: true
                text: qsTr("Wavelog logbook")
                font.pixelSize: t.fsBody
                font.bold: true
                color: t.text
            }
            Rectangle {
                visible: root.available
                radius: 8
                implicitHeight: 22
                implicitWidth: badgeLabel.implicitWidth + 16
                color: t.tint(root.available && wavelogClient.loggedIn ? t.success : t.textMuted, 0.15)
                Label {
                    id: badgeLabel
                    anchors.centerIn: parent
                    text: root.available && wavelogClient.loggedIn ? qsTr("Logged in") : qsTr("Not logged in")
                    font.pixelSize: t.fsCaption
                    font.bold: true
                    color: root.available && wavelogClient.loggedIn ? t.success : t.textMuted
                }
            }
        }
        Label {
            Layout.fillWidth: true
            text: qsTr("All you need is the address of your Wavelog installation and an API key with read and write permission "
                    + "(Wavelog → user menu → API Keys → \"Create a read & write key\"). No password needed.")
            font.pixelSize: t.fsCaption
            color: t.textMuted
            wrapMode: Text.WordWrap
        }

        GridLayout {
            Layout.fillWidth: true
            columns: root.columns
            columnSpacing: 10
            rowSpacing: 8

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 4
                Label { text: qsTr("Wavelog URL"); font.pixelSize: t.fsCaption; color: t.textMuted }
                AppTextField {
                    id: urlField
                    Layout.fillWidth: true
                    placeholderText: qsTr("https://log.example.com")
                    inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 4
                Label { text: qsTr("API key"); font.pixelSize: t.fsCaption; color: t.textMuted }
                AppTextField {
                    id: keyField
                    Layout.fillWidth: true
                    echoMode: TextInput.Password
                    placeholderText: root.available && wavelogClient.apiKeySet
                    ? qsTr("saved – leave empty to keep")
                    : qsTr("Paste API key (rw)")
                    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                }
            }
        }

        AppButton {
            Layout.alignment: Qt.AlignLeft
            enabled: root.available && !wavelogClient.busy
                    && urlField.text.trim() !== "" && (keyField.text.trim() !== "" || wavelogClient.apiKeySet)
            busy: root.available && wavelogClient.busy
            tone: "primary"
            glyph: "\uf0c1"              // link
            text: qsTr("Test connection")
            onClicked: wavelogClient.testLogin(urlField.text, keyField.text)
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            Label { text: qsTr("Station profile"); font.pixelSize: t.fsCaption; color: t.textMuted }
            SearchableComboSheet {
                Layout.fillWidth: true
                model: root.stationLabels
                currentText: root.selStationLabel
                displayText: root.selStationLabel
                placeholderText: root.stationLabels.length > 0 ? qsTr("Select station profile…")
                    : qsTr("Press \"Test connection\" first")
                sheetTitle: qsTr("Wavelog station profile")
                onActivated: function(index, text) {
                    var st = wavelogClient.stations[index]
                    if (st) { root.selStationId = String(st.id); root.selStationName = st.name }
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: root.columns >= 2 ? 3 : 1
            columnSpacing: 10
            rowSpacing: 8

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 4
                Label { text: qsTr("Default band"); font.pixelSize: t.fsCaption; color: t.textMuted }
                AppTextField {
                    id: bandField
                    Layout.fillWidth: true
                    placeholderText: "2m"
                    inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 4
                Label { text: qsTr("Default frequency (MHz)"); font.pixelSize: t.fsCaption; color: t.textMuted }
                AppTextField {
                    id: freqField
                    Layout.fillWidth: true
                    placeholderText: "144.500"
                    inputMethodHints: Qt.ImhFormattedNumbersOnly
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 4
                Label { text: qsTr("RST (sent/received)"); font.pixelSize: t.fsCaption; color: t.textMuted }
                AppTextField {
                    id: rstField
                    Layout.fillWidth: true
                    placeholderText: "59"
                    inputMethodHints: Qt.ImhDigitsOnly
                }
            }
        }
        Label {
            Layout.fillWidth: true
            text: qsTr("Network QSOs (FM-Funknetz, DMR, YSF, D-STAR …) have no real RF frequency, but Wavelog requires a band. "
                    + "Enter the band/frequency of your hotspot or radio link here (default 2m / 144.500 MHz). "
                    + "PROP_MODE = INTERNET is also set so the QSOs are recognisable as internet contacts. "
                    + "If only the frequency is set, the band is derived from it.")
            font.pixelSize: t.fsCaption
            color: t.textMuted
            wrapMode: Text.WordWrap
        }

        Flow {
            Layout.fillWidth: true
            spacing: 8
            AppButton {
                enabled: root.available && !wavelogClient.busy
                tone: "success"
                glyph: "\uf0c7"          // save
                text: qsTr("Save")
                onClicked: {
                    wavelogClient.save(urlField.text, keyField.text, root.selStationId, root.selStationName,
                    bandField.text, freqField.text, rstField.text)
                    root.reloadFields()
                }
            }
            AppButton {
                enabled: root.available && (wavelogClient.apiKeySet || wavelogClient.url !== "")
                tone: "danger"
                glyph: "\uf08b"          // sign-out
                text: qsTr("Log out")
                onClicked: {
                    wavelogClient.logout()
                    root.reloadFields()
                }
            }
        }

        Label {
            Layout.fillWidth: true
            visible: text !== ""
            text: root.available ? wavelogClient.statusText : qsTr("Wavelog integration not available.")
            font.pixelSize: t.fsSmall
            color: t.text
            wrapMode: Text.WordWrap
        }
    }
}