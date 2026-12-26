import Quickshell
import Quickshell.Io
import QtQuick

// KeymapPill — Zero-polling, event-driven EN/AR keyboard layout pill in the top bar.
// Listens to Hyprland socket2 activelayout>> events (0ms latency, 0% idle CPU).
Item {
    id: root
    property var colors
    property string lang: "EN"

    implicitWidth: label.implicitWidth + 12
    implicitHeight: 22

    // One-shot initial layout read on startup
    Process {
        id: initProc
        running: true
        command: ["sh", "-c", "hyprctl devices -j | grep -m1 '\"active_keymap\"' | grep -qi arab && echo AR || echo EN"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var t = text.trim()
                if (t === "EN" || t === "AR") root.lang = t
            }
        }
    }

    // Persistent event stream via Hyprland socket2 — direct socat (no shell/grep wrapper), 0% idle CPU
    // Updates instantly on Super+Space or Alt+Shift
    Process {
        id: eventProc
        running: true
        command: ["socat", "-U", "-", "UNIX-CONNECT:" + Quickshell.env("XDG_RUNTIME_DIR") + "/hypr/" + Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") + "/.socket2.sock"]
        stdout: SplitParser {
            onRead: function(line) {
                if (line.indexOf("activelayout>>") !== 0) return
                var low = line.toLowerCase()
                if (low.indexOf("arab") !== -1) root.lang = "AR"
                else if (low.indexOf("english") !== -1 || low.indexOf(",us") !== -1) root.lang = "EN"
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 7
        color: root.lang === "AR"
            ? colors.alpha(colors.primary, ma.containsMouse ? 0.28 : 0.18)
            : (ma.containsMouse ? colors.alpha(colors.foreground, 0.12) : "transparent")
        Behavior on color { ColorAnimation { duration: 140 } }

        Text {
            id: label
            anchors.centerIn: parent
            text: "󰌌 " + root.lang
            color: root.lang === "AR" ? colors.primary : colors.foreground
            font.family: colors.fontSans
            font.pixelSize: 11
            font.weight: Font.Bold
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"])
        }
    }
}
