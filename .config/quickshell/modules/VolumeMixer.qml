import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

// VolumeMixer — Sleek Matugen frosted-glass per-app & per-tab volume mixer.
// Trigger: SUPER + A. Lists every open audio stream with app name + tab title + slider + mute.
PanelWindow {
    id: root
    property var colors
    property bool open: false
    property int masterVol: 50
    property bool masterMuted: false
    property var apps: []
    property bool userDragging: false

    readonly property string scriptPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/volume-mixer.py"

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: root.open
    focusable: true
    WlrLayershell.namespace: "qs-mixer"
    WlrLayershell.layer: WlrLayer.Overlay

    IpcHandler {
        target: "mixer"
        function toggle(): void { root.open = !root.open }
    }

    // Persistent zero-CPU pactl subscribe watcher: auto-applies preset volumes when idle apps start playing
    Process {
        id: enforcerProc
        running: true
        command: ["python3", root.scriptPath, "watch"]
    }

    onOpenChanged: {
        if (open) {
            userDragging = false
            refresh()
            cardFocus.forceActiveFocus()
        }
    }

    function refresh() {
        if (!probeProc.running && !root.userDragging) probeProc.running = true
    }

    Timer {
        interval: 1500
        running: root.open
        repeat: true
        onTriggered: root.refresh()
    }

    Timer {
        id: refreshSoon
        interval: 150
        onTriggered: root.refresh()
    }

    Process {
        id: probeProc
        command: ["python3", root.scriptPath, "probe"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                if (root.userDragging) return
                try {
                    var d = JSON.parse(text)
                    root.masterVol = d.masterVol !== undefined ? d.masterVol : 50
                    root.masterMuted = !!d.masterMuted
                    root.apps = d.apps || []
                } catch (e) {}
            }
        }
    }

    component MixerSlider: Slider {
        id: sl
        property bool mutedState: false
        Layout.fillWidth: true
        implicitHeight: 24
        background: Rectangle {
            x: sl.leftPadding
            y: sl.topPadding + sl.availableHeight / 2 - height / 2
            width: sl.availableWidth
            height: 6
            radius: 3
            color: colors.alpha(colors.surfaceVariant, 0.65)
            Rectangle {
                width: sl.visualPosition * parent.width
                height: parent.height
                radius: 3
                color: sl.mutedState ? colors.alpha(colors.error, 0.7) : colors.primary
            }
        }
        handle: Rectangle {
            x: sl.leftPadding + sl.visualPosition * (sl.availableWidth - width)
            y: sl.topPadding + sl.availableHeight / 2 - height / 2
            width: 16
            height: 16
            radius: 8
            color: sl.mutedState ? colors.error : (sl.pressed ? colors.secondary : colors.primary)
            border.width: 2
            border.color: colors.background
            scale: sl.pressed ? 1.15 : 1.0
            Behavior on scale { NumberAnimation { duration: 100 } }
        }
    }

    // Scrim backdrop
    Rectangle {
        anchors.fill: parent
        color: colors.alpha(colors.background, root.open ? 0.36 : 0)
        Behavior on color { ColorAnimation { duration: 160 } }
        MouseArea { anchors.fill: parent; onClicked: root.open = false }
    }

    // Main frosted glass card
    Rectangle {
        id: cardFocus
        anchors.centerIn: parent
        width: 580
        height: Math.min(650, mainCol.implicitHeight + 44)
        radius: 22
        color: colors.alpha(colors.background, 0.90)
        border.width: 1
        border.color: colors.alpha(colors.primary, 0.28)
        focus: root.open
        Keys.onEscapePressed: root.open = false

        scale: root.open ? 1.0 : 0.95
        opacity: root.open ? 1.0 : 0.0
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 160 } }

        ColumnLayout {
            id: mainCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 22 }
            spacing: 14

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Text {
                    text: "󰺢"
                    color: colors.primary
                    font.family: colors.fontSans
                    font.pixelSize: 22
                }
                Text {
                    text: "App Volume Mixer"
                    color: colors.foreground
                    font.family: colors.fontHeading
                    font.pixelSize: 18
                    font.weight: Font.Bold
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: root.apps.length + (root.apps.length === 1 ? " app" : " apps")
                    color: colors.alpha(colors.foreground, 0.6)
                    font.family: colors.fontSans
                    font.pixelSize: 12
                }
                Rectangle {
                    width: 34; height: 34; radius: 17
                    color: closeMa.containsMouse ? colors.alpha(colors.error, 0.22) : colors.alpha(colors.surfaceVariant, 0.35)
                    Text {
                        anchors.centerIn: parent
                        text: "󰅖"
                        color: closeMa.containsMouse ? colors.error : colors.foreground
                        font.family: colors.fontSans
                        font.pixelSize: 15
                    }
                    MouseArea {
                        id: closeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.open = false
                    }
                }
            }

            // Master Volume card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 82
                radius: 14
                color: colors.alpha(colors.primary, 0.12)
                border.width: 1
                border.color: colors.alpha(colors.primary, 0.32)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 6
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text {
                            text: root.masterMuted ? "󰝟  Master Output (Muted)" : "󰕾  Master Output"
                            color: root.masterMuted ? colors.error : colors.foreground
                            font.family: colors.fontSans
                            font.pixelSize: 14
                            font.weight: Font.Bold
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: root.masterVol + "%"
                            color: root.masterMuted ? colors.error : colors.primary
                            font.family: colors.fontSans
                            font.pixelSize: 14
                            font.weight: Font.Bold
                        }
                        Rectangle {
                            implicitWidth: 64; implicitHeight: 26; radius: 9
                            color: root.masterMuted ? colors.error : colors.alpha(colors.surfaceVariant, 0.55)
                            Text {
                                anchors.centerIn: parent
                                text: root.masterMuted ? "Unmute" : "Mute"
                                color: root.masterMuted ? colors.background : colors.foreground
                                font.family: colors.fontSans
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Quickshell.execDetached(["python3", root.scriptPath, "toggle-master-mute"])
                                    refreshSoon.restart()
                                }
                            }
                        }
                    }

                    MixerSlider {
                        Layout.fillWidth: true
                        from: 0; to: 100; stepSize: 2
                        value: root.masterVol
                        mutedState: root.masterMuted
                        onPressedChanged: {
                            root.userDragging = pressed
                            if (!pressed) {
                                Quickshell.execDetached(["python3", root.scriptPath, "set-master", String(Math.round(value))])
                                refreshSoon.restart()
                            }
                        }
                        onMoved: {
                            root.masterVol = Math.round(value)
                            Quickshell.execDetached(["python3", root.scriptPath, "set-master", String(root.masterVol)])
                        }
                    }
                }
            }

            // Applications section header
            Text {
                text: "OPEN APPLICATIONS & TABS"
                color: colors.alpha(colors.foreground, 0.6)
                font.family: colors.fontSans
                font.pixelSize: 12
                font.weight: Font.Bold
            }

            // Empty state when no app is playing audio
            Rectangle {
                visible: root.apps.length === 0
                Layout.fillWidth: true
                implicitHeight: 96
                radius: 14
                color: colors.alpha(colors.surfaceVariant, 0.22)
                border.width: 1
                border.color: colors.alpha(colors.outline, 0.18)
                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 4
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "󰝛  No active audio apps right now"
                        color: colors.alpha(colors.foreground, 0.75)
                        font.family: colors.fontSans
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "Play music, YouTube, Discord, or a game to control its volume here."
                        color: colors.alpha(colors.foreground, 0.5)
                        font.family: colors.fontSans
                        font.pixelSize: 12
                    }
                }
            }

            // Per-app audio streams list
            ListView {
                id: appList
                visible: root.apps.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(372, root.apps.length * 94 - 10)
                clip: true
                spacing: 10
                model: root.apps
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Rectangle {
                    id: appCard
                    required property var modelData
                    property int localVol: modelData.volume
                    property bool localMuted: modelData.muted

                    width: appList.width
                    height: 84
                    radius: 14
                    color: colors.alpha(colors.surfaceVariant, 0.28)
                    border.width: 1
                    border.color: appCard.localMuted
                        ? colors.alpha(colors.error, 0.45)
                        : colors.alpha(modelData.playing ? colors.primary : colors.outline, modelData.playing ? 0.35 : 0.20)

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                width: 30; height: 30; radius: 9
                                color: appCard.localMuted ? colors.alpha(colors.error, 0.2) : colors.alpha(colors.primary, 0.16)
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.icon
                                    color: appCard.localMuted ? colors.error : colors.primary
                                    font.family: colors.fontSans
                                    font.pixelSize: 16
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Text {
                                        text: modelData.app
                                        color: colors.foreground
                                        font.family: colors.fontSans
                                        font.pixelSize: 14
                                        font.weight: Font.Bold
                                    }
                                    Rectangle {
                                        visible: modelData.live && modelData.playing && !appCard.localMuted
                                        width: 7; height: 7; radius: 4
                                        color: colors.primary
                                    }
                                    Rectangle {
                                        visible: !modelData.live
                                        implicitWidth: idleBadge.implicitWidth + 10
                                        implicitHeight: 18
                                        radius: 6
                                        color: colors.alpha(colors.outline, 0.22)
                                        Text {
                                            id: idleBadge
                                            anchors.centerIn: parent
                                            text: "IDLE · PRESET"
                                            color: colors.alpha(colors.foreground, 0.65)
                                            font.family: colors.fontSans
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                }
                                Text {
                                    visible: modelData.tab !== ""
                                    text: modelData.tab
                                    color: colors.alpha(colors.foreground, 0.65)
                                    font.family: colors.fontSans
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            Text {
                                text: appCard.localMuted ? "Muted" : (appCard.localVol + "%")
                                color: appCard.localMuted ? colors.error : colors.primary
                                font.family: colors.fontSans
                                font.pixelSize: 13
                                font.weight: Font.Bold
                            }

                            Rectangle {
                                width: 32; height: 28; radius: 9
                                color: appCard.localMuted ? colors.error : colors.alpha(colors.surfaceVariant, 0.55)
                                Text {
                                    anchors.centerIn: parent
                                    text: appCard.localMuted ? "󰝟" : "󰕾"
                                    color: appCard.localMuted ? colors.background : colors.foreground
                                    font.family: colors.fontSans
                                    font.pixelSize: 15
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        appCard.localMuted = !appCard.localMuted
                                        Quickshell.execDetached(["python3", root.scriptPath, "toggle-app-mute", String(modelData.id), String(modelData.key)])
                                        refreshSoon.restart()
                                    }
                                }
                            }
                        }

                        MixerSlider {
                            Layout.fillWidth: true
                            from: 0; to: 150; stepSize: 2
                            value: appCard.localVol
                            mutedState: appCard.localMuted
                            onPressedChanged: {
                                root.userDragging = pressed
                                if (!pressed) {
                                    Quickshell.execDetached(["python3", root.scriptPath, "set-app", String(modelData.id), String(modelData.key), String(Math.round(value))])
                                    refreshSoon.restart()
                                }
                            }
                            onMoved: {
                                appCard.localVol = Math.round(value)
                                Quickshell.execDetached(["python3", root.scriptPath, "set-app", String(modelData.id), String(modelData.key), String(appCard.localVol)])
                            }
                        }
                    }
                }
            }

            Text {
                text: "SUPER + A to toggle  •  Esc to close  •  Drag up to 150% to boost quiet tabs"
                color: colors.alpha(colors.outline, 0.55)
                font.family: colors.fontSans
                font.pixelSize: 11
                Layout.alignment: Qt.AlignHCenter
            }
        }
    }
}
