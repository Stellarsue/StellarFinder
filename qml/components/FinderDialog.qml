pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Basic as Basic
import QtQuick.Layouts

Basic.Dialog {
    id: dialog

    property int preferredWidth: 416
    property string symbolName: "info.circle"
    property string message: ""
    property string primaryText: "确定"
    property string cancelText: "取消"
    property bool primaryEnabled: true
    property bool destructive: false
    property color accentColor: palette.highlight
    property color symbolColor: destructive ? dangerColor : accentColor
    property Item initialFocusItem: cancelButton.visible ? cancelButton : primaryButton
    property var primaryAction: () => dialog.accept()
    property alias primaryButtonObjectName: primaryButton.objectName

    readonly property bool darkAppearance: Application.styleHints.colorScheme === Qt.Dark
    readonly property color surfaceColor: darkAppearance ? "#28282C" : "#FFFFFF"
    readonly property color separatorColor: withAlpha(palette.windowText, darkAppearance ? 0.16 : 0.11)
    readonly property color dangerColor: darkAppearance ? "#FF8D99" : "#BA233B"

    function withAlpha(color, alpha) {
        return Qt.rgba(color.r, color.g, color.b, alpha)
    }

    parent: Overlay.overlay
    anchors.centerIn: parent
    width: parent ? Math.min(preferredWidth, parent.width - 40) : preferredWidth
    margins: 20
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape
    leftPadding: 24
    rightPadding: 24
    topPadding: 0
    bottomPadding: 0
    spacing: 16

    onOpened: initialFocusItem.forceActiveFocus()

    Overlay.modal: Rectangle {
        color: dialog.darkAppearance ? "#90000000" : "#540E1425"
    }

    background: Rectangle {
        radius: 16
        color: dialog.surfaceColor
        border.color: dialog.separatorColor
    }

    header: Item {
        implicitHeight: titleRow.implicitHeight + 24

        RowLayout {
            id: titleRow

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 24
            spacing: 12

            Rectangle {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                radius: 11
                color: dialog.withAlpha(dialog.symbolColor, dialog.darkAppearance ? 0.19 : 0.11)

                MacSymbolIcon {
                    anchors.centerIn: parent
                    iconSize: 19
                    weight: "semibold"
                    symbolName: dialog.symbolName
                    tintColor: dialog.symbolColor
                }
            }

            Basic.Label {
                Layout.fillWidth: true
                text: dialog.title
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                font.pixelSize: 18
                font.weight: Font.DemiBold
                color: dialog.palette.windowText
                Accessible.role: Accessible.Heading
            }
        }
    }

    contentItem: Basic.ScrollView {
        id: messageView

        implicitHeight: Math.min(messageLabel.implicitHeight,
                                 dialog.parent ? Math.max(72, dialog.parent.height - 220) : 200)
        contentWidth: availableWidth
        contentHeight: messageLabel.implicitHeight
        clip: true
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

        Basic.Label {
            id: messageLabel

            width: messageView.availableWidth
            text: dialog.message
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            lineHeight: 1.25
            font.pixelSize: 13
            color: dialog.withAlpha(dialog.palette.windowText, 0.75)
        }
    }

    footer: Item {
        implicitHeight: actionRow.implicitHeight + 36

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 24
            anchors.rightMargin: 24
            height: Math.max(0.5, 1 / Screen.devicePixelRatio)
            color: dialog.separatorColor
        }

        RowLayout {
            id: actionRow

            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 14
            anchors.rightMargin: 24
            spacing: 8

            SettingsButton {
                id: cancelButton

                visible: dialog.cancelText.length > 0
                Layout.preferredHeight: 34
                Layout.minimumWidth: 84
                text: dialog.cancelText
                accentColor: dialog.accentColor
                fillColor: dialog.withAlpha(dialog.palette.windowText, dialog.darkAppearance ? 0.09 : 0.045)
                borderColor: dialog.separatorColor
                onClicked: dialog.reject()
                Keys.onReturnPressed: click()
                Keys.onEnterPressed: click()
            }

            SettingsButton {
                id: primaryButton

                Layout.preferredHeight: 34
                Layout.minimumWidth: 84
                text: dialog.primaryText
                prominent: true
                accentColor: dialog.destructive ? "#BD233C" : dialog.accentColor
                textColor: dialog.destructive ? "#FFFFFF" : palette.highlightedText
                enabled: dialog.primaryEnabled
                onClicked: dialog.primaryAction()
                Keys.onReturnPressed: click()
                Keys.onEnterPressed: click()
            }
        }
    }
}
