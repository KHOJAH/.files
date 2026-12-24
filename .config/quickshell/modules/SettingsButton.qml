import Quickshell
import Quickshell.Io
import QtQuick

// SettingsButton — Top-bar Quick Settings & live Game Mode indicator pill.
// Left-click: open Quick Settings (Super+S). Right-click: toggle Game Mode.
Item {
    id: root
    property var colors
    property bool gameMode: false

    implicitWidth: root.gameMode ? (gmLabel.implicitWidth + 24) : 36
    implicitHeight: 34

    Process {
        id: gmCheck
        command: ["sh", "-c", "[ -f /tmp/qs-gamemode ] && echo 1 || echo 0"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.gameMode = (text.trim() === "1")
        }
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!gmCheck.running) gmCheck.running = true
    }

    Timer {
        id: refreshSoon
        interval: 250
        onTriggered: if (!gmCheck.running) gmCheck.running = true
    }

    Rectangle {
        anchors.fill: parent
        radius: 17
        color: root.gameMode
            ? colors.alpha(colors.error, ma.containsMouse ? 0.35 : 0.24)
            : colors.alpha(colors.surface, ma.containsMouse ? colors.pillBgHover : colors.pillBg)
        border.width: 1
        border.color: root.gameMode
            ? colors.error
            : colors.alpha(ma.containsMouse ? colors.primary : colors.outline, ma.containsMouse ? colors.pillBorderHover : colors.pillBorder)
        Behavior on color { ColorAnimation { duration: 150 } }

        Text {
            id: gmLabel
            anchors.centerIn: parent
            text: root.gameMode ? "󰊗 GAME" : "󰒓"
            color: root.gameMode ? colors.error : (ma.containsMouse ? colors.primary : colors.foreground)
            font.family: colors.fontSans
            font.pixelSize: root.gameMode ? 12 : 16
            font.weight: Font.Bold
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {
                if (mouse.button === Qt.RightButton) {
                    Quickshell.execDetached(["python3", Quickshell.env("HOME") + "/.config/quickshell/scripts/quick-settings.py", "toggle-gamemode"])
                    refreshSoon.restart()
                } else {
                    Quickshell.execDetached(["quickshell", "-p", Quickshell.env("HOME") + "/.config/quickshell", "ipc", "call", "settings", "toggle"])
                }
            }
        }
    }
}
