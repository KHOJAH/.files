import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

// VolumePill — Live Matugen top-bar volume control.
// Scroll up/down to change volume, right/middle-click to mute, left-click for Quick Settings Audio.
Item {
    id: root
    property var colors
    property int volume: 40
    property bool muted: false

    implicitWidth: row.implicitWidth + 24
    implicitHeight: 34

    Process {
        id: volProc
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var m = text.match(/Volume:\s*([0-9.]+)/)
                if (m) root.volume = Math.max(0, Math.min(100, Math.round(parseFloat(m[1]) * 100)))
                root.muted = text.indexOf("[MUTED]") !== -1
            }
        }
    }

    Timer {
        interval: 2500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!volProc.running) volProc.running = true
    }

    Timer {
        id: refreshSoon
        interval: 150
        onTriggered: if (!volProc.running) volProc.running = true
    }

    Rectangle {
        anchors.fill: parent
        radius: 17
        color: colors.alpha(colors.surface, ma.containsMouse ? colors.pillBgHover : colors.pillBg)
        border.width: 1
        border.color: root.muted
            ? colors.alpha(colors.error, 0.55)
            : colors.alpha(ma.containsMouse ? colors.primary : colors.outline, ma.containsMouse ? colors.pillBorderHover : colors.pillBorder)
        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: 6
            Text {
                text: root.muted ? "󰝟" : (root.volume >= 60 ? "󰕾" : (root.volume > 0 ? "󰖀" : "󰕿"))
                color: root.muted ? colors.error : colors.primary
                font.family: colors.fontSans
                font.pixelSize: 15
            }
            Text {
                text: root.muted ? "Mute" : (root.volume + "%")
                color: root.muted ? colors.error : colors.foreground
                font.family: colors.fontSans
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {
                if (mouse.button === Qt.LeftButton) {
                    Quickshell.execDetached(["quickshell", "-p", Quickshell.env("HOME") + "/.config/quickshell", "ipc", "call", "settings", "openTab", "0"])
                } else {
                    Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
                    refreshSoon.restart()
                }
            }
            onWheel: function(wheel) {
                var delta = wheel.angleDelta.y > 0 ? "5%+" : "5%-"
                Quickshell.execDetached(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", delta])
                refreshSoon.restart()
            }
        }
    }
}
