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
    property alias centerItems: islandRow.children
    property alias rightItems: rightRow.children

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
    MediaOsd { id: mediaOsd; colors: bar.colors }

    // full bar toggle — hides bar and releases exclusion for full screen
    property bool fullBarVisible: true
    // bar sides toggle — leaves middle island
    property bool barsVisible: true
    // center style — SUPER ALT SPACE flips Dynamic Island against the trapezoid tab
    property bool dynamicIsland: true
    // island hover swells the NowPlaying glass card; the linger timer keeps it from
    // flickering when the cursor cuts the corner between island and card
    property bool musicHover: false
    Timer {
        id: musicLinger
        interval: 250
        onTriggered: bar.musicHover = false
    }
    IpcHandler {
        target: "bar"
        function toggle(): void { bar.fullBarVisible = !bar.fullBarVisible }
        function toggleSides(): void { bar.barsVisible = !bar.barsVisible }
        function toggleIsland(): void { bar.dynamicIsland = !bar.dynamicIsland }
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
            ArchLogo { colors: bar.colors }
            Workspaces { colors: bar.colors }
        }

        Item {
            id: island
            anchors { top: parent.top; horizontalCenter: parent.horizontalCenter }
            anchors.topMargin: bar.dynamicIsland ? 5 : 0
            width: islandRow.implicitWidth + (bar.dynamicIsland ? 24 : 34)
            height: bar.dynamicIsland ? 34 : 46
            Behavior on anchors.topMargin { NumberAnimation { duration: 320; easing.type: Easing.Bezier; easing.bezierCurve: [0.32, 0.72, 0, 1] } }
            Behavior on height { NumberAnimation { duration: 320; easing.type: Easing.Bezier; easing.bezierCurve: [0.32, 0.72, 0, 1] } }
            // trapezoid geometry shared by fill + border — fixed rounding
            readonly property real inset: 14         // horizontal inset of bottom edge
            readonly property real cr: 10            // corner radius — reverted from 16, 16 was too bulbous with inset 20
            Behavior on width { NumberAnimation { duration: 380; easing.type: Easing.Bezier; easing.bezierCurve: [0.32, 0.72, 0, 1] } }

            // Dynamic-Island capsule: refined frosted glass with subtle hairline border
            Rectangle {
                opacity: bar.dynamicIsland ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.Bezier; easing.bezierCurve: [0.32, 0.72, 0, 1] } }
                anchors.fill: parent
                radius: height / 2
                color: colors.alpha(colors.background, 0.78)
                border.width: 1
                border.color: bar.musicHover ? colors.alpha(colors.primary, 0.42) : colors.alpha(colors.outline, 0.22)
                Behavior on border.color { ColorAnimation { duration: 180 } }
            }

            // trapezoid tab (\_____/) for the classic look
            Shape {
                opacity: bar.dynamicIsland ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.Bezier; easing.bezierCurve: [0.32, 0.72, 0, 1] } }
                anchors.fill: parent
                antialiasing: true
                ShapePath {
                    fillColor: colors.alpha(colors.surface, 0.60)
                    strokeColor: "transparent"
                    strokeWidth: 0
                    startX: 0; startY: 0
                    PathLine { x: island.width; y: 0 }
                    PathLine { x: island.width - island.inset; y: island.height - island.cr }
                    PathQuad { controlX: island.width - island.inset; controlY: island.height; x: island.width - island.inset - island.cr; y: island.height }
                    PathLine { x: island.inset + island.cr; y: island.height }
                    PathQuad { controlX: island.inset; controlY: island.height; x: island.inset; y: island.height - island.cr }
                }
                // hairline border — three visible edges only, never across the screen top;
                // protruding bottom angles get the same rounded corners as the fill
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: colors.alpha(colors.primary, 0.28)
                    strokeWidth: 1
                    startX: 0.5; startY: 0
                    PathLine { x: island.inset; y: island.height - island.cr }
                    PathQuad { controlX: island.inset; controlY: island.height - 0.5; x: island.inset + island.cr; y: island.height - 0.5 }
                    PathLine { x: island.width - island.inset - island.cr; y: island.height - 0.5 }
                    PathQuad { controlX: island.width - island.inset; controlY: island.height - 0.5; x: island.width - island.inset; y: island.height - island.cr }
                    PathLine { x: island.width - 0.5; y: 0 }
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.RightButton
                onClicked: (mouse) => {
                    if (mouse.button === Qt.RightButton) bar.dynamicIsland = !bar.dynamicIsland
                }
            }

            RowLayout {
                id: islandRow
                anchors.centerIn: parent
                anchors.verticalCenterOffset: bar.dynamicIsland ? 0 : -1
                Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 220; easing.type: Easing.Bezier; easing.bezierCurve: [0.32, 0.72, 0, 1] } }
                spacing: 10
                // clock left
                Clock {
                    id: clockItem
                    colors: bar.colors
                    onPinRequested: clockWin.open = !clockWin.open
                }
                Rectangle {
                    width: 1; height: 14
                    color: colors.alpha(colors.outline, 0.24)
                    Layout.alignment: Qt.AlignVCenter
                }
                // Adaptive NowPlaying — collapses cleanly when nothing is playing
                NowPlaying {
                    id: nowPlaying
                    colors: bar.colors
                    visible: hasPlayer
                    Layout.alignment: Qt.AlignVCenter
                    onHoverChanged: function(h) {
                        if (h) { musicLinger.stop(); bar.musicHover = true }
                        else musicLinger.restart()
                    }
                }
                Rectangle {
                    visible: nowPlaying.hasPlayer
                    width: 1; height: 14
                    color: colors.alpha(colors.outline, 0.24)
                    Layout.alignment: Qt.AlignVCenter
                }
                // bell right
                BellButton {
                    colors: bar.colors
                    historyCount: ntfy.historyCount
                    panelOpen: ntfy.panelOpen
                    onToggleRequested: ntfy.togglePanel()
                }
            }
        }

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
