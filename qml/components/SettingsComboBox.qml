import QtQuick
import QtQuick.Controls

ComboBox {
    id: control

    property color textColor: "#27272B"
    property color secondaryTextColor: "#6E7078"
    property color borderColor: "#D7DCE6"
    property color hoverBorderColor: "#C6CEDC"
    property color fillColor: "#F7F8FB"
    property color hoverFillColor: "#F1F4FA"
    property color pressedFillColor: "#EBEFF6"
    property color popupFillColor: "#FFFFFF"
    property color popupBorderColor: "#D9DEE8"
    property color highlightFillColor: "#EAF2FF"
    property color highlightTextColor: "#1458B5"

    implicitWidth: 196
    implicitHeight: 32
    leftPadding: 12
    rightPadding: 30
    topPadding: 6
    bottomPadding: 6
    spacing: 8
    hoverEnabled: true

    delegate: ItemDelegate {
        required property int index
        required property var modelData

        width: ListView.view ? ListView.view.width : control.width
        height: 30
        hoverEnabled: true
        highlighted: control.highlightedIndex === index
        padding: 0

        contentItem: Label {
            leftPadding: 12
            rightPadding: 12
            text: typeof modelData === "string" ? modelData : control.textAt(index)
            font.pixelSize: 12
            font.weight: highlighted ? Font.Medium : Font.Normal
            color: highlighted ? control.highlightTextColor : control.textColor
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        background: Rectangle {
            radius: 8
            color: highlighted
                   ? control.highlightFillColor
                   : (parent.hovered ? "#F6F8FC" : "transparent")
        }
    }

    indicator: MacSymbolIcon {
        x: control.width - width - 10
        y: Math.round((control.height - height) / 2)
        width: 12
        height: 12
        pointSize: 11
        weight: "semibold"
        symbolName: "chevron.up.chevron.down"
        tintColor: control.enabled ? control.secondaryTextColor : Qt.rgba(0.431, 0.439, 0.471, 0.42)
    }

    contentItem: Label {
        leftPadding: control.leftPadding
        rightPadding: control.indicator.width + 12
        text: control.displayText
        font.pixelSize: 12
        font.weight: Font.Medium
        color: control.enabled ? control.textColor : Qt.rgba(0.153, 0.153, 0.169, 0.42)
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    background: Rectangle {
        radius: 10
        color: {
            if (!control.enabled)
                return "#F8F8FA"
            if (control.pressed)
                return control.pressedFillColor
            if (control.hovered)
                return control.hoverFillColor
            return control.fillColor
        }
        border.width: 1
        border.color: {
            if (!control.enabled)
                return "#E6E8EE"
            if (control.visualFocus || control.popup.visible)
                return control.hoverBorderColor
            return control.borderColor
        }
    }

    popup: Popup {
        y: control.height + 6
        width: Math.max(control.width, 214)
        padding: 6
        implicitHeight: Math.min(contentItem.implicitHeight + topPadding + bottomPadding, 240)

        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: control.popup.visible ? control.delegateModel : null
            currentIndex: control.highlightedIndex
            spacing: 2
            ScrollIndicator.vertical: ScrollIndicator {}
        }

        background: Rectangle {
            radius: 12
            color: control.popupFillColor
            border.width: 1
            border.color: control.popupBorderColor
        }
    }
}
