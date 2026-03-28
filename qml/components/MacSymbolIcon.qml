import QtQuick

Item {
    id: root

    property string symbolName: "questionmark.circle"
    property color tintColor: "#6E6E73"
    property int pointSize: Math.max(12, Math.round(Math.min(width, height)))
    property string weight: "regular"
    property string fallbackSymbolName: "questionmark.circle"

    implicitWidth: 18
    implicitHeight: 18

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
        sourceSize.width: root.pointSize
        sourceSize.height: root.pointSize
        fillMode: Image.PreserveAspectFit
        smooth: true
        cache: true
    }
}

