import Quickshell
import QtQuick

// SettingsButton — Clean top-bar Quick Settings trigger (SUPER + S).
Item {
    id: root
    property var colors

    implicitWidth: 24
    implicitHeight: 22

    Rectangle {
        anchors.fill: parent
        radius: 7
        color: ma.containsMouse ? colors.alpha(colors.foreground, 0.12) : "transparent"
        Behavior on color { ColorAnimation { duration: 140 } }

        Text {
            anchors.centerIn: parent
            text: "󰒓"
            color: ma.containsMouse ? colors.primary : colors.foreground
            font.family: colors.fontSans
            font.pixelSize: 13
            font.weight: Font.Bold
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Quickshell.execDetached(["quickshell", "-p", Quickshell.env("HOME") + "/.config/quickshell", "ipc", "call", "settings", "toggle"])
        }
    }
}
