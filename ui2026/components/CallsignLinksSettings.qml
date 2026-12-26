/*
    Einstellungs-Karte "Rufzeichen-Links": Liste der Logo-Buttons der Live
    Activity verwalten (an/aus, Reihenfolge, bearbeiten, löschen, hinzufügen,
    Logo neu laden, Standard wiederherstellen).
    Daten/Persistenz/Logo-Abruf: C++-Objekt "callsignLinks".
    GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import "../theme"

Rectangle {
    id: root

    Tokens { id: t }

    readonly property bool available: typeof callsignLinks !== "undefined" && callsignLinks !== null
    property string editId: ""          // Eintrag im Bearbeiten-Modus
    property string confirmDeleteId: ""
    property string formError: ""
    property string testCall: "DB0AA"

    implicitHeight: card.implicitHeight + 24
    radius: 12
    color: t.surface
    border.color: t.stroke
    border.width: 1

    ColumnLayout {
        id: card
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 8

        Label {
            text: qsTr("Callsign links")
            font.pixelSize: t.fsBody
            font.bold: true
            color: t.text
        }
        Label {
            Layout.fillWidth: true
            text: qsTr("The logos appear in Live Activity next to the callsign. A tap opens the callsign's page in the browser. "
                       + "In the URL, {CALL} stands for the callsign (e.g. DL1NGH or DL1NGH/P), {BASECALL} for the callsign without /P. "
                       + "Without a placeholder only the page is opened and the callsign is copied to the clipboard. "
                       + "The website's logo is loaded automatically.")
            font.pixelSize: t.fsCaption
            color: t.textMuted
            wrapMode: Text.WordWrap
        }

        Label {
            visible: !root.available
            text: qsTr("Callsign links not available (callsignLinks missing).")
            color: t.danger
            font.pixelSize: t.fsSmall
        }
        Label {
            visible: root.available && callsignLinks.links.length === 0
            text: qsTr("No links yet – add one below or restore defaults.")
            color: t.textMuted
            font.pixelSize: t.fsSmall
        }

        // Repeater in einer einfachen Column (nicht direkt im ColumnLayout),
        // damit QQuickLayout beim Neuaufbau der Liste nicht abstuerzt.
        Column {
            Layout.fillWidth: true
            spacing: 8
        Repeater {
            model: root.available ? callsignLinks.links : []

            delegate: Rectangle {
                id: entry
                required property var modelData
                required property int index
                readonly property bool editing: root.editId === modelData.id
                readonly property int count: callsignLinks.links.length

                width: parent ? parent.width : 0
                implicitHeight: entryCol.implicitHeight + 12
                radius: 10
                color: modelData.enabled ? t.tint(t.accent, 0.08) : t.surface2
                border.color: editing ? t.accent : t.stroke
                border.width: 1

                ColumnLayout {
                    id: entryCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 6
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        CheckBox {
                            checked: entry.modelData.enabled
                            onToggled: callsignLinks.setEnabled(entry.modelData.id, checked)
                        }
                        LinkIcon {
                            size: 28
                            name: entry.modelData.name
                            iconFile: entry.modelData.iconFile
                            loading: entry.modelData.loading
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 0
                            Label {
                                Layout.fillWidth: true
                                text: entry.modelData.name
                                font.pixelSize: t.fsBody
                                font.bold: true
                                color: entry.modelData.enabled ? t.text : t.textMuted
                                elide: Text.ElideRight
                            }
                            Label {
                                Layout.fillWidth: true
                                text: entry.modelData.url + (entry.modelData.hasPlaceholder ? "" : qsTr("  (page only)"))
                                font.pixelSize: t.fsCaption
                                color: t.textMuted
                                elide: Text.ElideMiddle
                            }
                        }
                        RoundIconButton {
                            glyph: "\uf077"
                            glyphSize: 12
                            accessibleName: qsTr("Move up")
                            enabled: entry.index > 0
                            opacity: enabled ? 1 : 0.3
                            onClicked: callsignLinks.moveUp(entry.modelData.id)
                        }
                        RoundIconButton {
                            glyph: "\uf078"
                            glyphSize: 12
                            accessibleName: qsTr("Move down")
                            enabled: entry.index < entry.count - 1
                            opacity: enabled ? 1 : 0.3
                            onClicked: callsignLinks.moveDown(entry.modelData.id)
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: 6
                        AppButton {
                            text: entry.editing ? qsTr("Close") : qsTr("Edit")
                            glyph: "\uf044"
                            onClicked: {
                                root.formError = ""
                                if (entry.editing) { root.editId = ""; return }
                                root.editId = entry.modelData.id
                                editName.text = entry.modelData.name
                                editUrl.text = entry.modelData.url
                                editIcon.text = entry.modelData.iconUrl
                            }
                        }
                        AppButton {
                            text: entry.modelData.loading ? qsTr("Loading …") : qsTr("Reload logo")
                            glyph: "\uf021"
                            busy: entry.modelData.loading
                            enabled: !entry.modelData.loading
                            onClicked: callsignLinks.reloadIcon(entry.modelData.id)
                        }
                        AppButton {
                            text: qsTr("Test (%1)").arg(root.testCall)
                            glyph: "\uf08e"
                            onClicked: {
                                var m = callsignLinks.open(entry.modelData.id, root.testCall)
                                if (m !== "") root.formError = m
                            }
                        }
                        AppButton {
                            tone: root.confirmDeleteId === entry.modelData.id ? "danger" : "neutral"
                            text: root.confirmDeleteId === entry.modelData.id ? qsTr("Really delete?") : qsTr("Delete")
                            glyph: "\uf1f8"
                            onClicked: {
                                if (root.confirmDeleteId === entry.modelData.id) {
                                    root.confirmDeleteId = ""
                                    if (root.editId === entry.modelData.id) root.editId = ""
                                    callsignLinks.remove(entry.modelData.id)
                                } else {
                                    root.confirmDeleteId = entry.modelData.id
                                    confirmTimer.restart()
                                }
                            }
                        }
                    }

                    // Bearbeiten
                    ColumnLayout {
                        visible: entry.editing
                        Layout.fillWidth: true
                        spacing: 4
                        Label { text: qsTr("Name"); font.pixelSize: t.fsCaption; color: t.textMuted }
                        AppTextField { id: editName; Layout.fillWidth: true }
                        Label { text: qsTr("URL template"); font.pixelSize: t.fsCaption; color: t.textMuted }
                        AppTextField {
                            id: editUrl
                            Layout.fillWidth: true
                            inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                        }
                        Label { text: qsTr("Custom logo URL (optional)"); font.pixelSize: t.fsCaption; color: t.textMuted }
                        AppTextField {
                            id: editIcon
                            Layout.fillWidth: true
                            placeholderText: qsTr("empty = automatic")
                            inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                        }
                        AppButton {
                            tone: "success"
                            glyph: "\uf0c7"
                            text: qsTr("Save")
                            onClicked: {
                                var err = callsignLinks.update(entry.modelData.id, editName.text, editUrl.text, editIcon.text)
                                root.formError = err
                                if (err === "") root.editId = ""
                            }
                        }
                    }
                }
            }
        }
        }

        Timer {
            id: confirmTimer
            interval: 4000
            onTriggered: root.confirmDeleteId = ""
        }

        // Hinzufügen
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: addCol.implicitHeight + 16
            radius: 10
            color: t.surface2
            border.color: t.stroke
            border.width: 1

            ColumnLayout {
                id: addCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 8
                spacing: 4

                Label { text: qsTr("Add new link"); font.pixelSize: t.fsSmall; font.bold: true; color: t.text }
                Label { text: qsTr("Name"); font.pixelSize: t.fsCaption; color: t.textMuted }
                AppTextField {
                    id: addName
                    Layout.fillWidth: true
                    placeholderText: qsTr("e.g. IK3QAR")
                }
                Label { text: qsTr("URL template"); font.pixelSize: t.fsCaption; color: t.textMuted }
                AppTextField {
                    id: addUrl
                    Layout.fillWidth: true
                    placeholderText: "https://www.ik3qar.it/manager/man_result.php?call={CALL}"
                    inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                }
                Label { text: qsTr("Custom logo URL (optional)"); font.pixelSize: t.fsCaption; color: t.textMuted }
                AppTextField {
                    id: addIcon
                    Layout.fillWidth: true
                    placeholderText: qsTr("empty = fetch logo automatically from the website")
                    inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                }
                AppButton {
                    Layout.topMargin: 4
                    enabled: root.available && addUrl.text.trim() !== ""
                    tone: "primary"
                    glyph: "\uf067"
                    text: qsTr("Add")
                    onClicked: {
                        var err = callsignLinks.add(addName.text, addUrl.text, addIcon.text)
                        root.formError = err
                        if (err === "") { addName.text = ""; addUrl.text = ""; addIcon.text = "" }
                    }
                }
            }
        }

        Label {
            Layout.fillWidth: true
            visible: root.formError !== ""
            text: root.formError
            color: t.danger
            font.pixelSize: t.fsSmall
            wrapMode: Text.WordWrap
        }
        Label {
            Layout.fillWidth: true
            visible: text !== ""
            text: root.available ? callsignLinks.statusText : ""
            color: t.textMuted
            font.pixelSize: t.fsSmall
            wrapMode: Text.WordWrap
        }

        Flow {
            Layout.fillWidth: true
            spacing: 8
            AppButton {
                enabled: root.available
                text: qsTr("Reload all logos")
                glyph: "\uf021"
                onClicked: callsignLinks.reloadAllIcons()
            }
            AppButton {
                enabled: root.available
                text: qsTr("Restore defaults")
                glyph: "\uf0e2"
                onClicked: { root.editId = ""; callsignLinks.resetDefaults() }
            }
        }
    }
}
