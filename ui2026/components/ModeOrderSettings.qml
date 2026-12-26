/*
    Betriebsarten-Karte: welche Modi im Dialog "Select Mode" erscheinen und
    in welcher Reihenfolge. Daten/Persistenz: C++-Objekt "modeConfig"
    (QSettings ui2026/modes_order, ui2026/modes_enabled).
    GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import "../theme"

Rectangle {
    id: root

    Tokens { id: t }

    readonly property bool available: typeof modeConfig !== "undefined" && modeConfig !== null
    property string hintText: ""
    // One-off hint: drop it on a UI language switch instead of showing the old language
    Connections {
        target: (typeof languageManager !== "undefined") ? languageManager : null
        ignoreUnknownSignals: true
        function onLanguageChanged() { root.hintText = "" }
    }

    implicitHeight: card.implicitHeight + 24
    radius: 12
    color: t.surface
    border.color: t.stroke
    border.width: 1

    Timer {
        id: hintTimer
        interval: 3500
        onTriggered: root.hintText = ""
    }

    ColumnLayout {
        id: card
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 8

        Label {
            text: qsTr("Operating modes")
            font.pixelSize: t.fsBody
            font.bold: true
            color: t.text
        }
        Label {
            Layout.fillWidth: true
            text: qsTr("Checked = mode appears in the \"Select Mode\" dialog. Use the arrows to change the order. "
                       + "The currently selected mode always stays visible in the dialog, even if unchecked here. "
                       + "At least one mode must remain enabled.")
            font.pixelSize: t.fsCaption
            color: t.textMuted
            wrapMode: Text.WordWrap
        }

        Label {
            visible: !root.available
            Layout.fillWidth: true
            text: qsTr("Mode management not available (modeConfig missing).")
            color: t.danger
            font.pixelSize: t.fsSmall
            wrapMode: Text.WordWrap
        }

        Repeater {
            model: root.available ? modeConfig.order : []

            delegate: Rectangle {
                id: row
                required property string modelData
                required property int index
                readonly property bool on: root.available && modeConfig.enabledModes.indexOf(modelData) >= 0

                Layout.fillWidth: true
                implicitHeight: 44
                radius: 10
                color: on ? t.tint(t.accent, 0.08) : t.surface2
                border.color: t.stroke
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    spacing: 6

                    CheckBox {
                        id: box
                        checked: row.on
                        onToggled: {
                            if (!modeConfig.setEnabled(row.modelData, checked)) {
                                checked = Qt.binding(function() { return row.on })
                                root.hintText = qsTr("At least one mode must remain enabled.")
                                hintTimer.restart()
                            }
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        text: row.modelData
                        font.pixelSize: t.fsBody
                        font.bold: row.on
                        color: row.on ? t.text : t.textMuted
                        elide: Text.ElideRight
                        MouseArea {
                            anchors.fill: parent
                            onClicked: { box.toggle(); box.toggled() }
                        }
                    }
                    RoundIconButton {
                        glyph: "\uf077"          // chevron-up
                        glyphSize: 13
                        accessibleName: qsTr("Move up")
                        opacity: row.index > 0 ? 1.0 : 0.3
                        enabled: row.index > 0
                        onClicked: modeConfig.moveUp(row.modelData)
                    }
                    RoundIconButton {
                        glyph: "\uf078"          // chevron-down
                        glyphSize: 13
                        accessibleName: qsTr("Move down")
                        opacity: row.index < modeConfig.order.length - 1 ? 1.0 : 0.3
                        enabled: row.index < modeConfig.order.length - 1
                        onClicked: modeConfig.moveDown(row.modelData)
                    }
                }
            }
        }

        Label {
            visible: root.hintText !== ""
            Layout.fillWidth: true
            text: root.hintText
            color: t.warning
            font.pixelSize: t.fsSmall
            wrapMode: Text.WordWrap
        }

        AppButton {
            Layout.alignment: Qt.AlignLeft
            enabled: root.available
            text: qsTr("Restore defaults")
            glyph: "\uf0e2"              // undo
            onClicked: modeConfig.resetDefaults()
        }
    }
}
