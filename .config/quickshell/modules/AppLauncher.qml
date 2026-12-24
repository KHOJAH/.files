import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.LocalStorage 2.0

// Universal Command Launcher — Raycast/Spotlight-style hub (SUPER + SPACE).
// Search apps, switch open windows, live math (= 450*1.15), system actions, and g/yt/gh web search.
PanelWindow {
    id: root
    property var colors
    property bool open: false
    property int selected: 0
    property var openWindows: []

    visible: root.open
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "qs-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    focusable: true

    IpcHandler { target: "launcher"; function toggle(): void { root.open = !root.open } }

    property bool allowHover: false
    Component.onCompleted: loadStores()
    onOpenChanged: {
        if (open) {
            search.text = ""
            selected = 0
            allowHover = false
            if (!windowsProc.running) windowsProc.running = true
            Qt.callLater(function() { search.forceActiveFocus() })
        }
    }

    Process {
        id: windowsProc
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    var raw = JSON.parse(text)
                    var out = []
                    for (var i = 0; i < raw.length; i++) {
                        var w = raw[i]
                        if (!w.mapped || !w.title) continue
                        out.push({
                            address: w.address,
                            title: w.title,
                            cls: w.class || "",
                            ws: (w.workspace && w.workspace.id) ? w.workspace.id : 1
                        })
                    }
                    root.openWindows = out
                } catch (e) { root.openWindows = [] }
            }
        }
    }

    readonly property var denylist: ["rofi","kvantum","qv4l2","qt5ct","qt6ct","v4l2 test","logseq","printer","assistant","ava","btop","htop","xterm","uxterm","kvantummanager"]
    property var usageMap: ({})
    property var favSet: ({})

    readonly property var allApps: DesktopEntries.applications.values.filter(e => {
        if (e.noDisplay) return false
        if (!e.icon) return false
        var lowName = (e.name || "").toLowerCase()
        var lowId = (e.id || "").toLowerCase()
        for (var i = 0; i < denylist.length; i++) if (lowName.includes(denylist[i]) || lowId.includes(denylist[i])) return false
        return true
    })

    readonly property string qsScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/quick-settings.py"
    readonly property string qsPath: Quickshell.env("HOME") + "/.config/quickshell"

    readonly property var systemActions: [
        { name: "App Volume Mixer",        sub: "Per-app & per-tab volume sliders",      icon: "󰺢", kw: "volume mixer audio app tab sound mute",       cmd: ["quickshell", "-p", qsPath, "ipc", "call", "mixer", "toggle"] },
        { name: "Quick Settings",          sub: "Audio, power, Game Mode, sizing & sync",  icon: "󰒓", kw: "settings audio volume power dock blur gaps",  cmd: ["quickshell", "-p", qsPath, "ipc", "call", "settings", "toggle"] },
        { name: "Control Center",          sub: "Music, weather, toggles & visualizer",    icon: "󰕮", kw: "control center wifi bluetooth dock",          cmd: ["quickshell", "-p", qsPath, "ipc", "call", "controlcenter", "toggle"] },
        { name: "Capture Bar",             sub: "Screenshot, OCR text, color picker, rec", icon: "󰩭", kw: "screenshot capture ocr record color picker",  cmd: ["quickshell", "-p", qsPath, "ipc", "call", "capture", "toggle"] },
        { name: "Toggle Game Mode",        sub: "Max 144Hz FPS — pause/restore glass",     icon: "󰊗", kw: "game mode fps performance blur animations",   cmd: ["python3", qsScript, "toggle-gamemode"] },
        { name: "Toggle Floating Dock",    sub: "Enable or disable bottom auto-hide dock", icon: "󰘔", kw: "dock bar bottom panel hide show",             cmd: ["quickshell", "-p", qsPath, "ipc", "call", "dock", "toggleEnabled"] },
        { name: "Toggle Top Bar",          sub: "Hide or show top status bar",             icon: "󰖲", kw: "top bar hide show fullscreen focus",          cmd: ["quickshell", "-p", qsPath, "ipc", "call", "bar", "toggle"] },
        { name: "Toggle Island Style",     sub: "Switch Dynamic Island ⇄ Trapezoid",       icon: "󰔎", kw: "island trapezoid bar style",                  cmd: ["quickshell", "-p", qsPath, "ipc", "call", "bar", "toggleIsland"] },
        { name: "Toggle Frosted Blur",     sub: "Turn Hyprland glass blur ON/OFF",         icon: "󰂵", kw: "blur glass transparency",                     cmd: ["python3", qsScript, "toggle-blur"] },
        { name: "Toggle Window Gaps",      sub: "Switch comfortable gaps ⇄ edge-to-edge",  icon: "󰕮", kw: "gaps spacing layout",                         cmd: ["python3", qsScript, "toggle-gaps"] },
        { name: "Toggle Night Light",      sub: "Warm eye-care color temperature",         icon: "󰖔", kw: "night light warm sunset blue filter",         cmd: ["sh", "-c", "$HOME/.local/bin/nightlight"] },
        { name: "Toggle Stay Awake",       sub: "Caffeine — prevent idle lock & sleep",    icon: "󰅶", kw: "caffeine awake idle sleep keep on",           cmd: ["python3", qsScript, "toggle-awake"] },
        { name: "Switch Keyboard EN / AR", sub: "Flip English ⇄ Arabic keyboard layout",   icon: "󰌌", kw: "keyboard language arabic english layout",     cmd: ["python3", qsScript, "switch-keymap"] },
        { name: "Theme & Wallpaper Picker",sub: "Switch Matugen live palette & theme",     icon: "󰏘", kw: "theme matugen colors wallpaper",              cmd: ["quickshell", "-p", qsPath, "ipc", "call", "theme", "toggle"] },
        { name: "Wallpaper Browser",       sub: "Browse Wallshelf wallpapers",             icon: "󰸉", kw: "wallshelf wallpaper background",              cmd: ["quickshell", "-p", qsPath, "ipc", "call", "wallshelf", "toggle"] },
        { name: "Clipboard History",       sub: "Browse & paste copied items",             icon: "󰅌", kw: "clipboard copy paste history",                cmd: ["quickshell", "-p", qsPath, "ipc", "call", "clipboard", "toggle"] },
        { name: "Keybinds Cheatsheet",     sub: "View & search all keyboard shortcuts",    icon: "󰌌", kw: "shortcuts keybinds help",                     cmd: ["quickshell", "-p", qsPath, "ipc", "call", "keybinds", "toggle"] },
        { name: "Clean Dead Caches",       sub: "Clear browser, npm, mise & yay caches",   icon: "󰃢", kw: "clean cache garbage disk space free",         cmd: ["python3", qsScript, "clean-caches"] },
        { name: "Sync Dotfiles to GitHub", sub: "Push latest config to KHOJAH/.files",     icon: "󰅟", kw: "sync dotfiles github push backup",            cmd: ["python3", qsScript, "sync-dotfiles"] },
        { name: "Run System Update",       sub: "Launch Omarchy full system updater",      icon: "󰏗", kw: "update upgrade omarchy packages",             cmd: ["omarchy-launch-floating-terminal-with-presentation", "omarchy update"] },
        { name: "Lock Screen",             sub: "Lock session with hyprlock",              icon: "󰌾", kw: "lock screen sleep",                           cmd: ["sh", "-c", "pidof hyprlock || hyprlock"] },
        { name: "Power Menu",              sub: "Lock, Suspend, Reboot, Shutdown",         icon: "󰐥", kw: "power reboot restart shutdown logout",        cmd: ["quickshell", "-p", qsPath, "ipc", "call", "power", "toggle"] }
    ]

    function db() { return LocalStorage.openDatabaseSync("qs_launcher", "1.0", "launcher", 100000) }
    function loadStores() {
        var d = db()
        d.transaction(function(tx) {
            tx.executeSql('CREATE TABLE IF NOT EXISTS usage(id TEXT PRIMARY KEY, count INTEGER)')
            tx.executeSql('CREATE TABLE IF NOT EXISTS favs(id TEXT PRIMARY KEY)')
            var r = tx.executeSql('SELECT * FROM usage'); var m = {}
            for (var i = 0; i < r.rows.length; i++) m[r.rows.item(i).id] = r.rows.item(i).count
            usageMap = m
            var f = tx.executeSql('SELECT * FROM favs'); var s2 = {}
            for (var j = 0; j < f.rows.length; j++) s2[f.rows.item(j).id] = true
            favSet = s2
        })
    }
    function bumpUsage(id) {
        var d = db()
        d.transaction(function(tx) { tx.executeSql('INSERT OR REPLACE INTO usage VALUES(?, COALESCE((SELECT count FROM usage WHERE id=?),0)+1)', [id, id]) })
        var m = JSON.parse(JSON.stringify(usageMap)); m[id] = (m[id] || 0) + 1; usageMap = m
    }

    function evalMath(raw) {
        var s = raw.trim()
        var explicit = s.startsWith("=")
        if (explicit) s = s.slice(1).trim()
        if (!s) return null
        // Auto-detect arithmetic even without leading '=' (must contain a digit and an operator)
        if (!explicit && !(/[0-9]/.test(s) && /[\+\-\*\/\^%]/.test(s))) return null
        // Allow only safe math characters & common Math functions
        var cleaned = s.replace(/\^/g, "**")
                       .replace(/\bsqrt\b/g, "Math.sqrt")
                       .replace(/\bpi\b/gi, "Math.PI")
                       .replace(/\babs\b/g, "Math.abs")
                       .replace(/\bround\b/g, "Math.round")
                       .replace(/\bpow\b/g, "Math.pow")
        if (!/^[0-9\s\+\-\*\/\(\)\.%MathsqrtPIabsroundpow,]+$/.test(cleaned)) return null
        try {
            var val = Function('"use strict"; return (' + cleaned + ')')()
            if (typeof val === "number" && isFinite(val)) {
                var formatted = Number.isInteger(val) ? String(val) : String(parseFloat(val.toFixed(6)))
                return { expr: s, result: formatted }
            }
        } catch (e) {}
        return null
    }

    readonly property var results: {
        var raw = search.text.trim()
        var q = raw.toLowerCase()
        var list = []

        // 1. Live calculator result
        if (raw.length > 0) {
            var calc = evalMath(raw)
            if (calc) {
                list.push({
                    kind: "calc",
                    badge: "CALC",
                    name: "= " + calc.result,
                    sub: calc.expr + "  ·  Press Enter to copy",
                    iconGlyph: "󰃬",
                    value: calc.result
                })
            }
        }

        // 2. Quick web / YouTube / GitHub search prefixes
        if (q.startsWith("g ") && raw.length > 2) {
            var gq = raw.slice(2).trim()
            list.push({ kind: "web", badge: "GOOGLE", name: "Search Google: " + gq, sub: "Opens in Brave Browser", iconGlyph: "󰊭", url: "https://www.google.com/search?q=" + encodeURIComponent(gq) })
        } else if (q.startsWith("yt ") && raw.length > 3) {
            var yq = raw.slice(3).trim()
            list.push({ kind: "web", badge: "YOUTUBE", name: "Search YouTube: " + yq, sub: "Opens in Brave Browser", iconGlyph: "󰗃", url: "https://www.youtube.com/results?search_query=" + encodeURIComponent(yq) })
        } else if (q.startsWith("gh ") && raw.length > 3) {
            var hq = raw.slice(3).trim()
            list.push({ kind: "web", badge: "GITHUB", name: "Search GitHub: " + hq, sub: "Opens in Brave Browser", iconGlyph: "󰊤", url: "https://github.com/search?q=" + encodeURIComponent(hq) })
        }

        // 3. Open windows (when searching)
        if (q.length >= 2) {
            for (var wi = 0; wi < root.openWindows.length; wi++) {
                var w = root.openWindows[wi]
                if ((w.title + " " + w.cls).toLowerCase().includes(q)) {
                    list.push({
                        kind: "window",
                        badge: "WS " + w.ws,
                        name: w.title,
                        sub: "Jump to open window (" + w.cls + ")",
                        iconGlyph: "󰖯",
                        address: w.address
                    })
                }
            }
        }

        // 4. Instant system actions (when searching)
        if (q.length >= 2) {
            for (var ai = 0; ai < root.systemActions.length; ai++) {
                var act = root.systemActions[ai]
                var hayA = (act.name + " " + act.sub + " " + act.kw).toLowerCase()
                if (hayA.includes(q)) {
                    list.push({
                        kind: "action",
                        badge: "ACTION",
                        name: act.name,
                        sub: act.sub,
                        iconGlyph: act.icon,
                        cmd: act.cmd
                    })
                }
            }
        }

        // 5. Desktop apps (existing smart frequency/favorite sorting)
        var apps = []
        if (q === "") {
            var copy = allApps.slice()
            copy.sort(function(a, b) {
                var fa = favSet[a.id] ? 1 : 0, fb = favSet[b.id] ? 1 : 0
                if (fa !== fb) return fb - fa
                var ca = usageMap[a.id] || 0, cb = usageMap[b.id] || 0
                if (ca !== cb) return cb - ca
                return a.name.localeCompare(b.name)
            })
            apps = copy.slice(0, 40)
        } else {
            var scored = []
            for (var i = 0; i < allApps.length; i++) {
                var e = allApps[i]
                var kw = ""
                try { kw = e.keywords ? e.keywords.join(" ") : "" } catch (e2) { kw = "" }
                var hay = (e.name + " " + (e.genericName || "") + " " + (e.comment || "") + " " + kw).toLowerCase()
                if (!hay.includes(q)) continue
                var score = 99
                if (e.name.toLowerCase().startsWith(q)) score = 0
                else if (e.name.toLowerCase().includes(q)) score = 1
                else if ((e.genericName || "").toLowerCase().includes(q)) score = 2
                else score = 3
                if (favSet[e.id]) score -= 10
                score -= Math.min(5, (usageMap[e.id] || 0) * 0.5)
                scored.push({ e: e, score: score })
            }
            scored.sort(function(a, b) {
                if (a.score !== b.score) return a.score - b.score
                var ca = usageMap[a.e.id] || 0, cb = usageMap[b.e.id] || 0
                if (ca !== cb) return cb - ca
                return a.e.name.localeCompare(b.e.name)
            })
            apps = scored.slice(0, 40).map(function(x) { return x.e })
        }

        for (var j = 0; j < apps.length; j++) {
            var ap = apps[j]
            list.push({
                kind: "app",
                badge: "",
                name: ap.name,
                sub: ap.genericName || ap.comment || ap.id,
                icon: ap.icon,
                entry: ap
            })
        }

        // Fallback quick web search if no app/action matched
        if (list.length === 0 && raw.length > 1) {
            list.push({
                kind: "web",
                badge: "GOOGLE",
                name: "Search Google for \"" + raw + "\"",
                sub: "Press Enter to open in Brave",
                iconGlyph: "󰊭",
                url: "https://www.google.com/search?q=" + encodeURIComponent(raw)
            })
        }

        return list
    }

    function execute(item) {
        if (!item) return
        root.open = false
        if (item.kind === "calc") {
            Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy && notify-send 'Calculator' \"Copied $1 to clipboard\"", "--", String(item.value)])
        } else if (item.kind === "window") {
            if (/^0x[0-9a-fA-F]+$/.test(String(item.address || "")))
                Quickshell.execDetached(["hyprctl", "eval", 'hl.dispatch(hl.dsp.focus({ window = "address:' + item.address + '" }))'])
        } else if (item.kind === "action") {
            Qt.callLater(function() { Quickshell.execDetached(item.cmd) })
        } else if (item.kind === "web") {
            Quickshell.execDetached(["omarchy-launch-browser", item.url])
        } else if (item.kind === "app" && item.entry) {
            var entry = item.entry
            bumpUsage(entry.id)
            Qt.callLater(function() {
                if (entry.runInTerminal && entry.command && entry.command.length > 0)
                    Quickshell.execDetached(["uwsm-app", "--", "ghostty", "-e"].concat(entry.command))
                else
                    entry.execute()
            })
        }
    }

    // Dim backdrop
    Rectangle {
        anchors.fill: parent
        color: colors.alpha(colors.background, root.open ? 0.45 : 0)
        Behavior on color { ColorAnimation { duration: 180 } }
        MouseArea { anchors.fill: parent; onClicked: root.open = false }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 620
        height: Math.min(600, col.implicitHeight + 28)
        radius: 20
        color: colors.alpha(colors.background, 0.86)
        border.width: 1
        border.color: colors.alpha(colors.primary, 0.24)
        opacity: root.open ? 1 : 0
        scale: root.open ? 1 : 0.96
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Keys.onEscapePressed: root.open = false
        focus: root.open

        ColumnLayout {
            id: col
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
            spacing: 10

            // Search bar
            Rectangle {
                Layout.fillWidth: true
                height: 50
                radius: 14
                color: colors.alpha(colors.surface, 0.65)
                border.width: 1
                border.color: search.activeFocus ? colors.alpha(colors.primary, 0.55) : colors.alpha(colors.outline, 0.18)
                Behavior on border.color { ColorAnimation { duration: 150 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 10

                    Text {
                        text: ""
                        color: colors.primary
                        font.family: colors.fontSans
                        font.pixelSize: 16
                    }

                    TextField {
                        id: search
                        Layout.fillWidth: true
                        placeholderText: "Apps, windows, commands, =math, g/yt/gh…"
                        placeholderTextColor: colors.alpha(colors.outline, 0.6)
                        color: colors.foreground
                        font.family: colors.fontSans
                        font.pixelSize: 15
                        background: null
                        selectByMouse: true
                        Keys.onPressed: function(event) {
                            if (event.key === Qt.Key_Down) {
                                root.selected = Math.min(root.selected + 1, root.results.length - 1)
                                resultList.positionViewAtIndex(root.selected, ListView.Contain)
                                event.accepted = true
                            } else if (event.key === Qt.Key_Up) {
                                root.selected = Math.max(root.selected - 1, 0)
                                resultList.positionViewAtIndex(root.selected, ListView.Contain)
                                event.accepted = true
                            } else if (event.key === Qt.Key_Escape) {
                                root.open = false
                                event.accepted = true
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                var idx = root.selected >= 0 ? root.selected : 0
                                if (root.results[idx]) root.execute(root.results[idx])
                                event.accepted = true
                            }
                        }
                        onTextChanged: root.selected = 0
                    }

                    Text {
                        visible: search.text !== ""
                        text: "󰅖"
                        color: clearMouse.containsMouse ? colors.foreground : colors.alpha(colors.outline, 0.7)
                        font.family: colors.fontSans
                        font.pixelSize: 15
                        MouseArea { id: clearMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: search.text = "" }
                    }
                }
            }

            // Results list
            ListView {
                id: resultList
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(7 * 60 - 4, root.results.length * 60 - 4)
                visible: root.results.length > 0
                clip: true
                model: root.results
                currentIndex: root.selected
                onCurrentIndexChanged: root.selected = currentIndex
                spacing: 4
                interactive: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Item {
                    required property var modelData
                    required property int index
                    width: resultList.width
                    height: 56

                    Rectangle {
                        anchors.fill: parent
                        anchors.leftMargin: 2
                        anchors.rightMargin: 2
                        radius: 12
                        color: index === root.selected
                            ? colors.alpha(modelData.kind === "calc" ? colors.secondary : colors.primary, 0.22)
                            : (ma.containsMouse ? colors.alpha(colors.surfaceVariant, 0.28) : "transparent")
                        border.width: index === root.selected ? 1 : 0
                        border.color: colors.alpha(modelData.kind === "calc" ? colors.secondary : colors.primary, 0.5)
                        Behavior on color { ColorAnimation { duration: 110 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 12

                            Rectangle {
                                Layout.preferredWidth: 38
                                Layout.preferredHeight: 38
                                radius: 10
                                color: colors.alpha(modelData.kind === "calc" ? colors.secondary : colors.primary, 0.14)
                                border.width: 1
                                border.color: colors.alpha(modelData.kind === "calc" ? colors.secondary : colors.primary, 0.22)

                                Image {
                                    id: appIcon
                                    anchors.fill: parent
                                    anchors.margins: 5
                                    visible: modelData.kind === "app" && status === Image.Ready
                                    source: {
                                        if (modelData.kind !== "app" || !modelData.icon) return ""
                                        var ic = modelData.icon
                                        if (ic === "org.gnome.Nautilus") ic = "system-file-manager"
                                        if (ic === "org.gnome.DiskUtility") ic = "drive-harddisk"
                                        if (ic.startsWith("/") || ic.startsWith("file://")) return ic.startsWith("file://") ? ic : "file://" + ic
                                        return Quickshell.iconPath(ic)
                                    }
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: modelData.kind !== "app" || appIcon.status !== Image.Ready
                                    text: modelData.iconGlyph || (modelData.name ? modelData.name.charAt(0).toUpperCase() : "?")
                                    color: modelData.kind === "calc" ? colors.secondary : colors.primary
                                    font.family: colors.fontSans
                                    font.pixelSize: modelData.iconGlyph ? 18 : 15
                                    font.weight: Font.Bold
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: modelData.name
                                    color: modelData.kind === "calc" ? colors.secondary : colors.foreground
                                    font.family: colors.fontSans
                                    font.pixelSize: modelData.kind === "calc" ? 16 : 14
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: modelData.sub || ""
                                    color: colors.alpha(colors.outline, 0.78)
                                    font.family: colors.fontSans
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            Rectangle {
                                visible: modelData.badge && modelData.badge !== ""
                                implicitWidth: badgeTxt.implicitWidth + 14
                                implicitHeight: 24
                                radius: 8
                                color: colors.alpha(modelData.kind === "calc" ? colors.secondary : colors.primary, 0.18)
                                border.width: 1
                                border.color: colors.alpha(modelData.kind === "calc" ? colors.secondary : colors.primary, 0.35)
                                Text {
                                    id: badgeTxt
                                    anchors.centerIn: parent
                                    text: modelData.badge || ""
                                    color: modelData.kind === "calc" ? colors.secondary : colors.primary
                                    font.family: colors.fontSans
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                }
                            }
                        }

                        MouseArea {
                            id: ma
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: if (root.allowHover) root.selected = index
                            onPositionChanged: if (!root.allowHover) root.allowHover = true
                            onClicked: root.execute(modelData)
                        }
                    }
                }
            }

            // Footer hint
            Text {
                text: "=math  •  g/yt/gh search  •  ↑↓ navigate  •  ↵ run  •  esc close"
                color: colors.alpha(colors.outline, 0.55)
                font.family: colors.fontSans
                font.pixelSize: 11
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 2
            }
        }
    }
}
