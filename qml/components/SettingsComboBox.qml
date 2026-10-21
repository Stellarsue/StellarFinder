pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls

ComboBox {
    id: control

    function withAlpha(color, alpha) {
        return Qt.rgba(color.r, color.g, color.b, alpha)
    }

    readonly property bool darkAppearance: Application.styleHints.colorScheme === Qt.Dark

    property color textColor: palette.buttonText
    property color secondaryTextColor: palette.placeholderText
    property color borderColor: withAlpha(palette.mid, darkAppearance ? 0.72 : 0.58)
    property color hoverBorderColor: withAlpha(palette.highlight, 0.58)
    property color fillColor: palette.button
    property color hoverFillColor: darkAppearance
                                   ? Qt.lighter(fillColor, 1.13)
                                   : Qt.darker(fillColor, 1.035)
    property color pressedFillColor: darkAppearance
                                     ? Qt.lighter(fillColor, 1.2)
                                     : Qt.darker(fillColor, 1.09)
    property color popupFillColor: palette.window
    property color popupBorderColor: withAlpha(palette.mid, darkAppearance ? 0.8 : 0.62)
    property color highlightFillColor: palette.highlight
    property color highlightTextColor: palette.highlightedText

    implicitWidth: 186
    implicitHeight: 28
    leftPadding: 10
    rightPadding: 28
    topPadding: 4
    bottomPadding: 4
    spacing: 6
    hoverEnabled: true

    delegate: ItemDelegate {
        id: delegateItem

        required property int index
        required property var modelData

        width: ListView.view ? ListView.view.width : control.width
        height: 26
        hoverEnabled: true
        highlighted: control.highlightedIndex === delegateItem.index
        leftPadding: 9
        rightPadding: 9
        topPadding: 3
        bottomPadding: 3

        contentItem: Label {
            text: typeof delegateItem.modelData === "string"
                  ? delegateItem.modelData
                  : control.textAt(delegateItem.index)
            font.pixelSize: 12
            font.weight: Font.Normal
            color: delegateItem.highlighted ? control.highlightTextColor : control.textColor
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        background: Rectangle {
            radius: 5
            color: delegateItem.highlighted
                   ? control.highlightFillColor
                   : (delegateItem.hovered
                      ? control.withAlpha(control.palette.highlight, control.darkAppearance ? 0.18 : 0.1)
                      : "transparent")
        }
    }

    indicator: MacSymbolIcon {
        x: control.width - width - 9
        y: Math.round((control.height - height) / 2)
        width: 11
        height: 11
        pointSize: 10
        weight: "semibold"
        symbolName: "chevron.up.chevron.down"
        tintColor: control.secondaryTextColor
        opacity: control.enabled ? 1 : 0.42
    }

    contentItem: Label {
        leftPadding: control.leftPadding
        rightPadding: control.indicator.width + 10
        text: control.displayText
        font.pixelSize: 12
        font.weight: Font.Normal
        color: control.textColor
        opacity: control.enabled ? 1 : 0.45
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    background: Item {
        implicitWidth: 186
        implicitHeight: 28

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: 9
            color: "transparent"
            border.width: 2
            border.color: control.withAlpha(control.palette.highlight, 0.46)
            visible: control.visualFocus
        }

        Rectangle {
            anchors.fill: parent
            radius: 6
            color: {
                if (control.pressed || control.popup.visible)
                    return control.pressedFillColor
                if (control.hovered)
                    return control.hoverFillColor
                return control.fillColor
            }
            border.width: 1
            border.color: control.popup.visible ? control.hoverBorderColor : control.borderColor
            opacity: control.enabled ? 1 : 0.48
        }
    }

    popup: Popup {
        y: control.height + 4
        width: Math.max(control.width, 196)
        padding: 4
        implicitHeight: Math.min(contentItem.implicitHeight + topPadding + bottomPadding, 236)

        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: control.popup.visible ? control.delegateModel : null
            currentIndex: control.highlightedIndex
            spacing: 1
            ScrollIndicator.vertical: ScrollIndicator {}
        }

        background: Rectangle {
            radius: 7
            color: control.popupFillColor
            border.width: 1
            border.color: control.popupBorderColor
        }
    }
}
