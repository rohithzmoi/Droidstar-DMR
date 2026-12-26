/*
    Rundes Logo eines Rufzeichen-Links. Ohne geladenes Logo: Anfangsbuchstabe
    auf farbigem Kreis.
    GPL-3.0-or-later
*/

import QtQuick

Item {
    id: root

    property string name: ""
    property string iconFile: ""
    property bool loading: false
    property int size: 26

    implicitWidth: size
    implicitHeight: size

    readonly property bool hasImage: iconFile !== "" && img.status === Image.Ready
    readonly property color fallbackColor: {
        var h = 0
        for (var i = 0; i < name.length; ++i) h = (h * 31 + name.charCodeAt(i)) % 360
        return Qt.hsla(h / 360.0, 0.55, 0.45, 1.0)
    }

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: root.hasImage ? "white" : root.fallbackColor
        border.color: Qt.rgba(1, 1, 1, 0.25)
        border.width: 1
    }
    Image {
        id: img
        anchors.centerIn: parent
        width: root.size - 6
        height: root.size - 6
        source: root.iconFile
        sourceSize.width: 96
        sourceSize.height: 96
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        cache: false
        visible: root.hasImage
    }
    Text {
        anchors.centerIn: parent
        visible: !root.hasImage
        text: root.loading ? "…" : (root.name.length > 0 ? root.name.charAt(0).toUpperCase() : "?")
        color: "white"
        font.pixelSize: Math.round(root.size * 0.5)
        font.bold: true
    }
}
