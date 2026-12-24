import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

// CaptureBar — Sleek floating glass pill for effortless screenshots, OCR,
// color picking, and screen recording. Trigger: Print key.
PanelWindow {
    id: root
    property var colors
    property bool open: false
    property bool recording: false
    property var pendingCmd: []

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: root.open
    focusable: true
    WlrLayershell.namespace: "qs-capture"
    WlrLayershell.layer: WlrLayer.Overlay

    IpcHandler {
        target: "capture"
        function toggle(): void { root.open = !root.open }
    }

    onOpenChanged: {
        if (open) {
            recStatusProc.running = true
            pillFocus.forceActiveFocus()
        }
    }

    Process {
        id: recStatusProc
        command: ["omarchy", "capture", "screenrecording", "--status"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.recording = text.trim().length > 0
        }
    }

    // Close the bar first and wait 180ms so it never appears in the screenshot
    Timer {
        id: launchDelay
        interval: 180
        onTriggered: {
            if (root.pendingCmd.length > 0) {
                Quickshell.execDetached(root.pendingCmd)
                root.pendingCmd = []
            }
        }
    }

    function runCapture(cmd) {
        root.pendingCmd = cmd
        root.open = false
        launchDelay.restart()
    }

    // Subtle click-outside scrim
    Rectangle {
        anchors.fill: parent
        color: colors.alpha(colors.background, root.open ? 0.16 : 0)
        Behavior on color { ColorAnimation { duration: 150 } }
        MouseArea { anchors.fill: parent; onClicked: root.open = false }
    }

    // Floating glass capture pill near bottom center
    Rectangle {
        id: pillFocus
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 56
        width: row.implicitWidth + 32
        height: 98
        radius: 24
        color: colors.alpha(colors.background, 0.90)
        border.width: 1
        border.color: colors.alpha(colors.primary, 0.35)
        focus: root.open
        Keys.onEscapePressed: root.open = false

        scale: root.open ? 1.0 : 0.92
        opacity: root.open ? 1.0 : 0.0
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: 10

            Repeater {
                model: [
                    { icon: "󰩭", label: "Area Shot",    sub: "Drag region", danger: false, cmd: ["omarchy", "capture", "screenshot", "region"] },
                    { icon: "󰹑", label: "Full Screen",  sub: "Whole display", danger: false, cmd: ["omarchy", "capture", "screenshot", "fullscreen"] },
                    { icon: "󰊄", label: "OCR Text",     sub: "Copy text", danger: false, cmd: ["omarchy", "capture", "text"] },
                    { icon: "󰈊", label: "Color Picker", sub: "Copy hex", danger: false, cmd: ["sh", "-c", "pkill hyprpicker || hyprpicker -a"] },
                    {
                        icon: root.recording ? "󰓛" : "󰑋",
                        label: root.recording ? "Stop Rec" : "Record",
                        sub: root.recording ? "Save video" : "Screen video",
                        danger: root.recording,
                        cmd: root.recording
                            ? ["omarchy", "capture", "screenrecording", "--stop-recording"]
                            : ["omarchy", "capture", "screenrecording"]
                    }
                ]
                delegate: Rectangle {
                    required property var modelData
                    implicitWidth: 118
                    implicitHeight: 74
                    radius: 16
                    color: modelData.danger
                        ? colors.alpha(colors.error, btnMa.containsMouse ? 0.35 : 0.22)
                        : colors.alpha(colors.surfaceVariant, btnMa.containsMouse ? 0.52 : 0.28)
                    border.width: 1
                    border.color: modelData.danger
                        ? colors.error
                        : (btnMa.containsMouse ? colors.primary : colors.alpha(colors.outline, 0.22))
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Behavior on border.color { ColorAnimation { duration: 140 } }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 3
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: modelData.icon
                            color: modelData.danger ? colors.error : (btnMa.containsMouse ? colors.primary : colors.foreground)
                            font.family: colors.fontSans
                            font.pixelSize: 22
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: modelData.label
                            color: modelData.danger ? colors.error : colors.foreground
                            font.family: colors.fontSans
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: modelData.sub
                            color: colors.alpha(colors.foreground, 0.6)
                            font.family: colors.fontSans
                            font.pixelSize: 11
                        }
                    }

                    MouseArea {
                        id: btnMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.runCapture(modelData.cmd)
                    }
                }
            }
        }
    }
}
