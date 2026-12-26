import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

// WorkspaceViewer — Flagship 3x3 Mission Control Overview (SUPER + SHIFT + O).
//   - Displays all 9 workspaces in a crisp 3x3 grid with real scaled window geometry
//   - Type anywhere while open to filter by app or window title (Enter jumps straight to match)
//   - Click-and-drag any workspace card onto another to move or atomically swap workspaces
//   - Click a window row to focus it; middle-click to close it; 1-9 to jump; Shift+1-9 to send window
PanelWindow {
    id: root

    property var colors
    property bool open: false
    property string filterQuery: ""

    // Drag-and-drop workspace move/swap state inside the 3x3 grid
    property int dragSourceWs: -1
    property int dragTargetWs: -1
    property bool isDragging: false
    property real dragStartX: 0
    property real dragStartY: 0

    visible: root.open
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    IpcHandler {
        target: "wsview"
        function toggle(): void { root.open = !root.open }
    }

    // All 9 workspaces always shown in a clean 3x3 grid
    readonly property var wsList: Hyprland.workspaces.values
    readonly property var shownIds: {
        var ids = {}
        for (var i = 1; i <= 9; i++) ids[i] = true
        for (var j = 0; j < wsList.length; j++)
            if (wsList[j].id > 0) ids[wsList[j].id] = true
        return Object.keys(ids).map(Number).sort(function(a, b) { return a - b })
    }
    readonly property int perRow: 3
    readonly property int rows: Math.max(1, Math.ceil(root.shownIds.length / root.perRow))
    readonly property int cellH: 192

    property var wsDataMap: ({})

    function refresh(): void {
        var fId = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.activeWorkspace.id : -1
        var tls = Hyprland.toplevels ? Hyprland.toplevels.values : []
        var map = {}
        for (var k = 0; k < root.shownIds.length; k++) {
            var id = root.shownIds[k]
            var w = null
            for (var j = 0; j < root.wsList.length; j++)
                if (root.wsList[j].id === id) { w = root.wsList[j]; break }
            var mon = w ? w.monitor : null
            var scale = (mon && mon.scale > 0) ? mon.scale : 1
            var wins = []
            for (var i = 0; i < tls.length; i++) {
                var t = tls[i]
                if (!t || !t.workspace || t.workspace.id !== id) continue
                var raw = t.lastIpcObject
                if (!raw || raw.hidden === true) continue
                var at = raw.at, sz = raw.size
                var hasGeom = at && at.length >= 2 && sz && sz.length >= 2
                wins.push({
                    addr: raw.address || "",
                    cls: raw.class || raw.initialClass || "",
                    title: t.title || raw.title || "",
                    activated: !!t.activated,
                    urgent: !!t.urgent,
                    gx: hasGeom ? at[0] : -1, gy: hasGeom ? at[1] : -1,
                    gw: hasGeom ? sz[0] : 0, gh: hasGeom ? sz[1] : 0
                })
            }
            map[String(id)] = {
                active: ((w && w.active) ? true : false) || id === fId,
                urgent: !!((w && w.urgent) ? true : false),
                monName: mon ? mon.name : "",
                monX: mon ? mon.x / scale : 0,
                monY: mon ? mon.y / scale : 0,
                monW: mon ? mon.width / scale : 1920,
                monH: mon ? mon.height / scale : 1080,
                wins: wins
            }
        }
        root.wsDataMap = map
    }

    function wsMatchesFilter(wsId) {
        var q = root.filterQuery.trim().toLowerCase()
        if (!q) return true
        var d = root.wsDataMap[String(wsId)]
        if (!d || !d.wins) return false
        for (var i = 0; i < d.wins.length; i++) {
            var w = d.wins[i]
            if ((w.cls || "").toLowerCase().indexOf(q) !== -1 || (w.title || "").toLowerCase().indexOf(q) !== -1)
                return true
        }
        return false
    }

    function firstMatchingWindow() {
        var q = root.filterQuery.trim().toLowerCase()
        if (!q) return null
        for (var k = 0; k < root.shownIds.length; k++) {
            var id = root.shownIds[k]
            var d = root.wsDataMap[String(id)]
            if (!d || !d.wins) continue
            for (var i = 0; i < d.wins.length; i++) {
                var w = d.wins[i]
                if ((w.cls || "").toLowerCase().indexOf(q) !== -1 || (w.title || "").toLowerCase().indexOf(q) !== -1)
                    return { wsId: id, addr: w.addr }
            }
        }
        return null
    }

    function wsIdAtGridPoint(gx, gy) {
        for (var i = 0; i < grid.children.length; i++) {
            var c = grid.children[i]
            if (!c || c.wsId === undefined) continue
            if (gx >= c.x && gx <= c.x + c.width && gy >= c.y && gy <= c.y + c.height) {
                return c.wsId
            }
        }
        return -1
    }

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
        refreshSoon.restart()
    }

    Timer {
        id: refreshSoon
        interval: 140
        onTriggered: root.refresh()
    }
    Timer {
        interval: 1000
        running: root.open
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) { if (root.open) root.refresh() }
    }
    onOpenChanged: {
        if (open) {
            root.filterQuery = ""
            root.isDragging = false
            root.dragSourceWs = -1
            root.dragTargetWs = -1
            root.refresh()
            card.forceActiveFocus()
        }
    }

    function jumpTo(id: int): void {
        Quickshell.execDetached(["hyprctl", "eval", "o.workspaces.focus(" + id + ")()"])
        root.open = false
    }
    function cycle(dir: int): void {
        var ids = root.shownIds
        var mon = Hyprland.focusedMonitor
        var fId = (mon && mon.activeWorkspace) ? mon.activeWorkspace.id : -1
        var cur = ids.indexOf(fId)
        if (cur < 0) cur = 0
        var targetId = ids[(cur + dir + ids.length) % ids.length]
        Quickshell.execDetached(["hyprctl", "eval", "o.workspaces.focus(" + targetId + ")()"])
    }

    // dimmed backdrop — click to dismiss
    Rectangle {
        anchors.fill: parent
        color: colors.alpha(colors.background, root.open ? 0.58 : 0)
        Behavior on color { ColorAnimation { duration: 200 } }
        MouseArea { anchors.fill: parent; onClicked: root.open = false }
    }

    // centered 3x3 Mission Control card
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 1020
        height: 92 + root.rows * root.cellH + (root.rows - 1) * 14
        radius: 22
        color: colors.alpha(colors.background, 0.95)
        border.width: 1
        border.color: colors.alpha(colors.outline, 0.28)
        opacity: root.open ? 1 : 0
        scale: root.open ? 1 : 0.93
        focus: root.open
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        Keys.onEscapePressed: {
            if (root.filterQuery !== "") root.filterQuery = ""
            else root.open = false
        }
        Keys.onLeftPressed: if (root.filterQuery === "") root.cycle(-1)
        Keys.onRightPressed: if (root.filterQuery === "") root.cycle(1)
        Keys.onReturnPressed: {
            var m = root.firstMatchingWindow()
            if (m) {
                if (/^0x[0-9a-fA-F]+$/.test(m.addr))
                    Quickshell.execDetached(["hyprctl", "eval", 'hl.dispatch(hl.dsp.focus({ window = "address:' + m.addr + '" }))'])
                else
                    root.jumpTo(m.wsId)
                root.open = false
            }
        }
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Backspace) {
                if (root.filterQuery.length > 0) root.filterQuery = root.filterQuery.slice(0, -1)
                event.accepted = true
                return
            }
            if (root.filterQuery === "" && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                var id = event.key - Qt.Key_1 + 1
                if (root.shownIds.indexOf(id) !== -1) {
                    if ((event.modifiers & Qt.ShiftModifier) !== 0)
                        Quickshell.execDetached(["hyprctl", "eval", "o.workspaces.move_window(" + id + ")()"])
                    else
                        root.jumpTo(id)
                    event.accepted = true
                    return
                }
            }
            if (event.text && event.text.length === 1 && event.text >= " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                root.filterQuery += event.text
                event.accepted = true
            }
        }

        ColumnLayout {
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 22 }
            spacing: 14

            // Header with live type-to-filter pill
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Text {
                    text: "󰮯 Mission Control"
                    color: colors.foreground
                    font.family: colors.fontSans
                    font.pixelSize: 15
                    font.weight: Font.ExtraBold
                    font.letterSpacing: 1.0
                }

                // Live filter pill (appears immediately as you type)
                Rectangle {
                    visible: root.filterQuery !== ""
                    implicitWidth: filterRow.implicitWidth + 18
                    height: 26
                    radius: 13
                    color: colors.alpha(colors.primary, 0.20)
                    border.width: 1
                    border.color: colors.primary
                    Row {
                        id: filterRow
                        anchors.centerIn: parent
                        spacing: 6
                        Text { text: "󰍉"; color: colors.primary; font.family: colors.fontSans; font.pixelSize: 12 }
                        Text { text: root.filterQuery; color: colors.foreground; font.family: colors.fontSans; font.pixelSize: 12; font.weight: Font.Bold }
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: root.isDragging
                        ? ("Dragging WS " + root.dragSourceWs + (root.dragTargetWs > 0 && root.dragTargetWs !== root.dragSourceWs ? (" → WS " + root.dragTargetWs) : ""))
                        : "Type to filter · Drag card to move/swap · 1–9 jump · Mid-click closes · ESC"
                    color: root.isDragging ? colors.primary : colors.alpha(colors.outline, 0.62)
                    font.family: colors.fontSans
                    font.pixelSize: 11
                    font.weight: Font.Bold
                }
            }

            // 3x3 Workspace Grid
            Flow {
                id: grid
                Layout.fillWidth: true
                Layout.preferredHeight: root.rows * root.cellH + (root.rows - 1) * 14
                spacing: 14

                Repeater {
                    model: root.shownIds

                    delegate: Rectangle {
                        id: cell

                        required property var modelData
                        readonly property int wsId: modelData
                        readonly property var d: root.wsDataMap[String(wsId)] ?? null
                        readonly property bool isActive: d ? d.active : false
                        readonly property bool isUrgent: d ? d.urgent : false
                        readonly property var wins: d ? d.wins : []
                        readonly property bool hovered: cellMouse.containsMouse
                        readonly property bool matchesFilter: root.wsMatchesFilter(wsId)
                        readonly property bool isDragSource: root.isDragging && root.dragSourceWs === wsId
                        readonly property bool isDragTarget: root.isDragging && root.dragTargetWs === wsId && root.dragSourceWs !== wsId
                        readonly property bool willSwap: isDragTarget && wins.length > 0
                        readonly property real stageW: cell.width - 24
                        readonly property real stageH: 80
                        readonly property var tiles: {
                            var out = []
                            if (!d) return out
                            for (var i = 0; i < wins.length; i++) {
                                var win = wins[i]
                                if (win.gx < 0 || win.gw <= 0 || win.gh <= 0) continue
                                out.push({
                                    x: (win.gx - d.monX) / d.monW,
                                    y: (win.gy - d.monY) / d.monH,
                                    w: win.gw / d.monW,
                                    h: win.gh / d.monH,
                                    activated: win.activated,
                                    urgent: win.urgent
                                })
                            }
                            return out
                        }

                        width: (grid.width - 2 * 14) / root.perRow
                        height: root.cellH
                        radius: 16
                        opacity: isDragSource ? 0.45 : (matchesFilter ? 1.0 : 0.28)
                        color: isDragTarget ? colors.alpha(willSwap ? colors.secondary : colors.primary, 0.24)
                             : cell.isActive ? "transparent"
                             : cell.hovered ? colors.alpha(colors.primary, 0.14)
                             : colors.alpha(colors.surfaceVariant, 0.32)
                        border.width: isDragTarget ? 2 : 1
                        border.color: isDragTarget ? (willSwap ? colors.secondary : colors.primary)
                             : cell.isUrgent ? colors.error
                             : (root.filterQuery !== "" && matchesFilter) ? colors.primary
                             : cell.isActive ? "transparent"
                             : cell.hovered ? colors.alpha(colors.primary, 0.45)
                             : colors.alpha(colors.outline, 0.18)

                        transform: Translate {
                            y: (cell.hovered && !root.isDragging) ? -3 : 0
                            Behavior on y { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        }
                        scale: isDragTarget ? 1.04 : (cell.hovered && !root.isDragging ? 1.02 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: 140 } }
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        Rectangle {
                            visible: cell.isActive && !cell.isDragTarget
                            anchors.fill: parent
                            radius: 16
                            y: 3
                            z: -1
                            color: colors.alpha(colors.primary, 0.36)
                        }

                        Rectangle {
                            visible: cell.isActive && !cell.isDragTarget
                            anchors.fill: parent
                            radius: 16
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: colors.primary }
                                GradientStop { position: 1; color: colors.alpha(colors.secondary, 0.9) }
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    text: "WS " + cell.wsId
                                    color: (cell.isActive && !cell.isDragTarget) ? colors.background
                                         : cell.hovered ? colors.foreground
                                         : colors.alpha(colors.foreground, 0.88)
                                    font.family: colors.fontSans
                                    font.pixelSize: 13
                                    font.weight: Font.ExtraBold
                                }

                                Item { Layout.fillWidth: true }

                                Rectangle {
                                    Layout.preferredHeight: 18
                                    Layout.preferredWidth: Math.min(tagText.implicitWidth + 14, 140)
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: 9
                                    clip: true
                                    color: (cell.isActive && !cell.isDragTarget) ? colors.alpha(colors.background, 0.2)
                                         : colors.alpha(colors.surfaceVariant, 0.4)
                                    Text {
                                        id: tagText
                                        anchors.centerIn: parent
                                        text: cell.isDragTarget ? (cell.willSwap ? "⇄ SWAP" : "↓ DROP")
                                            : (cell.wins.length + (cell.wins.length === 1 ? " win" : " wins"))
                                        color: cell.isDragTarget ? (cell.willSwap ? colors.secondary : colors.primary)
                                             : (cell.isActive ? colors.alpha(colors.background, 0.8) : colors.alpha(colors.outline, 0.78))
                                        font.family: colors.fontSans
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }
                                }
                            }

                            // Mini-screen geometry preview
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: cell.stageH
                                radius: 10
                                color: (cell.isActive && !cell.isDragTarget) ? colors.alpha(colors.background, 0.18)
                                     : colors.alpha(colors.background, 0.52)
                                border.width: 1
                                border.color: (cell.isActive && !cell.isDragTarget) ? colors.alpha(colors.background, 0.2)
                                     : colors.alpha(colors.outline, 0.15)

                                Item {
                                    anchors.fill: parent
                                    anchors.margins: 5
                                    clip: true

                                    Repeater {
                                        model: cell.tiles
                                        delegate: Rectangle {
                                            required property var modelData
                                            x: Math.max(0, Math.min(parent.width - 2, modelData.x * parent.width))
                                            y: Math.max(0, Math.min(parent.height - 2, modelData.y * parent.height))
                                            width: Math.max(6, Math.min(parent.width, modelData.w * parent.width))
                                            height: Math.max(6, Math.min(parent.height, modelData.h * parent.height))
                                            radius: 4
                                            color: modelData.urgent ? colors.alpha(colors.error, 0.75)
                                                 : modelData.activated ? colors.alpha(colors.primary, 0.85)
                                                 : cell.isActive ? colors.alpha(colors.background, 0.55)
                                                 : colors.alpha(colors.foreground, 0.45)
                                            border.width: modelData.activated ? 1.5 : 0
                                            border.color: cell.isActive ? colors.background : colors.primary
                                        }
                                    }

                                    Text {
                                        visible: cell.tiles.length === 0
                                        anchors.centerIn: parent
                                        text: "EMPTY"
                                        color: (cell.isActive && !cell.isDragTarget) ? colors.alpha(colors.background, 0.5)
                                             : colors.alpha(colors.outline, 0.35)
                                        font.family: colors.fontSans
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                        font.letterSpacing: 1.5
                                    }
                                }
                            }

                            // Window list (click focuses window, middle-click closes)
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 50
                                spacing: 2

                                Repeater {
                                    model: cell.wins.slice(0, 3)
                                    delegate: Item {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 15

                                        Text {
                                            anchors.fill: parent
                                            verticalAlignment: Text.AlignVCenter
                                            text: (modelData.cls || "?") + (modelData.title ? "  ·  " + modelData.title : "")
                                            elide: Text.ElideRight
                                            color: modelData.urgent ? colors.error
                                                 : (cell.isActive && !cell.isDragTarget) ? colors.alpha(colors.background, 0.88)
                                                 : (modelData.activated ? colors.primary : colors.alpha(colors.foreground, 0.76))
                                            font.family: colors.fontSans
                                            font.pixelSize: 11
                                            font.weight: modelData.activated ? Font.Bold : Font.Medium
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                            onClicked: (mouse) => {
                                                var addr = String(modelData.addr || "")
                                                if (!/^0x[0-9a-fA-F]+$/.test(addr)) return
                                                if (mouse.button === Qt.MiddleButton) {
                                                    Quickshell.execDetached(["hyprctl", "eval", 'hl.dispatch(hl.dsp.focus({ window = "address:' + addr + '" })); hl.dispatch(hl.dsp.window.close())'])
                                                    refreshSoon.restart()
                                                } else {
                                                    Quickshell.execDetached(["hyprctl", "eval", 'hl.dispatch(hl.dsp.focus({ window = "address:' + addr + '" }))'])
                                                    root.open = false
                                                }
                                            }
                                        }
                                    }
                                }

                                Text {
                                    visible: cell.wins.length === 0
                                    Layout.fillWidth: true
                                    text: cell.isActive ? "CURRENT" : "CLICK OR DROP HERE"
                                    color: (cell.isActive && !cell.isDragTarget) ? colors.alpha(colors.background, 0.6)
                                         : colors.alpha(colors.outline, 0.4)
                                    font.family: colors.fontSans
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                }
                            }
                        }

                        // Click to jump OR press-and-drag onto another cell to move/swap workspaces
                        MouseArea {
                            id: cellMouse
                            anchors.fill: parent
                            z: -1
                            hoverEnabled: true
                            preventStealing: true
                            cursorShape: root.isDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                            onPressed: function(mouse) {
                                if (mouse.button !== Qt.LeftButton) return
                                var pt = grid.mapFromItem(cellMouse, mouse.x, mouse.y)
                                root.dragSourceWs = cell.wsId
                                root.dragTargetWs = cell.wsId
                                root.dragStartX = pt.x
                                root.dragStartY = pt.y
                                root.isDragging = false
                            }
                            onPositionChanged: function(mouse) {
                                if (root.dragSourceWs !== cell.wsId || !(mouse.buttons & Qt.LeftButton)) return
                                var pt = grid.mapFromItem(cellMouse, mouse.x, mouse.y)
                                if (!root.isDragging && (Math.abs(pt.x - root.dragStartX) > 10 || Math.abs(pt.y - root.dragStartY) > 10)) {
                                    root.isDragging = true
                                }
                                if (root.isDragging) {
                                    var target = root.wsIdAtGridPoint(pt.x, pt.y)
                                    if (target > 0) root.dragTargetWs = target
                                }
                            }
                            onReleased: function(mouse) {
                                if (mouse.button !== Qt.LeftButton) return
                                var wasDrag = root.isDragging
                                var src = root.dragSourceWs
                                var dst = root.dragTargetWs
                                root.isDragging = false
                                root.dragSourceWs = -1
                                root.dragTargetWs = -1
                                if (wasDrag) {
                                    if (src > 0 && dst > 0 && src !== dst) root.moveOrSwapWorkspace(src, dst)
                                } else {
                                    root.jumpTo(cell.wsId)
                                }
                            }
                            onCanceled: {
                                root.isDragging = false
                                root.dragSourceWs = -1
                                root.dragTargetWs = -1
                            }
                        }
                    }
                }
            }
        }
    }
}
