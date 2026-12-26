import Quickshell
import Quickshell.Hyprland
import QtQuick

// Workspaces — segmented control pill (waybar style.css parity).
// Single unified MouseArea across all pills:
// - Click: focus workspace
// - Drag from one pill to another: move all windows from source workspace to target workspace & focus it
// - Scroll: cycle workspaces
Item {
    id: root

    property var colors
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

    // Hover & drag-and-drop state
    property int hoveredWs: -1
    property int dragSourceWs: -1
    property int dragTargetWs: -1
    property bool isDragging: false
    property real pressX: 0

    function wsIdAtContainerX(cx) {
        var rx = cx - btnRow.x
        var closestId = -1
        var closestDist = 1e9
        for (var i = 0; i < btnRow.children.length; i++) {
            var c = btnRow.children[i]
            if (!c || c.wsId === undefined) continue
            if (rx >= c.x && rx <= c.x + c.width) return c.wsId
            var center = c.x + c.width / 2
            var d = Math.abs(rx - center)
            if (d < closestDist) {
                closestDist = d
                closestId = c.wsId
            }
        }
        return closestId
    }

    function moveWorkspaceWindows(fromWs, toWs) {
        if (fromWs <= 0 || toWs <= 0 || fromWs === toWs) return
        var lua = 'for _, w in ipairs(hl.get_windows()) do '
            + 'if w.workspace and w.workspace.id == ' + fromWs + ' then '
            + 'hl.dispatch(hl.dsp.window.move({ workspace = "' + toWs + '", follow = false, window = "address:" .. w.address })) '
            + 'end end; '
            + 'o.workspaces.focus(' + toWs + ')()'
        Quickshell.execDetached(["hyprctl", "eval", lua])
    }

    implicitWidth: btnRow.implicitWidth + 8
    implicitHeight: 28

    // segmented-control container (width driven by the Row's implicit size — no childrenRect)
    Rectangle {
        id: container
        anchors.centerIn: parent
        width: btnRow.implicitWidth + 8
        height: 28
        radius: 12
        color: colors.alpha(colors.surface, 0.55)
        border.width: 1
        border.color: root.isDragging ? colors.alpha(colors.primary, 0.55) : colors.alpha(colors.outline, 0.15)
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

                    width: Math.max(20, label.implicitWidth + 14)
                    height: 22
                    radius: 9
                    opacity: isDragSource ? 0.42 : 1.0
                    scale: isDragTarget ? 1.14 : (isDragSource ? 0.88 : 1.0)
                    color: isDragTarget ? colors.alpha(colors.primary, 0.30)
                         : isActive ? "transparent"
                         : isUrgent ? colors.error
                         : hovered ? colors.alpha(colors.surfaceVariant, 0.4)
                         : "transparent"
                    border.width: isDragTarget ? 1.5 : 0
                    border.color: isDragTarget ? colors.primary : "transparent"

                    Behavior on color { ColorAnimation { duration: 160 } }
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                    // active glow (box-shadow stand-in)
                    Rectangle {
                        visible: btn.isActive && !btn.isDragTarget
                        anchors.fill: parent
                        radius: 9
                        y: 1
                        color: colors.alpha(colors.primary, 0.35)
                    }

                    // active gradient fill
                    Rectangle {
                        visible: btn.isActive && !btn.isDragTarget
                        anchors.fill: parent
                        radius: 9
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
                        color: btn.isDragTarget ? colors.primary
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

        // Single unified MouseArea over the entire workspace pill strip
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
                var wsId = root.wsIdAtContainerX(mouse.x)
                root.dragSourceWs = wsId
                root.dragTargetWs = wsId
                root.pressX = mouse.x
                root.isDragging = false
            }

            onPositionChanged: function(mouse) {
                var wsId = root.wsIdAtContainerX(mouse.x)
                root.hoveredWs = wsId
                if (pressed && root.dragSourceWs > 0) {
                    if (!root.isDragging && Math.abs(mouse.x - root.pressX) > 6) {
                        root.isDragging = true
                    }
                    if (root.isDragging && wsId > 0) {
                        root.dragTargetWs = wsId
                    }
                }
            }

            onReleased: function(mouse) {
                var wasDragging = root.isDragging
                var src = root.dragSourceWs
                var dst = root.wsIdAtContainerX(mouse.x)
                if (dst <= 0) dst = root.dragTargetWs
                root.isDragging = false
                root.dragSourceWs = -1
                root.dragTargetWs = -1

                if (wasDragging) {
                    if (src > 0 && dst > 0 && src !== dst) {
                        root.moveWorkspaceWindows(src, dst)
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
