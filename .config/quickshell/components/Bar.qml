import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "../modules"

// Adaptive top bar supporting 2 zero-config styles (persisted in ~/.local/state/khojah/bar-style):
//   - "capsules" (default): 38px unified 3-piece symmetric dark-glass capsules
//   - "strip":              30px edge-to-edge macOS Pro frosted bar
PanelWindow {
    id: bar

    property string barStyle: "capsules"   // "capsules" | "strip"
    readonly property bool isStrip: barStyle === "strip"

    visible: bar.fullBarVisible
    anchors { top: true; left: true; right: true }
    exclusionMode: bar.fullBarVisible ? ExclusionMode.Auto : ExclusionMode.Ignore
    implicitHeight: bar.fullBarVisible ? (bar.isStrip ? 30 : 38) : 0
    color: "transparent"
    WlrLayershell.namespace: "qs-bar"
    WlrLayershell.layer: WlrLayer.Bottom
    margins { top: 0; left: bar.isStrip ? 0 : 10; right: bar.isStrip ? 0 : 10 }

    Component.onCompleted: barStyleLoader.running = true
    Process {
        id: barStyleLoader
        command: ["sh", "-c", "cat ~/.local/state/khojah/bar-style 2>/dev/null || echo capsules"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var v = text.trim()
                if (v === "strip" || v === "capsules") bar.barStyle = v
            }
        }
    }
    function setBarStyle(style) {
        var next = (style === "strip") ? "strip" : "capsules"
        bar.barStyle = next
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.local/state/khojah && echo " + next + " > ~/.local/state/khojah/bar-style"])
    }

    property var sharedColors
    readonly property var colors: sharedColors
    property alias leftItems: leftRow.children
    property alias rightItems: rightRow.children
    readonly property alias ntfyRef: ntfy
    readonly property alias clockWinRef: clockWin
    signal toggleIslandRequested()

    NotificationCenter { id: ntfy; colors: bar.colors }

    WifiPanel { id: wifiPanel; colors: bar.colors }
    SystemMonitor { id: sysMon; colors: bar.colors }
    BatteryPanel { id: batPanel; colors: bar.colors }
    ClipboardPanel { id: clipPanel; colors: bar.colors }
    ThemePanel { id: themePanel; colors: bar.colors }
    FastFetchWindow { id: fastFetch; colors: bar.colors }
    ClockWindow { id: clockWin; colors: bar.colors }
    ScreenTime { id: screenTime; colors: bar.colors }
    PhoneBridge { id: phoneLink; colors: bar.colors }
    PluginMenu { id: pluginMenu; colors: bar.colors }
    KeybindsPanel { id: keybindsPanel; colors: bar.colors }
    DriveHealth { id: driveHealth; colors: bar.colors }
    WatchCatPanel { id: watchCat; colors: bar.colors }
    // Volume/mute OSD is now handled exclusively by DynamicIsland.qml (no double pop-ups)

    // full bar toggle — hides bar and releases exclusion for full screen
    property bool fullBarVisible: true
    // bar sides toggle — leaves middle island
    property bool barsVisible: true
    IpcHandler {
        target: "bar"
        function toggle(): void { bar.fullBarVisible = !bar.fullBarVisible }
        function toggleSides(): void { bar.barsVisible = !bar.barsVisible }
        function toggleIsland(): void { bar.toggleIslandRequested() }
        function toggleStyle(): void { bar.setBarStyle(bar.isStrip ? "capsules" : "strip") }
        function setStyle(style: string): void { bar.setBarStyle(style) }
        function getStyle(): string { return bar.barStyle }
    }

    Item {
        id: content
        anchors.fill: parent
        visible: bar.fullBarVisible
        opacity: bar.fullBarVisible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        // Edge-to-edge frosted strip backdrop (only visible in "strip" mode)
        Rectangle {
            visible: bar.isStrip
            anchors.fill: parent
            color: colors.alpha(colors.background, 0.72)
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 1
                color: colors.alpha(colors.outline, 0.14)
            }
        }

        // Left: 9 Workspaces (capsule in "capsules" mode, flat borderless in "strip" mode)
        RowLayout {
            id: leftRow
            anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: bar.isStrip ? 12 : 0 }
            spacing: 6
            opacity: bar.barsVisible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            transform: Translate { x: bar.barsVisible ? 0 : -40; Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } } }
            Workspaces { colors: bar.colors; stripMode: bar.isStrip }
        }

        // Center Mac Notch lives in modules/DynamicIsland.qml.

        // Right: Unified System capsule (or flat strip in "strip" mode)
        Rectangle {
            id: rightCapsule
            anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: bar.isStrip ? 12 : 0 }
            width: rightRow.implicitWidth + (bar.isStrip ? 4 : 14)
            height: bar.isStrip ? 24 : 28
            radius: bar.isStrip ? 0 : 14
            color: bar.isStrip ? "transparent" : colors.alpha(colors.background, 0.88)
            border.width: bar.isStrip ? 0 : 1
            border.color: colors.alpha(colors.outline, 0.20)
            opacity: bar.barsVisible ? 1 : 0
            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            transform: Translate { x: bar.barsVisible ? 0 : 40; Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } } }

            RowLayout {
                id: rightRow
                anchors.centerIn: parent
                spacing: 4

                StatusPill {
                    id: statusPill
                    colors: bar.colors
                    dnd: ntfy.dnd
                    onToggleDndRequested: ntfy.toggleDnd()
                }
                Rectangle {
                    visible: statusPill.visible
                    width: 1; height: 12
                    color: colors.alpha(colors.outline, 0.22)
                    Layout.alignment: Qt.AlignVCenter
                }
                VolumePill { colors: bar.colors }
                Rectangle {
                    width: 1; height: 12
                    color: colors.alpha(colors.outline, 0.22)
                    Layout.alignment: Qt.AlignVCenter
                }
                KeymapPill { colors: bar.colors }
                Rectangle {
                    width: 1; height: 12
                    color: colors.alpha(colors.outline, 0.22)
                    Layout.alignment: Qt.AlignVCenter
                }
                SettingsButton { colors: bar.colors }
            }
        }
    }
}
