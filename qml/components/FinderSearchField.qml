import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Basic as Basic

Basic.TextField {
    id: control

    property color accentColor: control.palette.highlight
    property string shortcutHint: ""
    property bool embedded: false
    readonly property bool showShortcutHint: shortcutHint.length > 0 && text.length === 0
                                              && !activeFocus && width >= 160
    property color restingFill: withAlpha(control.palette.buttonText, control.hovered ? 0.10 : 0.075)
    property color restingBorder: withAlpha(control.palette.buttonText, 0.14)

    signal searchButtonPressed()
    signal clearButtonPressed()

    function withAlpha(value, alpha) {
        return Qt.rgba(value.r, value.g, value.b, alpha)
    }

    function clearSearchText() {
        clear()
        clearButtonPressed()
        forceActiveFocus(Qt.OtherFocusReason)
    }

    implicitWidth: 180
    implicitHeight: 32
    leftPadding: 29
    rightPadding: text.length > 0 ? 30 : (showShortcutHint ? shortcutLabel.implicitWidth + 22 : 10)
    topPadding: 3
    bottomPadding: 3
    verticalAlignment: TextInput.AlignVCenter
    selectByMouse: true
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus

    font.pixelSize: 13
    color: control.palette.text
    placeholderTextColor: withAlpha(control.palette.buttonText, 0.62)
    selectionColor: control.accentColor
    selectedTextColor: control.palette.highlightedText

    Accessible.role: Accessible.EditableText
    Accessible.name: placeholderText.length > 0 ? placeholderText : "搜索"

    background: Rectangle {
        radius: 10
        color: control.activeFocus ? control.palette.base
                                   : (control.embedded ? "transparent" : control.restingFill)
        border.width: control.activeFocus ? 1 : 0
        border.color: control.withAlpha(control.accentColor, 0.72)
    }

    FinderToolButton {
        anchors.left: parent.left
        anchors.leftMargin: 2
        anchors.verticalCenter: parent.verticalCenter
        width: 26
        height: Math.min(28, control.height)
        iconSize: 14
        symbolName: "magnifyingglass"
        focusPolicy: Qt.NoFocus
        Accessible.ignored: true
        onClicked: {
            control.forceActiveFocus(Qt.MouseFocusReason)
            control.searchButtonPressed()
        }
    }

    Rectangle {
        visible: control.showShortcutHint
        anchors.right: parent.right
        anchors.rightMargin: 7
        anchors.verticalCenter: parent.verticalCenter
        width: shortcutLabel.implicitWidth + 10
        height: 18
        radius: 4
        color: "transparent"
        border.color: control.restingBorder
        Accessible.ignored: true

        Basic.Label {
            id: shortcutLabel
            anchors.centerIn: parent
            text: control.shortcutHint
            font.pixelSize: 10
            color: control.placeholderTextColor
        }
    }

    FinderToolButton {
        id: clearButton
        visible: control.text.length > 0
        anchors.right: parent.right
        anchors.rightMargin: 2
        anchors.verticalCenter: parent.verticalCenter
        width: 26
        height: Math.min(28, control.height)
        iconSize: 14
        symbolName: "xmark.circle.fill"
        fallbackSymbolName: "xmark"
        focusPolicy: Qt.NoFocus
        Accessible.name: "清除搜索"
        ToolTip.visible: hovered
        ToolTip.delay: 650
        ToolTip.text: "清除搜索"
        onClicked: control.clearSearchText()
    }
}
