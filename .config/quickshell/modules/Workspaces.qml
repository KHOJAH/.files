import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// Workspaces — 9-tab segmented control pill.
// - Click: focus workspace
// - Drag onto empty tab: move all windows from source -> target & focus target
// - Drag onto occupied tab: smart swap (source <-> target) & focus target
// - Hover any occupied tab: frosted tooltip underneath listing apps on that workspace
// - Scroll: cycle workspaces
Item {
    id: root

    property var colors
    property bool stripMode: false
    readonly property var wsList: Hyprland.workspaces.values
    readonly property var focusedWsId: Hyprland.focusedMonitor
        ? Hyprland.focusedMonitor.activeWorkspace.id : -1
    readonly property var shownIds: {
        var ids = {}
        for (var i = 1; i <= 9; i++) ids[i] = true
        for (var j = 0; j < wsList.length; j++)
            if (wsList[j].id > 0) ids[wsList[j].id] = true
        return Object.keys(ids).map(Number).sort(function(a, b) { return a - b })
    }

    // Per-workspace app summary map (wsId -> ["Spotify", "T3 Code", ...])
    property var appsByWs: ({})

    // Hover & drag-and-drop state
    property int hoveredWs: -1
    property real hoveredCenterX: 16
    property int dragSourceWs: -1
    property int dragTargetWs: -1
    property bool isDragging: false
    property real pressX: 0

    readonly property var hoveredApps: (hoveredWs > 0 && appsByWs[hoveredWs]) ? appsByWs[hoveredWs] : []
    readonly property bool showTooltip: !isDragging && hoveredWs > 0 && hoveredApps.length > 0

    Component.onCompleted: clientsRefreshProc.running = true

    // Event-driven window map refresh via Hyprland socket2 (0% idle CPU)
    Process {
        id: wsEventProc
        running: true
        command: ["socat", "-U", "-", "UNIX-CONNECT:" + Quickshell.env("XDG_RUNTIME_DIR") + "/hypr/" + Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") + "/.socket2.sock"]
        stdout: SplitParser {
            onRead: function(line) {
                if (line.indexOf("openwindow>>") === 0 || line.indexOf("closewindow>>") === 0 || line.indexOf("movewindow") === 0) {
                    refreshMapTimer.restart()
                }
            }
        }
    }
    Timer {
        id: refreshMapTimer
        interval: 120
        onTriggered: if (!clientsRefreshProc.running) clientsRefreshProc.running = true
    }

    function prettyAppName(cls) {
        if (!cls) return ""
        var entries = DesktopEntries.applications.values
        var low = cls.toLowerCase()
        for (var i = 0; i < entries.length; i++) {
            var e = entries[i]
            var sc = (e.startupClass || "").toLowerCase()
            var eid = (e.id || "").toLowerCase()
            if ((sc && sc === low) || (eid && eid === low)) return e.name || cls
        }
        var tail = cls.split(".").pop() || cls
        return tail.charAt(0).toUpperCase() + tail.slice(1)
    }

    Process {
        id: clientsRefreshProc
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    var list = JSON.parse(text)
                    var map = {}
                    for (var i = 0; i < list.length; i++) {
                        var w = list[i]
                        if (!w.mapped || !w.workspace || w.workspace.id <= 0) continue
                        var wid = w.workspace.id
                        var nm = root.prettyAppName(w.class || w.initialClass || w.title || "")
                        if (!nm) continue
                        if (!map[wid]) map[wid] = []
                        if (map[wid].indexOf(nm) === -1) map[wid].push(nm)
                    }
                    root.appsByWs = map
                } catch (e) {}
            }
        }
    }

    function pillInfoAtContainerX(cx) {
        var rx = cx - btnRow.x
        var best = { wsId: -1, centerX: 16 }
        var closestDist = 1e9
        for (var i = 0; i < btnRow.children.length; i++) {
            var c = btnRow.children[i]
            if (!c || c.wsId === undefined) continue
            var center = btnRow.x + c.x + c.width / 2
            if (rx >= c.x && rx <= c.x + c.width) return { wsId: c.wsId, centerX: center }
            var d = Math.abs(rx - (c.x + c.width / 2))
            if (d < closestDist) {
                closestDist = d
                best = { wsId: c.wsId, centerX: center }
            }
        }
        return best
    }

    // Smart Move / Swap:
    // - If target workspace is empty: moves all windows from fromWs -> toWs
    // - If target workspace is occupied: atomically swaps fromWs <-> toWs
    function moveOrSwapWorkspace(fromWs, toWs) {
        if (fromWs <= 0 || toWs <= 0 || fromWs === toWs) return
        var lua = 'local src, dst = {}, {}; '
            + 'for _, w in ipairs(hl.get_windows()) do '
            + 'if w.workspace then '
            + 'if w.workspace.id == ' + fromWs + ' then src[#src+1] = w.address '
            + 'elseif w.workspace.id == ' + toWs + ' then dst[#dst+1] = w.address end '
            + 'end end; '
            + 'for _, a in ipairs(src) do hl.dispatch(hl.dsp.window.move({ workspace = "' + toWs + '", follow = false, window = "address:" .. a })) end; '
            + 'for _, a in ipairs(dst) do hl.dispatch(hl.dsp.window.move({ workspace = "' + fromWs + '", follow = false, window = "address:" .. a })) end; '
            + 'o.workspaces.focus(' + toWs + ')()'
        Quickshell.execDetached(["hyprctl", "eval", lua])
        refreshMapTimer.restart()
    }

    implicitWidth: btnRow.implicitWidth + (root.stripMode ? 4 : 10)
    implicitHeight: root.stripMode ? 24 : 28

    // Frosted hover tooltip directly below the hovered occupied workspace tab
    PanelWindow {
        id: wsTipWin
        visible: root.showTooltip
        anchors { top: true; left: true }
        margins { top: root.stripMode ? 34 : 40; left: Math.max(10, Math.round(root.hoveredCenterX - tipCard.implicitWidth / 2 + (root.stripMode ? 12 : 10))) }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.namespace: "qs-nowplaying"
        WlrLayershell.layer: WlrLayer.Overlay
        implicitWidth: tipCard.implicitWidth + 4
        implicitHeight: tipCard.implicitHeight + 4
        mask: Region {}  // click-through display tooltip

        Rectangle {
            id: tipCard
            anchors.centerIn: parent
            implicitWidth: tipRow.implicitWidth + 18
            implicitHeight: 28
            radius: 11
            color: colors.alpha(colors.background, 0.90)
            border.width: 1
            border.color: colors.alpha(colors.primary, 0.32)

            Row {
                id: tipRow
                anchors.centerIn: parent
                spacing: 6
                Rectangle {
                    width: 17; height: 17; radius: 6
                    anchors.verticalCenter: parent.verticalCenter
                    color: colors.alpha(colors.primary, 0.22)
                    Text {
                        anchors.centerIn: parent
                        text: String(root.hoveredWs)
                        color: colors.primary
                        font.family: colors.fontSans
                        font.pixelSize: 10
                        font.weight: Font.ExtraBold
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.hoveredApps.join("  ·  ")
                    color: colors.foreground
                    font.family: colors.fontSans
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    // Unified dark-glass capsule (or flat borderless in stripMode)
    Rectangle {
        id: container
        anchors.centerIn: parent
        width: btnRow.implicitWidth + (root.stripMode ? 4 : 10)
        height: root.stripMode ? 24 : 28
        radius: root.stripMode ? 8 : 14
        color: root.stripMode
            ? (root.isDragging ? colors.alpha(colors.surfaceVariant, 0.32) : "transparent")
            : colors.alpha(colors.background, 0.88)
        border.width: root.stripMode ? (root.isDragging ? 1 : 0) : 1
        border.color: root.isDragging ? colors.alpha(colors.primary, 0.55) : colors.alpha(colors.outline, 0.20)
        Behavior on border.color { ColorAnimation { duration: 150 } }

        Row {
            id: btnRow
            anchors.centerIn: parent
            spacing: 2

            Repeater {
                model: root.shownIds

                delegate: Rectangle {
                    id: btn

                    required property var modelData
                    readonly property int wsId: modelData
                    readonly property var ws: root.wsList.find(w => w.id === wsId) ?? null
                    readonly property bool isActive: ws ? ws.active || wsId === root.focusedWsId : false
                    readonly property bool isEmpty: ws ? ws.toplevels.values.length === 0 : true
                    readonly property bool isUrgent: ws ? ws.urgent : false
                    readonly property bool hovered: !root.isDragging && root.hoveredWs === wsId
                    readonly property bool isDragSource: root.isDragging && root.dragSourceWs === wsId
                    readonly property bool isDragTarget: root.isDragging && root.dragTargetWs === wsId && root.dragSourceWs !== wsId
                    readonly property bool willSwap: isDragTarget && !isEmpty

                    width: Math.max(20, label.implicitWidth + 12)
                    height: 20
                    radius: 10
                    opacity: isDragSource ? 0.42 : 1.0
                    scale: isDragTarget ? 1.14 : (isDragSource ? 0.88 : 1.0)
                    color: isDragTarget
                         ? colors.alpha(willSwap ? colors.secondary : colors.primary, 0.30)
                         : isActive ? "transparent"
                         : isUrgent ? colors.error
                         : hovered ? colors.alpha(colors.surfaceVariant, 0.4)
                         : "transparent"
                    border.width: isDragTarget ? 1.5 : 0
                    border.color: isDragTarget ? (willSwap ? colors.secondary : colors.primary) : "transparent"

                    Behavior on color { ColorAnimation { duration: 160 } }
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                    // active glow
                    Rectangle {
                        visible: btn.isActive && !btn.isDragTarget
                        anchors.fill: parent
                        radius: 10
                        y: 1
                        color: colors.alpha(colors.primary, 0.30)
                    }

                    // active gradient fill
                    Rectangle {
                        visible: btn.isActive && !btn.isDragTarget
                        anchors.fill: parent
                        radius: 10
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: colors.primary }
                            GradientStop { position: 1; color: colors.alpha(colors.secondary, 0.9) }
                        }
                    }

                    Text {
                        id: label
                        anchors.centerIn: parent
                        text: root.isDragging
                             ? String(btn.wsId)
                             : (btn.isActive ? "󰮯"
                                : (!btn.isEmpty ? "󰊠" : "󰑊"))
                        color: btn.isDragTarget ? (btn.willSwap ? colors.secondary : colors.primary)
                             : btn.isActive || btn.isUrgent ? colors.background
                             : btn.hovered ? colors.foreground
                             : root.isDragging ? colors.alpha(colors.foreground, 0.85)
                             : btn.isEmpty ? colors.alpha(colors.outline, 0.35)
                             : colors.alpha(colors.outline, 0.7)
                        font.family: colors.fontSans
                        font.pixelSize: root.isDragging ? 11 : (btn.isEmpty && !btn.isActive ? 8 : 12)
                        font.weight: Font.Bold
                        Behavior on color { ColorAnimation { duration: 160 } }
                    }
                }
            }
        }

        // Single unified MouseArea over the entire 9-tab workspace strip
        MouseArea {
            id: stripMouse
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            acceptedButtons: Qt.LeftButton
            cursorShape: root.isDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

            onExited: {
                if (!pressed) root.hoveredWs = -1
            }

            onPressed: function(mouse) {
                var info = root.pillInfoAtContainerX(mouse.x)
                root.dragSourceWs = info.wsId
                root.dragTargetWs = info.wsId
                root.pressX = mouse.x
                root.isDragging = false
            }

            onPositionChanged: function(mouse) {
                var info = root.pillInfoAtContainerX(mouse.x)
                root.hoveredWs = info.wsId
                root.hoveredCenterX = info.centerX
                if (pressed && root.dragSourceWs > 0) {
                    if (!root.isDragging && Math.abs(mouse.x - root.pressX) > 6) {
                        root.isDragging = true
                    }
                    if (root.isDragging && info.wsId > 0) {
                        root.dragTargetWs = info.wsId
                    }
                }
            }

            onReleased: function(mouse) {
                var wasDragging = root.isDragging
                var src = root.dragSourceWs
                var info = root.pillInfoAtContainerX(mouse.x)
                var dst = info.wsId > 0 ? info.wsId : root.dragTargetWs
                root.isDragging = false
                root.dragSourceWs = -1
                root.dragTargetWs = -1

                if (wasDragging) {
                    if (src > 0 && dst > 0 && src !== dst) {
                        root.moveOrSwapWorkspace(src, dst)
                    }
                } else if (src > 0) {
                    Quickshell.execDetached(["hyprctl", "eval", "o.workspaces.focus(" + src + ")()"])
                }
            }

            onCanceled: {
                root.isDragging = false
                root.dragSourceWs = -1
                root.dragTargetWs = -1
            }

            onWheel: function(wheel) {
                var dir = wheel.angleDelta.y > 0 ? "m-1" : "m+1"
                Quickshell.execDetached(["hyprctl", "eval", 'hl.dispatch(hl.dsp.focus({ workspace = "' + dir + '" }))'])
            }
        }
    }
}
