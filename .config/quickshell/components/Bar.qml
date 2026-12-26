import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "../modules"

// Ultra-slim 30px edge-to-edge macOS Pro frosted glass top bar.
// Flat borderless controls left & right; darker Mac Notch dips seamlessly from center.
PanelWindow {
    id: bar

    visible: bar.fullBarVisible
    anchors { top: true; left: true; right: true }
    exclusionMode: bar.fullBarVisible ? ExclusionMode.Auto : ExclusionMode.Ignore
    implicitHeight: bar.fullBarVisible ? 30 : 0
    color: "transparent"
    WlrLayershell.namespace: "qs-bar"
    WlrLayershell.layer: WlrLayer.Bottom
    margins { top: 0; left: 0; right: 0 }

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
    }

    Item {
        id: content
        anchors.fill: parent
        visible: bar.fullBarVisible
        opacity: bar.fullBarVisible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        // Continuous translucent frosted dark glass strip across full screen width
        Rectangle {
            anchors.fill: parent
            color: colors.alpha(colors.background, 0.72)

            // Crisp 1px bottom hairline separating bar from desktop
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 1
                color: colors.alpha(colors.outline, 0.14)
            }
        }

        RowLayout {
            id: leftRow
            anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 12 }
            spacing: 6
            opacity: bar.barsVisible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            transform: Translate { x: bar.barsVisible ? 0 : -40; Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } } }
            Workspaces { colors: bar.colors }
        }

        // Center Mac Notch lives in modules/DynamicIsland.qml as an Overlay dipping seamlessly below this 30px strip.

        RowLayout {
            id: rightRow
            anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 12 }
            spacing: 6
            opacity: bar.barsVisible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            transform: Translate { x: bar.barsVisible ? 0 : 40; Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } } }

            // Unified transient indicators & tray (hidden when empty)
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
