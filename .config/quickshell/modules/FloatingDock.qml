import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects

// FloatingDock — Auto-hide Matugen frosted-glass dock for currently open apps only.
// Starts completely empty (no pinned apps, no OS buttons).
// Resolves icons from Omarchy's active icon theme (~/.local/state/omarchy/current/icons/)
// first for a unified look across all apps, falling back to system icons.
PanelWindow {
    id: root
    property var colors
    property bool dockEnabled: true
    property bool revealed: false
    property var openApps: []
    property var themedIcons: ({})

    readonly property bool isPointerInside: hoverZoneHandler.hovered || dockPillHandler.hovered
    readonly property bool hasApps: root.openApps.length > 0

    anchors { bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: root.dockEnabled && root.hasApps
    implicitHeight: root.revealed ? 124 : 12
    WlrLayershell.namespace: "qs-dock"
    WlrLayershell.layer: WlrLayer.Overlay
    mask: Region { item: hoverZone }

    IpcHandler {
        target: "dock"
        function toggleEnabled(): void { root.setDockEnabled(!root.dockEnabled) }
        function setEnabled(v: bool): void { root.setDockEnabled(v) }
        function isEnabled(): bool { return root.dockEnabled }
        function setRevealed(v: bool): void { if (v) root.showDock(); else root.revealed = false }
    }

    function setDockEnabled(v) {
        root.dockEnabled = v
        if (!v) root.revealed = false
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.local/state/khojah && echo " + (v ? "1" : "0") + " > ~/.local/state/khojah/dock-enabled"])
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

    // Index Omarchy's active icon theme (~/.local/state/omarchy/current/icons/)
    // so every app uses the unified icon theme (Papercraft / Arcade / Original / custom).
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
                    // Prefer .svg over raster if both exist
                    if (!map[base] || fname.toLowerCase().endsWith(".svg")) {
                        map[base] = full
                    }
                }
                root.themedIcons = map
                if (!clientsProc.running) clientsProc.running = true
            }
        }
    }

    // Event-driven window open/close watcher via Hyprland socket2 (0% idle CPU)
    Process {
        id: windowEventProc
        running: true
        command: ["socat", "-U", "-", "UNIX-CONNECT:" + Quickshell.env("XDG_RUNTIME_DIR") + "/hypr/" + Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") + "/.socket2.sock"]
        stdout: SplitParser {
            onRead: function(line) {
                if (line.indexOf("openwindow>>") === 0 || line.indexOf("closewindow>>") === 0 || line.indexOf("activewindow>>") === 0) {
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
            // Strip path & extension if candidate is a file path
            var slash = c.lastIndexOf("/")
            if (slash !== -1) c = c.slice(slash + 1)
            c = c.replace(/\.(svg|png|webp|jpg|ico)$/i, "")
            if (map[c]) return map[c]
            if (map["omarchy-" + c]) return map["omarchy-" + c]
            // Try last segment of reverse-DNS id (e.g. com.mitchellh.ghostty -> ghostty)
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
        // 1. Unified Omarchy icon theme first
        var themed = findThemedIcon(candidates)
        if (themed) return themed
        // 2. Direct file path or system icon theme fallback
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

        // 1. Exact match on startupClass or desktop id
        for (var n = 0; n < needles.length; n++) {
            var needle = needles[n]
            for (var i = 0; i < entries.length; i++) {
                var e = entries[i]
                var sc = (e.startupClass || "").toLowerCase()
                var eid = (e.id || "").toLowerCase()
                if ((sc && sc === needle) || (eid && eid === needle)) return e
            }
        }

        // 2. Partial match on id, startupClass, or name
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

        // 3. Quickshell's built-in heuristic lookup fallback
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
                    var seen = {}
                    var apps = []
                    for (var i = 0; i < list.length; i++) {
                        var w = list[i]
                        if (!w.mapped) continue
                        var cls = w.class || w.initialClass || ""
                        if (!cls) continue
                        var low = cls.toLowerCase()
                        if (seen[low]) continue
                        seen[low] = true

                        var entry = root.findDesktopEntry(cls, w.initialClass || "")
                        var displayName = (entry && entry.name) ? entry.name : (cls.split(".").pop() || w.title || cls)
                        var iconName = (entry && entry.icon) ? entry.icon : low
                        var candidates = [iconName, cls, w.initialClass || "", entry ? entry.id : "", displayName]
                        var iconSource = root.resolveIcon(iconName, candidates)

                        apps.push({
                            name: displayName,
                            iconSource: iconSource,
                            address: w.address,
                            wsId: (w.workspace && w.workspace.id) ? w.workspace.id : 0
                        })
                    }
                    // Sort by workspace id so dock order mirrors the top bar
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
            if (!root.isPointerInside) root.revealed = false
        }
    }

    function showDock() {
        hideTimer.stop()
        if (!root.revealed) {
            root.revealed = true
            if (!themeIconsProc.running) themeIconsProc.running = true
        }
    }

    function focusApp(item) {
        hideTimer.stop()
        root.revealed = false
        if (item.address && /^0x[0-9a-fA-F]+$/.test(item.address)) {
            Quickshell.execDetached(["hyprctl", "eval", 'hl.dispatch(hl.dsp.focus({ window = "address:' + item.address + '" }))'])
        }
    }

    // Masked hover zone: thin bottom-center sensor when hidden; generous area around dock when revealed
    Item {
        id: hoverZone
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.revealed ? (dockPill.width + 64) : 640
        height: root.revealed ? 122 : 12

        HoverHandler {
            id: hoverZoneHandler
        }
    }

    // Floating Matugen frosted-glass dock pill
    Rectangle {
        id: dockPill
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.revealed ? 14 : -96
        width: dockRow.implicitWidth + 28
        height: 66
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
                    implicitWidth: 50
                    implicitHeight: 54

                    Rectangle {
                        visible: slotMa.containsMouse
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
                            text: modelData.name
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
                        anchors.topMargin: slotMa.containsMouse ? -1 : 2
                        width: 44; height: 44; radius: 14
                        scale: slotMa.containsMouse ? 1.15 : 1.0
                        color: slotMa.containsMouse
                            ? colors.alpha(colors.primary, 0.25)
                            : colors.alpha(colors.surfaceVariant, 0.38)
                        border.width: 1
                        border.color: slotMa.containsMouse
                            ? colors.primary
                            : colors.alpha(colors.primary, 0.38)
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

                        // Unified monochrome look across all app icons while keeping full logo detail
                        Desaturate {
                            id: monoImg
                            anchors.fill: appImg
                            source: appImg
                            visible: appImg.source !== "" && appImg.status === Image.Ready
                            desaturation: 1.0
                            opacity: slotMa.containsMouse ? 1.0 : 0.86
                            Behavior on opacity { NumberAnimation { duration: 140 } }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !monoImg.visible
                            text: modelData.name ? modelData.name.charAt(0).toUpperCase() : "?"
                            color: slotMa.containsMouse ? colors.primary : colors.foreground
                            font.family: colors.fontSans
                            font.pixelSize: 17
                            font.weight: Font.Bold
                        }
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: slotMa.containsMouse ? 14 : 6
                        height: 4; radius: 2
                        color: colors.primary
                        Behavior on width { NumberAnimation { duration: 140 } }
                    }

                    MouseArea {
                        id: slotMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.focusApp(modelData)
                    }
                }
            }
        }
    }
}
