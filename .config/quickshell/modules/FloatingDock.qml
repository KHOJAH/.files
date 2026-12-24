import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

// FloatingDock — Auto-hide Matugen frosted-glass dock along the bottom edge.
// Uses 0px screen space when idle; glides up smoothly on bottom-edge hover.
// Toggleable ON/OFF from Control Center (Super+C) or Quick Settings (Super+S).
PanelWindow {
    id: root
    property var colors
    property bool dockEnabled: true
    property bool revealed: false
    property var runningClasses: ({})

    readonly property string stateFile: Quickshell.env("HOME") + "/.local/state/khojah/dock-enabled"

    anchors { bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: root.dockEnabled
    implicitHeight: root.revealed ? 114 : 8
    WlrLayershell.namespace: "qs-dock"
    WlrLayershell.layer: WlrLayer.Overlay
    mask: Region { item: hoverZone }

    IpcHandler {
        target: "dock"
        function toggleEnabled(): void { root.setDockEnabled(!root.dockEnabled) }
        function setEnabled(v: bool): void { root.setDockEnabled(v) }
        function isEnabled(): bool { return root.dockEnabled }
        function setRevealed(v: bool): void { if (v) root.showDock(); else root.revealed = false }
    }

    function setDockEnabled(v) {
        root.dockEnabled = v
        if (!v) root.revealed = false
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.local/state/khojah && echo " + (v ? "1" : "0") + " > ~/.local/state/khojah/dock-enabled"])
    }

    Component.onCompleted: stateLoader.running = true

    Process {
        id: stateLoader
        command: ["sh", "-c", "cat ~/.local/state/khojah/dock-enabled 2>/dev/null || echo 1"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var val = text.trim()
                root.dockEnabled = (val !== "0")
            }
        }
    }

    Process {
        id: clientsProc
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    var list = JSON.parse(text)
                    var map = {}
                    for (var i = 0; i < list.length; i++) {
                        var cls = (list[i].class || "").toLowerCase()
                        if (cls) map[cls] = list[i].address
                    }
                    root.runningClasses = map
                } catch (e) {}
            }
        }
    }

    Timer {
        id: hideTimer
        interval: 380
        onTriggered: root.revealed = false
    }

    function showDock() {
        hideTimer.stop()
        if (!root.revealed) {
            root.revealed = true
            if (!clientsProc.running) clientsProc.running = true
        }
    }

    function scheduleHide() {
        hideTimer.restart()
    }

    function isAppRunning(matchKey) {
        if (!matchKey) return false
        var k = matchKey.toLowerCase()
        for (var cls in root.runningClasses) {
            if (cls.includes(k)) return true
        }
        return false
    }

    function launchOrFocus(item) {
        root.revealed = false
        if (item.ipc) {
            Quickshell.execDetached(["quickshell", "-p", Quickshell.env("HOME") + "/.config/quickshell", "ipc", "call"].concat(item.ipc))
            return
        }
        if (item.match) {
            var k = item.match.toLowerCase()
            for (var cls in root.runningClasses) {
                if (cls.includes(k)) {
                    Quickshell.execDetached(["hyprctl", "eval", 'hl.dispatch(hl.dsp.focus({ window = "address:' + root.runningClasses[cls] + '" }))'])
                    return
                }
            }
        }
        Quickshell.execDetached(item.cmd)
    }

    readonly property var pinnedApps: [
        { name: "Browser",     icon: "󰖟", match: "brave",       cmd: ["omarchy-launch-browser"] },
        { name: "Files",       icon: "󰉋", match: "folio",       cmd: ["uwsm-app", "--", "folio"] },
        { name: "Terminal",    icon: "󰆍", match: "ghostty",     cmd: ["uwsm-app", "--", "ghostty"] },
        { name: "Zed Editor",  icon: "󰨞", match: "zed",         cmd: ["uwsm-app", "--", "zed"] },
        { name: "Spotify",     icon: "󰓇", match: "spotify",     cmd: ["uwsm-app", "--", "spotify"] },
        { name: "Antigravity", icon: "󰚩", match: "antigravity", cmd: ["uwsm-app", "--", "antigravity"] }
    ]

    readonly property var osActions: [
        { name: "Launcher",       icon: "󰀻", ipc: ["launcher", "toggle"] },
        { name: "Capture Bar",    icon: "󰩭", ipc: ["capture", "toggle"] },
        { name: "Control Center", icon: "󰕮", ipc: ["controlcenter", "toggle"] },
        { name: "Quick Settings", icon: "󰒓", ipc: ["settings", "toggle"] }
    ]

    // Invisible thin bottom-center edge sensor (masked so left/right screen corners pass clicks through)
    MouseArea {
        id: hoverZone
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.revealed ? (dockPill.width + 40) : 560
        height: root.revealed ? 112 : 8
        hoverEnabled: true
        propagateComposedEvents: true
        onEntered: root.showDock()
        onExited: root.scheduleHide()
    }

    // Floating Matugen frosted-glass dock pill
    Rectangle {
        id: dockPill
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.revealed ? 14 : -90
        width: dockRow.implicitWidth + 28
        height: 66
        radius: 22
        color: colors.alpha(colors.background, 0.86)
        border.width: 1
        border.color: colors.alpha(colors.primary, 0.30)
        opacity: root.revealed ? 1.0 : 0.0

        Behavior on anchors.bottomMargin { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 180 } }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onEntered: root.showDock()
            onExited: root.scheduleHide()
        }

        RowLayout {
            id: dockRow
            anchors.centerIn: parent
            spacing: 8

            // Pinned apps
            Repeater {
                model: root.pinnedApps
                delegate: Item {
                    id: appSlot
                    required property var modelData
                    readonly property bool isRunning: root.isAppRunning(modelData.match)
                    implicitWidth: 50
                    implicitHeight: 54

                    // Floating tooltip pill
                    Rectangle {
                        visible: appMa.containsMouse
                        anchors.bottom: iconBox.top
                        anchors.bottomMargin: 10
                        anchors.horizontalCenter: parent.horizontalCenter
                        implicitWidth: tipTxt.implicitWidth + 16
                        implicitHeight: 26
                        radius: 9
                        color: colors.alpha(colors.background, 0.94)
                        border.width: 1
                        border.color: colors.alpha(colors.primary, 0.4)
                        Text {
                            id: tipTxt
                            anchors.centerIn: parent
                            text: modelData.name
                            color: colors.foreground
                            font.family: colors.fontSans
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                    }

                    Rectangle {
                        id: iconBox
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 2
                        width: 44; height: 44; radius: 14
                        scale: appMa.containsMouse ? 1.15 : 1.0
                        color: appMa.containsMouse
                            ? colors.alpha(colors.primary, 0.25)
                            : colors.alpha(colors.surfaceVariant, isRunning ? 0.42 : 0.24)
                        border.width: 1
                        border.color: appMa.containsMouse
                            ? colors.primary
                            : colors.alpha(isRunning ? colors.primary : colors.outline, isRunning ? 0.45 : 0.18)
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 140 } }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.icon
                            color: appMa.containsMouse || isRunning ? colors.primary : colors.foreground
                            font.family: colors.fontSans
                            font.pixelSize: 22
                        }
                    }

                    // Running app dot
                    Rectangle {
                        visible: isRunning
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: appMa.containsMouse ? 14 : 6
                        height: 4; radius: 2
                        color: colors.primary
                        Behavior on width { NumberAnimation { duration: 140 } }
                    }

                    MouseArea {
                        id: appMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.showDock()
                        onExited: root.scheduleHide()
                        onClicked: root.launchOrFocus(modelData)
                    }
                }
            }

            // Glass divider
            Rectangle {
                width: 1; height: 34; radius: 1
                color: colors.alpha(colors.outline, 0.28)
                Layout.leftMargin: 4
                Layout.rightMargin: 4
            }

            // OS Quick Actions
            Repeater {
                model: root.osActions
                delegate: Item {
                    required property var modelData
                    implicitWidth: 46
                    implicitHeight: 54

                    Rectangle {
                        visible: actMa.containsMouse
                        anchors.bottom: actBox.top
                        anchors.bottomMargin: 10
                        anchors.horizontalCenter: parent.horizontalCenter
                        implicitWidth: actTip.implicitWidth + 16
                        implicitHeight: 26
                        radius: 9
                        color: colors.alpha(colors.background, 0.94)
                        border.width: 1
                        border.color: colors.alpha(colors.secondary, 0.45)
                        Text {
                            id: actTip
                            anchors.centerIn: parent
                            text: modelData.name
                            color: colors.foreground
                            font.family: colors.fontSans
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                    }

                    Rectangle {
                        id: actBox
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 4
                        width: 40; height: 40; radius: 13
                        scale: actMa.containsMouse ? 1.14 : 1.0
                        color: actMa.containsMouse ? colors.alpha(colors.secondary, 0.25) : colors.alpha(colors.surfaceVariant, 0.22)
                        border.width: 1
                        border.color: actMa.containsMouse ? colors.secondary : colors.alpha(colors.outline, 0.16)
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 140 } }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.icon
                            color: actMa.containsMouse ? colors.secondary : colors.alpha(colors.foreground, 0.85)
                            font.family: colors.fontSans
                            font.pixelSize: 19
                        }
                    }

                    MouseArea {
                        id: actMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.showDock()
                        onExited: root.scheduleHide()
                        onClicked: root.launchOrFocus(modelData)
                    }
                }
            }
        }
    }
}
