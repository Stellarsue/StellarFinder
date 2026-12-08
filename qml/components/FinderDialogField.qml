import QtQuick
import QtQuick.Controls.Basic as Basic

Basic.TextField {
    id: field

    property color accentColor: palette.highlight
    readonly property bool darkAppearance: Application.styleHints.colorScheme === Qt.Dark

    implicitHeight: 38
    leftPadding: 12
    rightPadding: 12
    verticalAlignment: TextInput.AlignVCenter
    font.pixelSize: 13
    selectByMouse: true
    selectionColor: accentColor
    selectedTextColor: palette.highlightedText
    Accessible.name: placeholderText

    background: Rectangle {
        radius: 8
        color: field.activeFocus ? field.palette.base : (field.darkAppearance ? "#222226" : "#F6F7F9")
        border.width: field.activeFocus ? 2 : 1
        border.color: field.activeFocus ? field.accentColor : field.palette.midlight
    }
}
