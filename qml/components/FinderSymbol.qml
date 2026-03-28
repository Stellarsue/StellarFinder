import QtQuick

Canvas {
    id: root

    property string kind: "arrowLeft"
    property color strokeColor: "#6B6B73"
    property real strokeWidth: 1.8

    implicitWidth: 16
    implicitHeight: 16
    antialiasing: true

    onKindChanged: requestPaint()
    onStrokeColorChanged: requestPaint()
    onStrokeWidthChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    function strokeRoundedRect(x, y, w, h, r) {
        const ctx = getContext("2d")
        const radius = Math.min(r, w / 2, h / 2)
        ctx.beginPath()
        ctx.moveTo(x + radius, y)
        ctx.lineTo(x + w - radius, y)
        ctx.quadraticCurveTo(x + w, y, x + w, y + radius)
        ctx.lineTo(x + w, y + h - radius)
        ctx.quadraticCurveTo(x + w, y + h, x + w - radius, y + h)
        ctx.lineTo(x + radius, y + h)
        ctx.quadraticCurveTo(x, y + h, x, y + h - radius)
        ctx.lineTo(x, y + radius)
        ctx.quadraticCurveTo(x, y, x + radius, y)
        ctx.stroke()
    }

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.clearRect(0, 0, width, height)
        ctx.strokeStyle = strokeColor
        ctx.lineWidth = strokeWidth
        ctx.lineCap = "round"
        ctx.lineJoin = "round"

        const w = width
        const h = height

        function line(x1, y1, x2, y2) {
            ctx.beginPath()
            ctx.moveTo(x1 * w, y1 * h)
            ctx.lineTo(x2 * w, y2 * h)
            ctx.stroke()
        }

        function dot(x, y, r) {
            ctx.beginPath()
            ctx.arc(x * w, y * h, r * Math.min(w, h), 0, Math.PI * 2)
            ctx.fillStyle = strokeColor
            ctx.fill()
        }

        switch (kind) {
        case "arrowLeft":
            line(0.64, 0.18, 0.32, 0.5)
            line(0.32, 0.5, 0.64, 0.82)
            break
        case "arrowRight":
            line(0.36, 0.18, 0.68, 0.5)
            line(0.68, 0.5, 0.36, 0.82)
            break
        case "arrowUp":
            line(0.2, 0.58, 0.5, 0.28)
            line(0.5, 0.28, 0.8, 0.58)
            line(0.5, 0.28, 0.5, 0.8)
            break
        case "grid":
            strokeRoundedRect(w * 0.14, h * 0.14, w * 0.24, h * 0.24, 2)
            strokeRoundedRect(w * 0.62, h * 0.14, w * 0.24, h * 0.24, 2)
            strokeRoundedRect(w * 0.14, h * 0.62, w * 0.24, h * 0.24, 2)
            strokeRoundedRect(w * 0.62, h * 0.62, w * 0.24, h * 0.24, 2)
            break
        case "list":
            dot(0.18, 0.22, 0.05)
            dot(0.18, 0.5, 0.05)
            dot(0.18, 0.78, 0.05)
            line(0.34, 0.22, 0.86, 0.22)
            line(0.34, 0.5, 0.86, 0.5)
            line(0.34, 0.78, 0.86, 0.78)
            break
        case "columns":
            strokeRoundedRect(w * 0.12, h * 0.16, w * 0.24, h * 0.68, 2)
            strokeRoundedRect(w * 0.38, h * 0.16, w * 0.24, h * 0.68, 2)
            strokeRoundedRect(w * 0.64, h * 0.16, w * 0.24, h * 0.68, 2)
            break
        case "gallery":
            strokeRoundedRect(w * 0.12, h * 0.18, w * 0.76, h * 0.56, 2)
            line(0.2, 0.64, 0.42, 0.42)
            line(0.42, 0.42, 0.56, 0.54)
            line(0.56, 0.54, 0.72, 0.36)
            dot(0.68, 0.3, 0.045)
            break
        case "search":
            ctx.beginPath()
            ctx.arc(w * 0.44, h * 0.44, Math.min(w, h) * 0.24, 0, Math.PI * 2)
            ctx.stroke()
            line(0.62, 0.62, 0.82, 0.82)
            break
        case "more":
            dot(0.24, 0.5, 0.055)
            dot(0.5, 0.5, 0.055)
            dot(0.76, 0.5, 0.055)
            break
        default:
            line(0.2, 0.2, 0.8, 0.8)
            line(0.8, 0.2, 0.2, 0.8)
            break
        }
    }
}

