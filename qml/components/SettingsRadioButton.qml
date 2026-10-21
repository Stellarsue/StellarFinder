import QtQuick
import QtQuick.Controls

RadioButton {
    id: control

    function withAlpha(color, alpha) {
        return Qt.rgba(color.r, color.g, color.b, alpha)
    }

    readonly property bool darkAppearance: Application.styleHints.colorScheme === Qt.Dark

    property string description: ""
    property bool compact: false
    property color accentColor: palette.highlight
    property color textColor: palette.windowText
    property color secondaryTextColor: palette.placeholderText
    property color borderColor: withAlpha(palette.dark, darkAppearance ? 0.52 : 0.34)
    property color hoverFillColor: withAlpha(palette.highlight, darkAppearance ? 0.16 : 0.08)
    property color checkedFillColor: "transparent"
    property color checkedBorderColor: "transparent"

    implicitWidth: compact ? 108 : 214
    implicitHeight: compact ? 28 : Math.max(30, description.length > 0 ? 46 : 30)
    spacing: compact ? 7 : 8
    padding: 0
    leftPadding: (compact ? 8 : 9) + 16 + spacing
    rightPadding: 9
    topPadding: compact ? 4 : (description.length > 0 ? 6 : 4)
    bottomPadding: compact ? 4 : (description.length > 0 ? 6 : 4)
    hoverEnabled: true

    indicator: Item {
        x: control.compact ? 8 : 9
        y: Math.round((control.height - height) / 2)
        width: 16
        height: 16
        opacity: control.enabled ? 1 : 0.42

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: width / 2
            color: "transparent"
            border.width: 2
            border.color: control.withAlpha(control.accentColor, 0.46)
            visible: control.visualFocus
        }

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: control.checked ? control.accentColor : control.palette.base
            border.width: control.checked ? 0 : 1
            border.color: control.borderColor

            Rectangle {
                anchors.centerIn: parent
                width: 5
                height: 5
                radius: width / 2
                color: control.palette.highlightedText
                visible: control.checked
            }
        }
    }

    contentItem: Column {
        spacing: descriptionLabel.visible ? 1 : 0
        opacity: control.enabled ? 1 : 0.45

        Label {
            width: parent.width
            text: control.text
            font.pixelSize: 12
            font.weight: Font.Normal
            color: control.textColor
            elide: Text.ElideRight
        }

        Label {
            id: descriptionLabel
            width: parent.width
            text: control.description
            visible: !control.compact && control.description.length > 0
            font.pixelSize: 11
            color: control.secondaryTextColor
            wrapMode: Text.Wrap
        }
    }

    background: Rectangle {
        radius: 6
        color: control.hovered ? control.hoverFillColor : "transparent"
        border.width: 0
    }
}
