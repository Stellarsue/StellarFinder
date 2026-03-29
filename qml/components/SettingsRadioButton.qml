import QtQuick
import QtQuick.Controls

RadioButton {
    id: control

    property string description: ""
    property bool compact: false
    property color accentColor: "#0A84FF"
    property color textColor: "#27272B"
    property color secondaryTextColor: "#6E7078"
    property color borderColor: "#CDD3DE"
    property color hoverFillColor: "#F6F8FC"
    property color checkedFillColor: "#EAF2FF"
    property color checkedBorderColor: "#CFE0FF"

    implicitWidth: compact ? 118 : 224
    implicitHeight: compact ? 34 : Math.max(40, description.length > 0 ? 52 : 36)
    spacing: compact ? 8 : 10
    padding: 0
    leftPadding: (compact ? 10 : 12) + (compact ? 16 : 18) + spacing
    rightPadding: 12
    topPadding: compact ? 5 : (description.length > 0 ? 8 : 6)
    bottomPadding: compact ? 5 : (description.length > 0 ? 8 : 6)
    hoverEnabled: true

    indicator: Rectangle {
        x: compact ? 10 : 12
        y: Math.round((control.height - height) / 2)
        width: compact ? 16 : 18
        height: compact ? 16 : 18
        radius: width / 2
        color: "#FFFFFF"
        border.width: 1.5
        border.color: control.checked ? control.accentColor : control.borderColor

        Rectangle {
            anchors.centerIn: parent
            width: compact ? 7 : 8
            height: compact ? 7 : 8
            radius: width / 2
            color: control.accentColor
            visible: control.checked
        }
    }

    contentItem: Column {
        spacing: descriptionLabel.visible ? 2 : 0

        Label {
            text: control.text
            font.pixelSize: 12
            font.weight: Font.Medium
            color: control.textColor
            elide: Text.ElideRight
        }

        Label {
            id: descriptionLabel
            text: control.description
            visible: !control.compact && control.description.length > 0
            font.pixelSize: 11
            color: control.secondaryTextColor
            wrapMode: Text.Wrap
        }
    }

    background: Rectangle {
        radius: 10
        color: control.checked
               ? control.checkedFillColor
               : (control.hovered ? control.hoverFillColor : "transparent")
        border.width: control.checked ? 1 : 0
        border.color: control.checked ? control.checkedBorderColor : "transparent"
    }
}
