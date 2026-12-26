import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "../modules"

// Glassmorphic floating island bar — mirrors waybar style.css:
// transparent canvas, side margins 8, individual glass pills.
// Window starts at y=0 and is 54 tall so the center island tab can hang
// flush from the physical screen top; the pill line itself sits at y 6..46.
PanelWindow {
    id: bar

    visible: bar.fullBarVisible
    anchors { top: true; left: true; right: true }
    exclusionMode: bar.fullBarVisible ? ExclusionMode.Auto : ExclusionMode.Ignore
    implicitHeight: bar.fullBarVisible ? 46 : 0
    color: "transparent"
    WlrLayershell.namespace: "qs-bar"
    WlrLayershell.layer: WlrLayer.Bottom
    margins { top: 0; left: 8; right: 8 }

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
        Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

        RowLayout {
            id: leftRow
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: 5; bottomMargin: 5 }
            spacing: 6
            opacity: bar.barsVisible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            transform: Translate { x: bar.barsVisible ? 0 : -40; Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } } }
            ArchLogo { visible: false; colors: bar.colors }
            Workspaces { colors: bar.colors }
        }

        // Center Dynamic Island now lives in modules/DynamicIsland.qml as a single morphing Overlay surface.

        RowLayout {
            id: rightRow
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: 5; bottomMargin: 5; rightMargin: 6 }
            spacing: 6
            opacity: bar.barsVisible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            transform: Translate { x: bar.barsVisible ? 0 : 40; Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } } }

            // Unified transient pill: idle · DND · recording · tray (hidden when empty)
            StatusPill {
                colors: bar.colors
                dnd: ntfy.dnd
                onToggleDndRequested: ntfy.toggleDnd()
            }
            VolumePill { colors: bar.colors }
            KeymapPill { colors: bar.colors }
            SettingsButton { colors: bar.colors }
        }
    }
}
