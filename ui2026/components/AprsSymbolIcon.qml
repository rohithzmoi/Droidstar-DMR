import QtQuick

// Draws an APRS symbol (two characters, e.g. "/>") from the bundled
// aprs.fi sprite sheets. Grid: 16 columns in ASCII order,
// cell index = ASCII code - 33, sheet 0 = primary table ('/'), sheet 1 = '\\'.
Canvas {
    id: root

    property string sym: "/>"
    property real iconSize: 24

    readonly property string sheetBase: "qrc:/DroidStar/images"

    width: iconSize
    height: iconSize
    antialiasing: true
    renderStrategy: Canvas.Immediate

    readonly property string table: sym.length > 0 ? sym.charAt(0) : "/"
    readonly property string code: sym.length > 1 ? sym.charAt(1) : ""
    readonly property int cellIdx: {
        if (code === "") return -1
        var a = code.charCodeAt(0)
        return isNaN(a) ? -1 : a - 33
    }
    readonly property bool valid:
        (table === "/" || table === "\\") && cellIdx >= 0 && cellIdx <= 93
    readonly property string sheetUrl: !valid ? ""
        : sheetBase + (table === "\\" ? "/aprs-symbols-24-1-2x.png"
                    : "/aprs-symbols-24-0-2x.png")

    onSymChanged: requestPaint()
    onWidthChanged: requestPaint()
    onImageLoaded: requestPaint()
    Component.onCompleted: {
        loadImage(sheetBase + "/aprs-symbols-24-0-2x.png")
        loadImage(sheetBase + "/aprs-symbols-24-1-2x.png")
        requestPaint()
    }

    onPaint: {
        var ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        if (valid && isImageLoaded(sheetUrl)) {
            ctx.drawImage(sheetUrl,
                    (cellIdx % 16) * 48, Math.floor(cellIdx / 16) * 48,
                    48, 48, 0, 0, width, height)
            return
        }
        ctx.fillStyle = "#33415c"
        ctx.beginPath()
        ctx.arc(width / 2, height / 2, width / 2 - 1, 0, Math.PI * 2)
        ctx.fill()
        if (code !== "") {
            ctx.fillStyle = "#e6eef8"
            ctx.font = Math.round(width * 0.6) + "px sans-serif"
            ctx.textAlign = "center"
            ctx.textBaseline = "middle"
            ctx.fillText(code, width / 2, height / 2 + 1)
        }
    }
}
