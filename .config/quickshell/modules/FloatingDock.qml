import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects

// FloatingDock — Auto-hide monochrome frosted-glass dock for currently open apps only.
// Features:
//   - Starts empty (no pinned apps, no OS utility buttons)
//   - Unified monochrome icon styling via Omarchy's active icon pack + Desaturate
//   - Workspace number badge (1-9) on every icon + brighter active-app highlight
//   - Multi-window dots + click-to-cycle across multiple windows of the same app
//   - Right-click quick menu: Pull Here · Toggle Float · Close
PanelWindow {
    id: root
    property var colors
    property bool dockEnabled: true
    property bool monochrome: true
    property bool revealed: false
    property var openApps: []
    property var themedIcons: ({})

    // Inline right-click context menu state
    property var ctxApp: null
    property real ctxCenterX: 0
    readonly property bool ctxOpen: ctxApp !== null

    readonly property bool isPointerInside: hoverZoneHandler.hovered || dockPillHandler.hovered || ctxMenuHandler.hovered
    readonly property bool hasApps: root.openApps.length > 0
    readonly property int activeWsId: Hyprland.focusedMonitor ? Hyprland.focusedMonitor.activeWorkspace.id : 1

    anchors { bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: root.dockEnabled && root.hasApps
    implicitHeight: root.ctxOpen ? 236 : (root.revealed ? 124 : 12)
    WlrLayershell.namespace: "qs-dock"
    WlrLayershell.layer: WlrLayer.Overlay
    mask: Region { item: hoverZone }

    IpcHandler {
        target: "dock"
        function toggleEnabled(): void { root.setDockEnabled(!root.dockEnabled) }
        function setEnabled(v: bool): void { root.setDockEnabled(v) }
        function isEnabled(): bool { return root.dockEnabled }
        function toggleMono(): void { root.setMonochrome(!root.monochrome) }
        function setMono(v: bool): void { root.setMonochrome(v) }
        function isMono(): bool { return root.monochrome }
        function reloadIcons(): void { if (!themeIconsProc.running) themeIconsProc.running = true }
        function setRevealed(v: bool): void { if (v) root.showDock(); else { root.ctxApp = null; root.revealed = false } }
    }

    function setDockEnabled(v) {
        root.dockEnabled = v
        if (!v) { root.ctxApp = null; root.revealed = false }
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.local/state/khojah && echo " + (v ? "1" : "0") + " > ~/.local/state/khojah/dock-enabled"])
    }

    function setMonochrome(v) {
        root.monochrome = !!v
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.local/state/khojah && echo " + (v ? "1" : "0") + " > ~/.local/state/khojah/dock-mono"])
    }

    onIsPointerInsideChanged: {
        if (isPointerInside) {
            showDock()
        } else if (root.revealed) {
            hideTimer.restart()
        }
    }

    Component.onCompleted: {
        stateLoader.running = true
        monoLoader.running = true
        themeIconsProc.running = true
    }

    Process {
        id: stateLoader
        command: ["sh", "-c", "cat ~/.local/state/khojah/dock-enabled 2>/dev/null || echo 1"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var val = text.trim()
                root.dockEnabled = (val !== "0")
            }
        }
    }

    Process {
        id: monoLoader
        command: ["sh", "-c", "cat ~/.local/state/khojah/dock-mono 2>/dev/null || echo 1"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.monochrome = (text.trim() !== "0")
        }
    }

    // Index Omarchy's active icon theme (~/.local/state/omarchy/current/icons/)
    Process {
        id: themeIconsProc
        command: ["sh", "-c", "ls -1 ~/.local/state/omarchy/current/icons 2>/dev/null"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var dir = Quickshell.env("HOME") + "/.local/state/omarchy/current/icons/"
                var map = {}
                var lines = text.split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var fname = lines[i].trim()
                    if (!fname) continue
                    var dot = fname.lastIndexOf(".")
                    if (dot <= 0) continue
                    var base = fname.slice(0, dot).toLowerCase()
                    var full = "file://" + dir + fname
                    if (!map[base] || fname.toLowerCase().endsWith(".svg")) {
                        map[base] = full
                    }
                }
                root.themedIcons = map
                if (!clientsProc.running) clientsProc.running = true
            }
        }
    }

    // Event-driven window open/close/move/focus watcher via Hyprland socket2 (0% idle CPU)
    Process {
        id: windowEventProc
        running: true
        command: ["socat", "-U", "-", "UNIX-CONNECT:" + Quickshell.env("XDG_RUNTIME_DIR") + "/hypr/" + Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") + "/.socket2.sock"]
        stdout: SplitParser {
            onRead: function(line) {
                if (line.indexOf("openwindow>>") === 0
                    || line.indexOf("closewindow>>") === 0
                    || line.indexOf("activewindow>>") === 0
                    || line.indexOf("movewindow") === 0) {
                    refreshClientsTimer.restart()
                }
            }
        }
    }

    Timer {
        id: refreshClientsTimer
        interval: 120
        onTriggered: if (!clientsProc.running) clientsProc.running = true
    }

    function findThemedIcon(candidates) {
        var map = root.themedIcons
        for (var i = 0; i < candidates.length; i++) {
            var c = (candidates[i] || "").toLowerCase().trim()
            if (!c) continue
            var slash = c.lastIndexOf("/")
            if (slash !== -1) c = c.slice(slash + 1)
            c = c.replace(/\.(svg|png|webp|jpg|ico)$/i, "")
            if (map[c]) return map[c]
            if (map["omarchy-" + c]) return map["omarchy-" + c]
            var parts = c.split(".")
            if (parts.length > 1) {
                var tail = parts[parts.length - 1]
                if (map[tail]) return map[tail]
                if (map["omarchy-" + tail]) return map["omarchy-" + tail]
            }
        }
        return ""
    }

    function resolveIcon(ic, candidates) {
        var themed = findThemedIcon(candidates)
        if (themed) return themed
        if (!ic) return ""
        if (ic.startsWith("file://")) return ic
        if (ic.startsWith("/")) return "file://" + ic
        return Quickshell.iconPath(ic, true) || Quickshell.iconPath(ic) || ""
    }

    function findDesktopEntry(cls, initialCls) {
        var entries = DesktopEntries.applications.values
        var needles = []
        if (cls) needles.push(cls.toLowerCase())
        if (initialCls && initialCls.toLowerCase() !== (cls || "").toLowerCase())
            needles.push(initialCls.toLowerCase())

        for (var n = 0; n < needles.length; n++) {
            var needle = needles[n]
            for (var i = 0; i < entries.length; i++) {
                var e = entries[i]
                var sc = (e.startupClass || "").toLowerCase()
                var eid = (e.id || "").toLowerCase()
                if ((sc && sc === needle) || (eid && eid === needle)) return e
            }
        }
        for (var n2 = 0; n2 < needles.length; n2++) {
            var needle2 = needles[n2]
            var shortName = needle2.split(".").pop()
            for (var j = 0; j < entries.length; j++) {
                var e2 = entries[j]
                if (!e2.icon) continue
                var sc2 = (e2.startupClass || "").toLowerCase()
                var eid2 = (e2.id || "").toLowerCase()
                var nm2 = (e2.name || "").toLowerCase()
                if (eid2.indexOf(needle2) !== -1 || sc2.indexOf(needle2) !== -1 ||
                    nm2 === needle2 || (shortName.length >= 3 && (eid2 === shortName || nm2 === shortName))) {
                    return e2
                }
            }
        }
        if (DesktopEntries.heuristicLookup) {
            var h = DesktopEntries.heuristicLookup(cls) || (initialCls ? DesktopEntries.heuristicLookup(initialCls) : null)
            if (h) return h
        }
        return null
    }

    Process {
        id: clientsProc
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    var list = JSON.parse(text)
                    var groups = {}
                    var order = []
                    for (var i = 0; i < list.length; i++) {
                        var w = list[i]
                        if (!w.mapped) continue
                        var cls = w.class || w.initialClass || ""
                        if (!cls) continue
                        var low = cls.toLowerCase()
                        var wsId = (w.workspace && w.workspace.id) ? w.workspace.id : 0
                        var fhid = (w.focusHistoryID !== undefined) ? w.focusHistoryID : 9999

                        if (!groups[low]) {
                            var entry = root.findDesktopEntry(cls, w.initialClass || "")
                            var displayName = (entry && entry.name) ? entry.name : (cls.split(".").pop() || w.title || cls)
                            var iconName = (entry && entry.icon) ? entry.icon : low
                            var candidates = [iconName, cls, w.initialClass || "", entry ? entry.id : "", displayName]
                            groups[low] = {
                                key: low,
                                name: displayName,
                                iconSource: root.resolveIcon(iconName, candidates),
                                windows: [],
                                isActive: false,
                                wsId: wsId,
                                bestFhid: fhid
                            }
                            order.push(low)
                        }

                        var g = groups[low]
                        g.windows.push({
                            address: w.address,
                            wsId: wsId,
                            fhid: fhid
                        })
                        if (fhid === 0) g.isActive = true
                        if (fhid < g.bestFhid) {
                            g.bestFhid = fhid
                            g.wsId = wsId
                        }
                    }

                    var apps = []
                    for (var k = 0; k < order.length; k++) {
                        var app = groups[order[k]]
                        // Stable address sort so multi-window cycling loops predictably
                        app.windows.sort(function(a, b) { return a.address.localeCompare(b.address) })
                        apps.push(app)
                    }
                    // Sort by workspace id so dock mirrors the top bar order
                    apps.sort(function(a, b) { return a.wsId - b.wsId })
                    root.openApps = apps
                } catch (e) {}
            }
        }
    }

    Timer {
        id: hideTimer
        interval: 850
        onTriggered: {
            if (!root.isPointerInside) {
                root.ctxApp = null
                root.revealed = false
            }
        }
    }

    function showDock() {
        hideTimer.stop()
        if (!root.revealed) {
            root.revealed = true
            if (!themeIconsProc.running) themeIconsProc.running = true
        }
    }

    // Left-click: focuses window, or cycles to next window if this app has 2+ windows and one is focused
    function focusOrCycleApp(item) {
        hideTimer.stop()
        root.ctxApp = null
        root.revealed = false
        if (!item.windows || item.windows.length === 0) return

        var targetAddr = item.windows[0].address
        if (item.windows.length === 1) {
            targetAddr = item.windows[0].address
        } else {
            // Find currently focused window (fhid === 0) in this group and pick next
            var activeIdx = -1
            var bestIdx = 0
            var bestFhid = 99999
            for (var i = 0; i < item.windows.length; i++) {
                if (item.windows[i].fhid === 0) activeIdx = i
                if (item.windows[i].fhid < bestFhid) {
                    bestFhid = item.windows[i].fhid
                    bestIdx = i
                }
            }
            targetAddr = activeIdx !== -1
                ? item.windows[(activeIdx + 1) % item.windows.length].address
                : item.windows[bestIdx].address
        }

        if (/^0x[0-9a-fA-F]+$/.test(targetAddr)) {
            Quickshell.execDetached(["hyprctl", "eval", 'hl.dispatch(hl.dsp.focus({ window = "address:' + targetAddr + '" }))'])
        }
    }

    function primaryAddr(item) {
        if (!item || !item.windows || item.windows.length === 0) return ""
        var best = item.windows[0]
        for (var i = 1; i < item.windows.length; i++) {
            if (item.windows[i].fhid < best.fhid) best = item.windows[i]
        }
        return best.address
    }

    function pullAppHere(item) {
        var addr = primaryAddr(item)
        root.ctxApp = null
        root.revealed = false
        if (!/^0x[0-9a-fA-F]+$/.test(addr)) return
        var ws = root.activeWsId > 0 ? root.activeWsId : 1
        var lua = 'hl.dispatch(hl.dsp.window.move({ workspace = "' + ws + '", follow = false, window = "address:' + addr + '" })); '
            + 'hl.dispatch(hl.dsp.focus({ window = "address:' + addr + '" }))'
        Quickshell.execDetached(["hyprctl", "eval", lua])
    }

    function toggleFloatApp(item) {
        var addr = primaryAddr(item)
        root.ctxApp = null
        root.revealed = false
        if (!/^0x[0-9a-fA-F]+$/.test(addr)) return
        var lua = 'hl.dispatch(hl.dsp.focus({ window = "address:' + addr + '" })); '
            + 'hl.dispatch(hl.dsp.window.float({ action = "toggle" }))'
        Quickshell.execDetached(["hyprctl", "eval", lua])
    }

    function closeAppWindow(item) {
        var addr = primaryAddr(item)
        root.ctxApp = null
        if (!/^0x[0-9a-fA-F]+$/.test(addr)) return
        var lua = 'hl.dispatch(hl.dsp.focus({ window = "address:' + addr + '" })); '
            + 'hl.dispatch(hl.dsp.window.close())'
        Quickshell.execDetached(["hyprctl", "eval", lua])
        refreshClientsTimer.restart()
    }

    // Masked hover zone: thin bottom-center sensor when hidden; expands around dock (+ context menu when open)
    Item {
        id: hoverZone
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.revealed ? Math.max(dockPill.width + 64, 240) : 640
        height: root.ctxOpen ? 232 : (root.revealed ? 122 : 12)

        HoverHandler {
            id: hoverZoneHandler
        }
    }

    // Right-click Quick Action Menu floating neatly above the clicked icon
    Rectangle {
        id: ctxMenu
        visible: root.ctxOpen
        x: Math.max(12, Math.min(root.width - width - 12, root.ctxCenterX - width / 2))
        anchors.bottom: dockPill.top
        anchors.bottomMargin: 10
        width: 176
        height: ctxCol.implicitHeight + 12
        radius: 14
        color: colors.alpha(colors.background, 0.94)
        border.width: 1
        border.color: colors.alpha(colors.primary, 0.36)
        opacity: root.ctxOpen ? 1 : 0
        scale: root.ctxOpen ? 1 : 0.94
        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

        HoverHandler {
            id: ctxMenuHandler
        }

        ColumnLayout {
            id: ctxCol
            anchors { fill: parent; margins: 6 }
            spacing: 2

            // App name header
            Text {
                Layout.fillWidth: true
                Layout.leftMargin: 8; Layout.rightMargin: 8; Layout.topMargin: 2; Layout.bottomMargin: 3
                text: root.ctxApp ? (root.ctxApp.name + "  ·  WS " + root.ctxApp.wsId) : ""
                color: colors.alpha(colors.outline, 0.85)
                font.family: colors.fontSans
                font.pixelSize: 10
                font.weight: Font.Bold
                elide: Text.ElideRight
            }

            Rectangle {
                Layout.fillWidth: true; height: 1
                color: colors.alpha(colors.outline, 0.16)
            }

            Repeater {
                model: [
                    { icon: "󰁔", label: "Pull to Workspace", danger: false, kind: "pull" },
                    { icon: "󰖯", label: "Toggle Float",      danger: false, kind: "float" },
                    { icon: "󰅖", label: "Close Window",      danger: true,  kind: "close" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    height: 30
                    radius: 9
                    color: cMa.containsMouse
                        ? colors.alpha(modelData.danger ? colors.error : colors.primary, 0.18)
                        : "transparent"
                    Behavior on color { ColorAnimation { duration: 110 } }

                    Row {
                        anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 8 }
                        spacing: 8
                        Text {
                            text: modelData.icon
                            color: modelData.danger ? colors.error : (cMa.containsMouse ? colors.primary : colors.foreground)
                            font.family: colors.fontSans
                            font.pixelSize: 13
                        }
                        Text {
                            text: modelData.label
                            color: modelData.danger ? colors.error : colors.foreground
                            font.family: colors.fontSans
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }
                    }

                    MouseArea {
                        id: cMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!root.ctxApp) return
                            if (modelData.kind === "pull") root.pullAppHere(root.ctxApp)
                            else if (modelData.kind === "float") root.toggleFloatApp(root.ctxApp)
                            else if (modelData.kind === "close") root.closeAppWindow(root.ctxApp)
                        }
                    }
                }
            }
        }
    }

    // Floating Matugen frosted-glass dock pill
    Rectangle {
        id: dockPill
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.revealed ? 14 : -96
        width: dockRow.implicitWidth + 28
        height: 68
        radius: 22
        color: colors.alpha(colors.background, 0.88)
        border.width: 1
        border.color: colors.alpha(colors.primary, 0.32)
        opacity: root.revealed ? 1.0 : 0.0

        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on anchors.bottomMargin { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 180 } }

        HoverHandler {
            id: dockPillHandler
        }

        RowLayout {
            id: dockRow
            anchors.centerIn: parent
            spacing: 8

            Repeater {
                model: root.openApps
                delegate: Item {
                    id: slot
                    required property var modelData
                    readonly property int winCount: modelData.windows ? modelData.windows.length : 1
                    readonly property bool isActive: !!modelData.isActive
                    implicitWidth: 50
                    implicitHeight: 56

                    // Hover tooltip (hidden when context menu is open)
                    Rectangle {
                        visible: slotMa.containsMouse && !root.ctxOpen
                        anchors.bottom: iconBox.top
                        anchors.bottomMargin: 10
                        anchors.horizontalCenter: parent.horizontalCenter
                        implicitWidth: tipTxt.implicitWidth + 16
                        implicitHeight: 26
                        radius: 9
                        color: colors.alpha(colors.background, 0.94)
                        border.width: 1
                        border.color: colors.alpha(colors.primary, 0.4)
                        Text {
                            id: tipTxt
                            anchors.centerIn: parent
                            text: modelData.name + (slot.winCount > 1 ? (" (" + slot.winCount + ")") : "")
                            color: colors.foreground
                            font.family: colors.fontSans
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                    }

                    Rectangle {
                        id: iconBox
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: slotMa.containsMouse ? -2 : 2
                        width: 44; height: 44; radius: 14
                        scale: slotMa.pressed ? 0.93 : (slotMa.containsMouse ? 1.15 : 1.0)
                        color: slot.isActive
                            ? colors.alpha(colors.primary, slotMa.containsMouse ? 0.30 : 0.20)
                            : (slotMa.containsMouse
                                ? colors.alpha(colors.primary, 0.22)
                                : colors.alpha(colors.surfaceVariant, 0.36))
                        border.width: slot.isActive ? 1.5 : 1
                        border.color: slot.isActive || slotMa.containsMouse
                            ? colors.primary
                            : colors.alpha(colors.outline, 0.28)
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        Behavior on anchors.topMargin { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 140 } }

                        Image {
                            id: appImg
                            anchors.fill: parent
                            anchors.margins: 6
                            visible: false
                            source: modelData.iconSource || ""
                            sourceSize.width: 64
                            sourceSize.height: 64
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true
                            asynchronous: true
                        }

                        // Unified monochrome (or full color when toggled in Quick Settings)
                        Desaturate {
                            id: monoImg
                            anchors.fill: appImg
                            source: appImg
                            visible: appImg.source !== "" && appImg.status === Image.Ready
                            desaturation: root.monochrome ? 1.0 : 0.0
                            Behavior on desaturation { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            opacity: slot.isActive || slotMa.containsMouse ? 1.0 : 0.86
                            Behavior on opacity { NumberAnimation { duration: 140 } }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !monoImg.visible
                            text: modelData.name ? modelData.name.charAt(0).toUpperCase() : "?"
                            color: slot.isActive || slotMa.containsMouse ? colors.primary : colors.foreground
                            font.family: colors.fontSans
                            font.pixelSize: 17
                            font.weight: Font.Bold
                        }

                        // Subtle workspace number badge (1-9) on top-right corner
                        Rectangle {
                            visible: modelData.wsId > 0
                            anchors { top: parent.top; right: parent.right; topMargin: -3; rightMargin: -3 }
                            width: 16; height: 16; radius: 8
                            color: slot.isActive ? colors.primary : colors.alpha(colors.background, 0.95)
                            border.width: 1
                            border.color: slot.isActive ? colors.background : colors.alpha(colors.outline, 0.45)
                            Text {
                                anchors.centerIn: parent
                                text: String(modelData.wsId)
                                color: slot.isActive ? colors.background : colors.foreground
                                font.family: colors.fontSans
                                font.pixelSize: 9
                                font.weight: Font.ExtraBold
                            }
                        }
                    }

                    // Active highlight bar OR multi-window dots underneath
                    Row {
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 3
                        Repeater {
                            model: Math.min(3, slot.winCount)
                            delegate: Rectangle {
                                width: (slot.winCount === 1 && (slot.isActive || slotMa.containsMouse)) ? 14 : (slot.isActive ? 7 : 5)
                                height: 4; radius: 2
                                color: slot.isActive ? colors.primary : colors.alpha(colors.outline, 0.75)
                                Behavior on width { NumberAnimation { duration: 140 } }
                            }
                        }
                    }

                    MouseArea {
                        id: slotMa
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: function(mouse) {
                            if (mouse.button === Qt.RightButton) {
                                if (root.ctxApp && root.ctxApp.key === modelData.key) {
                                    root.ctxApp = null
                                } else {
                                    var pt = slot.mapToItem(root.contentItem, slot.width / 2, 0)
                                    root.ctxCenterX = pt.x
                                    root.ctxApp = modelData
                                }
                            } else {
                                root.focusOrCycleApp(modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
