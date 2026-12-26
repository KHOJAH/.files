import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "../modules"

// Unified 3-piece symmetric top bar (38px):
// Left Workspaces capsule · Center dipping Mac Notch · Right unified System capsule.
// Wallpaper breathes cleanly between all three matched dark-glass pieces.
PanelWindow {
    id: bar

    visible: bar.fullBarVisible
    anchors { top: true; left: true; right: true }
    exclusionMode: bar.fullBarVisible ? ExclusionMode.Auto : ExclusionMode.Ignore
    implicitHeight: bar.fullBarVisible ? 38 : 0
    color: "transparent"
    WlrLayershell.namespace: "qs-bar"
    WlrLayershell.layer: WlrLayer.Bottom
    margins { top: 0; left: 10; right: 10 }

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

        // Left capsule: 9 Workspaces (height 28, radius 14, y 5..33)
        RowLayout {
            id: leftRow
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            spacing: 6
            opacity: bar.barsVisible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            transform: Translate { x: bar.barsVisible ? 0 : -40; Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } } }
            Workspaces { colors: bar.colors }
        }

        // Center Mac Notch lives in modules/DynamicIsland.qml (y 0..34, matching dark-glass material).

        // Right unified System capsule (exact mirror of Left capsule: height 28, radius 14, bg@0.88, outline@0.20)
        Rectangle {
            id: rightCapsule
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: rightRow.implicitWidth + 14
            height: 28
            radius: 14
            color: colors.alpha(colors.background, 0.88)
            border.width: 1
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
