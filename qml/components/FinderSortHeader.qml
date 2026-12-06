import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Basic as Basic
import QtQuick.Layouts

Basic.Button {
    id: control

    property string title: ""
    property bool sortActive: false
    property bool ascending: true
    property int textAlignment: Text.AlignLeft

    flat: true
    hoverEnabled: true
    padding: 0
    leftPadding: 0
    rightPadding: 0
    implicitHeight: 28

    Accessible.name: sortActive
                     ? title + (ascending ? "，升序" : "，降序")
                     : title

    contentItem: RowLayout {
        spacing: 5

        Label {
            text: control.title
            font.pixelSize: 11
            font.weight: control.sortActive ? Font.DemiBold : Font.Medium
            color: control.palette.buttonText
            opacity: control.sortActive ? 0.78 : 0.62
            horizontalAlignment: control.textAlignment
            verticalAlignment: Text.AlignVCenter
            Layout.fillWidth: true
        }

        MacSymbolIcon {
            visible: control.sortActive
            Layout.preferredWidth: visible ? 8 : 0
            Layout.preferredHeight: 8
            pointSize: 8
            weight: "semibold"
            symbolName: control.ascending ? "chevron.up" : "chevron.down"
            tintColor: control.palette.highlight
        }
    }

    background: Rectangle {
        radius: 5
        color: control.down
               ? Qt.rgba(control.palette.buttonText.r,
                         control.palette.buttonText.g,
                         control.palette.buttonText.b,
                         0.09)
               : (control.hovered
                  ? Qt.rgba(control.palette.buttonText.r,
                            control.palette.buttonText.g,
                            control.palette.buttonText.b,
                            0.055)
                  : "transparent")
    }
}
