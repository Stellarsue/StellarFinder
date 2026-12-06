import QtQuick

Item {
    id: root

    property string symbolName: "questionmark.circle"
    property color tintColor: Qt.rgba(systemPalette.text.r,
                                      systemPalette.text.g,
                                      systemPalette.text.b,
                                      0.68)
    property int iconSize: 0
    property int pointSize: Math.max(12, Math.round(Math.min(width, height)))
    property string weight: "regular"
    property string fallbackSymbolName: semanticFallback(symbolName)

    implicitWidth: iconSize > 0 ? iconSize : 18
    implicitHeight: iconSize > 0 ? iconSize : 18

    Accessible.ignored: true

    SystemPalette {
        id: systemPalette
    }

    function semanticFallback(name) {
        const fallbacks = {
            "sparkle.magnifyingglass": "magnifyingglass",
            "point.3.connected.trianglepath.dotted": "circle.grid.cross",
            "doc.text.magnifyingglass": "doc.text",
            "externaldrive.badge.plus": "externaldrive",
            "tray.and.arrow.down": "tray",
            "key.horizontal": "key",
            "person.badge.key": "person.crop.circle.badge.checkmark",
            "list.clipboard": "list.bullet.rectangle",
            "arrow.up.arrow.down": "arrow.up.arrow.down.circle",
            "arrow.up.arrow.down.circle": "arrow.up.arrow.down",
            "arrow.up.arrow.down.square": "arrow.up.arrow.down",
            "rectangle.leadinghalf.inset.filled": "sidebar.left",
            "chevron.backward": "chevron.left",
            "chevron.forward": "chevron.right",
            "rectangle.stack": "rectangle.grid.1x2",
            "chevron.up": "arrow.up",
            "house.fill": "house",
            "doc.text.fill": "doc.text",
            "arrow.down.circle.fill": "arrow.down.circle",
            "photo.fill": "photo",
            "film.fill": "film",
            "square.grid.2x2.fill": "square.grid.2x2",
            "icloud.fill": "icloud",
            "cloud.fill": "cloud",
            "internaldrive.fill": "internaldrive",
            "externaldrive.fill": "externaldrive",
            "tray.and.arrow.down.fill": "tray.and.arrow.down",
            "checkmark.seal.fill": "checkmark.seal",
            "key.horizontal.fill": "key.horizontal",
            "list.clipboard.fill": "list.clipboard",
            "trash.fill": "trash",
            "info.circle.fill": "info.circle",
            "gearshape.fill": "gearshape"
        }
        return fallbacks[name] || "questionmark.circle"
    }

    function colorToken(value) {
        const text = value.toString()
        return text.startsWith("#") ? text.slice(1) : text
    }

    Image {
        anchors.fill: parent
        source: root.symbolName.length > 0
                ? "image://macsymbols/"
                  + encodeURIComponent(root.symbolName)
                  + "/"
                  + root.pointSize
                  + "/"
                  + root.weight
                  + "/"
                  + root.colorToken(root.tintColor)
                  + "/"
                  + encodeURIComponent(root.fallbackSymbolName)
                : ""
        sourceSize.width: Math.max(1, Math.round(root.pointSize * Screen.devicePixelRatio))
        sourceSize.height: Math.max(1, Math.round(root.pointSize * Screen.devicePixelRatio))
        fillMode: Image.PreserveAspectFit
        smooth: true
        cache: true
    }
}
