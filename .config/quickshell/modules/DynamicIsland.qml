import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Qt5Compat.GraphicalEffects

// DynamicIsland — Ultimate 144Hz Spring-Physics Mac-Notch Dynamic Island.
//
// Persistent Live Activities (always visible in the compact notch when active):
//   - Voxtype voice dictation: live animated waveform ("Listening...") / spinner ("Transcribing...")
//   - Screen recording: blinking red ● REC mm:ss (click to stop)
//   - Built-in Pomodoro / Focus timer: live countdown right in the notch
//   - Active Media: rounded thumbnail + full song title (auto-marquee if > 250px) + real Cava 4-bar equalizer
//
// Smart Pop-Up Triggers (sole OSD surface — no double pop-ups):
//   - Volume / Mute (live animated fill bar) · Mic Mute / Unmute
//   - Keyboard layout (EN <-> AR) · Bluetooth Connect / Disconnect + live battery badge
//   - Wi-Fi Connected / Disconnected · Incoming Notifications (click -> Notification Center)
//   - System toggles (Power Profile, DND, Stay Awake, Night Light) · Focus Timer completion alert
//
// Expanded Notch (hover anytime — Media & Focus Timer):
//   - Media: 1:1 square album cover (128x128), multi-player ‹ › switcher, full title/artist,
//            drag-to-seek scrubber, tactile transport, and Bluetooth headset battery badge
//   - Timer: 1-click Focus Timer / Pomodoro (5m / 15m / 25m / 45m, pause/reset)
PanelWindow {
    id: root

    property var colors
    property bool barVisible: true
    property var ntfy: null
    property var clockWin: null

    // ── Multi-Player Media State (MPRIS) ─────────────────────────────────────
    readonly property var allPlayers: Mpris.players.values
    property int selectedPlayerIdx: -1   // -1 = auto-follow active playing player
    readonly property var player: {
        var list = root.allPlayers
        if (!list || list.length === 0) return null
        if (root.selectedPlayerIdx >= 0 && root.selectedPlayerIdx < list.length) {
            return list[root.selectedPlayerIdx]
        }
        for (var i = 0; i < list.length; i++) {
            if (list[i].isPlaying) return list[i]
        }
        return list[0]
    }
    readonly property int currentPlayerIndex: {
        var list = root.allPlayers
        if (!list || !root.player) return 0
        for (var i = 0; i < list.length; i++) {
            if (list[i] === root.player) return i
        }
        return 0
    }
    readonly property bool hasPlayer: player !== null
    readonly property bool isPlaying: hasPlayer && player.playbackState === MprisPlaybackState.Playing
    readonly property string artUrl: hasPlayer ? hiResArt(player.trackArtUrl) : ""
    readonly property string trackTitle: hasPlayer ? (player.trackTitle || "Unknown") : ""
    readonly property string playerIdentity: hasPlayer ? (player.identity || "Media") : ""
    readonly property real position: hasPlayer ? (player.position || 0) : 0
    readonly property real length: hasPlayer ? (player.length || 0) : 0
    property bool scrubbing: false
    property real scrubRatio: 0
    readonly property real displayProgress: scrubbing ? scrubRatio : (length > 0 ? Math.min(1, position / length) : 0)

    function cyclePlayer(delta) {
        var list = root.allPlayers
        if (!list || list.length <= 1) return
        var cur = root.currentPlayerIndex
        root.selectedPlayerIdx = (cur + delta + list.length) % list.length
    }

    onAllPlayersChanged: {
        if (root.selectedPlayerIdx >= root.allPlayers.length) {
            root.selectedPlayerIdx = -1
        }
    }

    // ── Real Audio-Reactive 4-Bar Equalizer via Cava (0% CPU when not playing) ──
    property bool cavaEnabled: true
    property var eqLevels: [0.12, 0.18, 0.15, 0.12]
    Process {
        id: cavaPrefLoader
        running: true
        command: ["sh", "-c", "cat ~/.local/state/khojah/island-cava 2>/dev/null || echo 1"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.cavaEnabled = (text.trim() !== "0")
        }
    }
    function setCavaPref(v) {
        root.cavaEnabled = !!v
        Quickshell.execDetached(["sh", "-c", "mkdir -p ~/.local/state/khojah && echo " + (v ? "1" : "0") + " > ~/.local/state/khojah/island-cava"])
    }
    Process {
        id: cavaProc
        running: root.cavaEnabled && root.isPlaying && !root.expanded && !root.voxActive && !root.showingOsd && !root.taskActive && root.barVisible
        command: ["cava", "-p", Quickshell.env("HOME") + "/.config/quickshell/scripts/cava-island.conf"]
        stdout: SplitParser {
            onRead: function(line) {
                var parts = line.trim().split(";")
                if (parts.length < 4) return
                var next = [
                    Math.max(0.08, Math.min(1.0, (parseInt(parts[0], 10) || 0) / 100.0)),
                    Math.max(0.08, Math.min(1.0, (parseInt(parts[1], 10) || 0) / 100.0)),
                    Math.max(0.08, Math.min(1.0, (parseInt(parts[2], 10) || 0) / 100.0)),
                    Math.max(0.08, Math.min(1.0, (parseInt(parts[3], 10) || 0) / 100.0))
                ]
                root.eqLevels = next
            }
        }
    }

    // ── Clock ────────────────────────────────────────────────────────────────
    SystemClock {
        id: sysClock
        precision: SystemClock.Seconds
    }
    readonly property string clockText: sysClock.hours.toString().padStart(2, "0") + ":" + sysClock.minutes.toString().padStart(2, "0")

    // ── Live Activity States (from island-events.py) ─────────────────────────
    property string voxState: "idle"
    readonly property bool voxActive: voxState === "recording" || voxState === "streaming" || voxState === "transcribing"
    property int voxSeconds: 0

    property bool screenRecording: false
    property int recSeconds: 0
    property bool micMuted: false

    // Connected Bluetooth headset/device summary
    property string btName: ""
    property int btBattery: -1
    property string btIcon: "audio-headset"

    // Built-in Focus Timer / Pomodoro
    property int timerTotalSecs: 25 * 60
    property int timerRemaining: 0
    property bool timerRunning: false
    readonly property bool timerActive: timerRemaining > 0

    // Live CLI Task / Progress Activity (driven by `island run` / `island progress`)
    property bool taskActive: false
    property string taskLabel: ""
    property int taskPct: -1          // -1 = indeterminate spinner + elapsed; 0..100 = progress bar
    property int taskSeconds: 0
    readonly property bool showingTask: taskActive && !root.expanded && !root.voxActive && !root.showingOsd

    // ── Expanded State & Active Tab ("music" | "timer") ──────────────────────
    property string activeTab: "music"
    property bool expanded: false
    readonly property bool isHovered: shellHover.hovered

    onIsHoveredChanged: {
        if (isHovered && !root.voxActive) {
            collapseTimer.stop()
            expandTimer.restart()
        } else if (!isHovered && !root.scrubbing) {
            expandTimer.stop()
            if (root.expanded) collapseTimer.restart()
        }
    }
    onHasPlayerChanged: {
        if (!hasPlayer && root.activeTab === "music") root.activeTab = "timer"
    }

    function openExpanded() {
        if (!root.expanded) {
            root.activeTab = root.hasPlayer ? "music" : "timer"
        }
        root.expanded = true
    }

    Timer {
        id: expandTimer
        interval: 100
        onTriggered: if (root.isHovered && !root.voxActive) root.openExpanded()
    }
    Timer {
        id: collapseTimer
        interval: 290
        onTriggered: if (!root.isHovered && !root.scrubbing) root.expanded = false
    }

    // 1s tick for screen recording elapsed, focus timer countdown, voice dictation, and live CLI tasks
    Timer {
        interval: 1000
        running: root.screenRecording || root.timerRunning || root.taskActive || (root.voxState === "recording" || root.voxState === "streaming")
        repeat: true
        onTriggered: {
            if (root.screenRecording) root.recSeconds++
            if (root.voxState === "recording" || root.voxState === "streaming") root.voxSeconds++
            if (root.taskActive && root.taskPct < 0) root.taskSeconds++
            if (root.timerRunning) {
                if (root.timerRemaining > 1) {
                    root.timerRemaining--
                } else {
                    root.timerRemaining = 0
                    root.timerRunning = false
                    root.triggerOsd("timerDone", "󰔟", "Focus Timer Finished!", 0, false, 4500)
                    Quickshell.execDetached(["notify-send", "-u", "normal", "Focus Timer", "Time is up!"])
                }
            }
        }
    }
    onScreenRecordingChanged: if (!screenRecording) recSeconds = 0
    onVoxStateChanged: if (voxState === "idle") voxSeconds = 0

    // Media progress ticker (only while Music tab is expanded)
    Timer {
        interval: 500
        running: root.expanded && root.activeTab === "music" && root.hasPlayer && !root.scrubbing
        repeat: true
        triggeredOnStart: true
        onTriggered: root.positionChanged()
    }

    // ── Transient Pop-Up OSD State ───────────────────────────────────────────
    property string osdKind: ""
    property string osdIcon: ""
    property string osdLabel: ""
    property string osdBadge: ""
    property real osdValue: 0
    property bool osdAlert: false
    readonly property bool showingOsd: osdKind !== "" && !root.expanded && !root.voxActive

    Timer {
        id: osdHideTimer
        interval: 1600
        onTriggered: root.osdKind = ""
    }

    function triggerOsd(kind, icon, label, val, alert, durationMs, badge) {
        root.osdKind = kind
        root.osdIcon = icon
        root.osdLabel = label
        root.osdValue = val || 0
        root.osdAlert = !!alert
        root.osdBadge = badge || ""
        osdHideTimer.interval = durationMs || 1700
        osdHideTimer.restart()
    }

    // ── Single Unified Event-Driven Watcher (scripts/island-events.py) ───────
    Process {
        id: eventsDaemon
        running: true
        command: ["python3", "-u", Quickshell.env("HOME") + "/.config/quickshell/scripts/island-events.py"]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var ev = JSON.parse(line)
                    if (ev.type === "voxtype") {
                        root.voxState = ev.state || "idle"
                        if (root.voxActive) root.expanded = false
                    } else if (ev.type === "volume") {
                        if (!ev.init) {
                            var ic = ev.muted ? "󰝟" : (ev.pct >= 60 ? "󰕾" : (ev.pct > 0 ? "󰖀" : "󰕿"))
                            root.triggerOsd("volume", ic, ev.muted ? "Muted" : (ev.pct + "%"), Math.min(1, ev.pct / 100.0), ev.muted, 1500)
                        }
                    } else if (ev.type === "mic") {
                        root.micMuted = !!ev.muted
                        if (!ev.init) {
                            root.triggerOsd("mic", ev.muted ? "󰍭" : "󰍬", ev.muted ? "Microphone Muted" : "Microphone Live", 0, ev.muted, 1600)
                        }
                    } else if (ev.type === "keymap") {
                        root.triggerOsd("keymap", "󰌌", ev.lang === "AR" ? "العربية · AR" : "English · EN", 0, false, 1500)
                    } else if (ev.type === "bt") {
                        var btIc = (ev.icon && ev.icon.indexOf("audio") !== -1) ? "󰋋" : "󰂯"
                        if (ev.connected) {
                            root.btName = ev.name || ""
                            root.btBattery = (ev.battery !== undefined && ev.battery >= 0) ? ev.battery : -1
                            root.btIcon = ev.icon || "audio-headset"
                            if (!ev.init) {
                                var badge = root.btBattery >= 0 ? (root.btBattery + "%") : ""
                                root.triggerOsd("bt", btIc, (ev.name || "Bluetooth") + " Connected", 0, false, 2600, badge)
                            }
                        } else {
                            if (root.btName === ev.name) {
                                root.btName = ""
                                root.btBattery = -1
                            }
                            if (!ev.init) {
                                root.triggerOsd("bt", "󰂲", (ev.name || "Bluetooth") + " Disconnected", 0, true, 2200)
                            }
                        }
                    } else if (ev.type === "recording") {
                        root.screenRecording = !!ev.active
                        if (ev.active) root.recSeconds = 0
                    } else if (ev.type === "power") {
                        if (!ev.init) {
                            var p = ev.profile || "performance"
                            var pIcon = p === "performance" ? "󰓅" : (p === "power-saver" ? "󰌪" : "󰾅")
                            var pLabel = p === "performance" ? "Performance Mode" : (p === "power-saver" ? "Power Saver" : "Balanced Mode")
                            root.triggerOsd("power", pIcon, pLabel, 0, false, 1700)
                        }
                    } else if (ev.type === "toggle") {
                        if (ev.kind === "nightlight") {
                            if (!ev.init) root.triggerOsd("toggle", "󰖔", ev.active ? "Night Light ON" : "Night Light OFF", 0, false, 1600)
                        } else if (ev.kind === "awake") {
                            if (!ev.init) root.triggerOsd("toggle", "󰅶", ev.active ? "Stay Awake ON" : "Stay Awake OFF", 0, false, 1600)
                        }
                    }
                } catch (e) {}
            }
        }
    }

    // ── Wi-Fi Connect / Disconnect Watcher (native Quickshell.Networking) ────
    property string _lastWifiSsid: "__init__"
    readonly property var wifiDev: {
        var devs = Networking.devices ? Networking.devices.values : []
        for (var i = 0; i < devs.length; i++) {
            if (devs[i].type === DeviceType.Wifi) return devs[i]
        }
        return null
    }
    readonly property string currentWifiSsid: {
        if (!wifiDev || !wifiDev.networks) return ""
        var nets = wifiDev.networks.values
        for (var i = 0; i < nets.length; i++) {
            if (nets[i].connected) return nets[i].name || "Wi-Fi"
        }
        return ""
    }
    onCurrentWifiSsidChanged: {
        if (_lastWifiSsid === "__init__") {
            _lastWifiSsid = currentWifiSsid
            return
        }
        if (currentWifiSsid !== _lastWifiSsid) {
            if (currentWifiSsid !== "") {
                root.triggerOsd("wifi", "󰤨", "Wi-Fi · " + currentWifiSsid, 0, false, 2400)
            } else {
                root.triggerOsd("wifi", "󰤭", "Wi-Fi Disconnected", 0, true, 2400)
            }
            _lastWifiSsid = currentWifiSsid
        }
    }

    // ── Notifications & DND Watcher (from NotificationCenter) ────────────────
    property int lastNotifCount: -1
    property bool ntfyReady: false
    Timer {
        interval: 1500
        running: true
        onTriggered: {
            root.ntfyReady = true
            root.lastNotifCount = root.ntfy ? root.ntfy.historyCount : 0
            if (root._lastWifiSsid === "__init__") root._lastWifiSsid = root.currentWifiSsid
        }
    }
    Connections {
        target: root.ntfy
        function onHistoryCountChanged() {
            if (!root.ntfy || !root.ntfyReady) return
            var c = root.ntfy.historyCount
            if (c > root.lastNotifCount && root.lastNotifCount >= 0 && !root.ntfy.dnd && root.ntfy.archive.length > 0) {
                var item = root.ntfy.archive[0]
                var title = item.summary || item.appName || "Notification"
                var prefix = item.appName && item.summary && item.appName !== item.summary ? (item.appName + " · ") : ""
                root.triggerOsd("notif", item.urgent ? "󰀨" : "󰂚", prefix + title, 0, !!item.urgent, 2800)
            }
            root.lastNotifCount = c
        }
        function onDndChanged() {
            if (!root.ntfy || !root.ntfyReady) return
            root.triggerOsd("toggle", root.ntfy.dnd ? "󰂛" : "󰂚", root.ntfy.dnd ? "Do Not Disturb ON" : "Do Not Disturb OFF", 0, root.ntfy.dnd, 1600)
        }
    }

    // ── Helpers & IPC ────────────────────────────────────────────────────────
    function hiResArt(u) {
        var s = String(u || "")
        if (s.indexOf("googleusercontent.com") === -1) return s
        return s.replace(/([=&])w\d+-h\d+([-_a-z0-9]*)/gi, "$1w640-h640")
    }

    function fmtTime(sec) {
        var s = Math.max(0, Math.floor(sec || 0))
        var m = Math.floor(s / 60)
        var r = s % 60
        return m + ":" + (r < 10 ? "0" + r : r)
    }

    function startFocusTimer(minutes) {
        root.timerTotalSecs = minutes * 60
        root.timerRemaining = minutes * 60
        root.timerRunning = true
    }

    IpcHandler {
        target: "island"
        function toggleExpand(): void {
            if (root.expanded) root.expanded = false
            else root.openExpanded()
        }
        function openTab(tabName: string): void {
            root.activeTab = (tabName === "music" && root.hasPlayer) ? "music" : "timer"
            root.expanded = true
        }
        function startTimer(minutes: int): void {
            root.startFocusTimer(minutes > 0 ? minutes : 25)
        }
        function notify(icon: string, text: string): void {
            root.triggerOsd("custom", icon || "󰂚", text, 0, false, 2200)
        }
        function taskStart(label: string): void {
            root.taskLabel = label || "Running…"
            root.taskPct = -1
            root.taskSeconds = 0
            root.taskActive = true
        }
        function taskProgress(label: string, pct: int): void {
            root.taskLabel = label || "Working…"
            root.taskPct = Math.max(0, Math.min(100, pct))
            root.taskActive = true
        }
        function taskDone(label: string, ok: bool): void {
            root.taskActive = false
            root.taskPct = -1
            root.taskSeconds = 0
            root.triggerOsd("taskDone", ok ? "󰄬" : "󰅙", label || (ok ? "Done" : "Failed"), 0, !ok, 2800)
        }
        function taskClear(): void {
            root.taskActive = false
            root.taskPct = -1
            root.taskSeconds = 0
        }
        function setCava(v: bool): void { root.setCavaPref(v) }
        function toggleCava(): void { root.setCavaPref(!root.cavaEnabled) }
        function isCavaEnabled(): bool { return root.cavaEnabled }
    }

    anchors { top: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: root.barVisible
    implicitHeight: 260
    WlrLayershell.namespace: "qs-nowplaying"
    WlrLayershell.layer: WlrLayer.Overlay
    mask: Region { item: islandShell }

    // ── Spring Target Geometry ───────────────────────────────────────────────
    readonly property real expandedHeight: root.activeTab === "music"
        ? Math.max(182, musicTab.implicitHeight + 52)
        : 158

    readonly property real targetWidth: root.expanded
        ? 452
        : (root.voxActive
            ? Math.max(210, voxRow.implicitWidth + 36)
            : (root.showingOsd
                ? Math.min(460, Math.max(220, osdRow.implicitWidth + 36))
                : (root.showingTask
                    ? Math.min(480, Math.max(230, taskRow.implicitWidth + 36))
                    : Math.min(540, Math.max(132, compactRow.implicitWidth + 30)))))

    readonly property real targetHeight: root.expanded ? expandedHeight : 34
    readonly property real notchEarSize: 10

    // Concave Mac-notch outer ears fusing the island flush to y=0
    Shape {
        anchors.top: parent.top
        anchors.right: islandShell.left
        width: root.notchEarSize
        height: root.notchEarSize
        antialiasing: true
        ShapePath {
            fillColor: bg.color
            strokeColor: "transparent"
            strokeWidth: 0
            startX: 0; startY: 0
            PathLine { x: root.notchEarSize; y: 0 }
            PathLine { x: root.notchEarSize; y: root.notchEarSize }
            PathQuad { controlX: root.notchEarSize; controlY: 0; x: 0; y: 0 }
        }
    }
    Shape {
        anchors.top: parent.top
        anchors.left: islandShell.right
        width: root.notchEarSize
        height: root.notchEarSize
        antialiasing: true
        ShapePath {
            fillColor: bg.color
            strokeColor: "transparent"
            strokeWidth: 0
            startX: 0; startY: 0
            PathLine { x: root.notchEarSize; y: 0 }
            PathQuad { controlX: 0; controlY: 0; x: 0; y: root.notchEarSize }
            PathLine { x: 0; y: 0 }
        }
    }

    // ── Single Continuous Morphing Mac Notch Surface ─────────────────────────
    Item {
        id: islandShell
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.targetWidth
        height: root.targetHeight

        Behavior on width {
            SpringAnimation {
                spring: 4.6
                damping: 0.38
                mass: 0.85
                epsilon: 0.25
            }
        }
        Behavior on height {
            SpringAnimation {
                spring: 4.8
                damping: 0.40
                mass: 0.82
                epsilon: 0.25
            }
        }

        HoverHandler {
            id: shellHover
        }

        // Background surface (deep obsidian glass dipping smoothly past the 30px menu strip)
        Rectangle {
            id: bg
            anchors.fill: parent
            radius: root.expanded ? 22 : 14
            Behavior on radius {
                SpringAnimation {
                    spring: 4.8
                    damping: 0.42
                    mass: 0.8
                    epsilon: 0.2
                }
            }
            color: colors.alpha(colors.background, root.expanded ? 0.94 : 0.88)
            Behavior on color { ColorAnimation { duration: 180 } }

            // Flatten top edge so notch fuses seamlessly with top bezel
            Rectangle {
                anchors { top: parent.top; left: parent.left; right: parent.right }
                height: 16
                color: bg.color
            }

            // Subtle lower rim highlight separating the dipping notch cleanly from the bar
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: bg.radius; rightMargin: bg.radius }
                height: 1
                color: root.voxActive
                    ? colors.alpha(root.voxState === "transcribing" ? colors.secondary : colors.error, 0.75)
                    : (root.showingOsd
                        ? colors.alpha(root.osdAlert ? colors.error : colors.primary, 0.60)
                        : (root.showingTask
                            ? colors.alpha(colors.primary, 0.65)
                            : (root.expanded ? colors.alpha(colors.primary, 0.36) : colors.alpha(colors.outline, 0.20))))
                Behavior on color { ColorAnimation { duration: 180 } }
            }

            // Scroll wheel = volume · Middle click = play/pause · Left click on notif peek = open notifications · Right click = toggle expand
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: function(mouse) {
                    if (mouse.button === Qt.RightButton) {
                        if (root.expanded) root.expanded = false
                        else root.openExpanded()
                    } else if (mouse.button === Qt.MiddleButton) {
                        if (root.hasPlayer && root.player.canTogglePlaying) root.player.togglePlaying()
                        else Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
                    } else if (mouse.button === Qt.LeftButton) {
                        if (root.showingOsd && root.osdKind === "notif" && root.ntfy) {
                            root.osdKind = ""
                            root.ntfy.togglePanel()
                        } else if (root.showingOsd && root.osdKind === "timerDone") {
                            root.osdKind = ""
                        }
                    }
                }
                onWheel: function(wheel) {
                    var delta = wheel.angleDelta.y > 0 ? "5%+" : "5%-"
                    Quickshell.execDetached(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", delta])
                }
            }
        }

        // Clipped inner stage so content never spills outside the morphing notch
        Item {
            id: stage
            anchors.fill: parent
            clip: true

            // ── PRIORITY 1: Voxtype Live Dictation Activity ──────────────────
            RowLayout {
                id: voxRow
                anchors.centerIn: parent
                spacing: 10
                visible: opacity > 0.01
                opacity: root.voxActive ? 1 : 0
                scale: root.voxActive ? 1.0 : 0.92
                Behavior on opacity { NumberAnimation { duration: root.voxActive ? 160 : 90; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                Text {
                    text: root.voxState === "transcribing" ? "󰑐" : "󰍬"
                    color: root.voxState === "transcribing" ? colors.secondary : colors.error
                    font.family: colors.fontSans
                    font.pixelSize: 15
                    RotationAnimation on rotation {
                        running: root.voxState === "transcribing"
                        loops: Animation.Infinite
                        from: 0; to: 360; duration: 900
                    }
                }

                Text {
                    text: root.voxState === "transcribing"
                        ? "Transcribing…"
                        : ("Listening · " + root.fmtTime(root.voxSeconds))
                    color: colors.foreground
                    font.family: colors.fontSans
                    font.pixelSize: 12
                    font.weight: Font.Bold
                }

                Row {
                    visible: root.voxState !== "transcribing"
                    spacing: 2.5
                    Layout.alignment: Qt.AlignVCenter
                    Repeater {
                        model: 5
                        delegate: Rectangle {
                            id: vBar
                            required property int index
                            width: 2.5; radius: 1.25
                            anchors.verticalCenter: parent.verticalCenter
                            color: colors.error
                            height: 6
                            Behavior on height { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                            Timer {
                                interval: 95 + vBar.index * 21
                                running: root.voxActive && root.voxState !== "transcribing"
                                repeat: true
                                triggeredOnStart: true
                                onTriggered: vBar.height = 4 + Math.random() * 14
                            }
                        }
                    }
                }
            }

            // ── PRIORITY 2: Smart Transient Pop-Up OSD ───────────────────────
            RowLayout {
                id: osdRow
                anchors.centerIn: parent
                spacing: 10
                visible: opacity > 0.01
                opacity: root.showingOsd ? 1 : 0
                scale: root.showingOsd ? 1.0 : 0.92
                Behavior on opacity { NumberAnimation { duration: root.showingOsd ? 170 : 85; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }

                Text {
                    text: root.osdIcon
                    color: root.osdAlert ? colors.error : colors.primary
                    font.family: colors.fontSans
                    font.pixelSize: 15
                }

                Rectangle {
                    visible: root.osdKind === "volume"
                    Layout.preferredWidth: 110
                    height: 5
                    radius: 2.5
                    color: colors.alpha(colors.outline, 0.28)
                    Rectangle {
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                        width: parent.width * (root.osdAlert ? 0 : root.osdValue)
                        radius: 2.5
                        color: root.osdAlert ? colors.error : colors.primary
                        Behavior on width { NumberAnimation { duration: 85; easing.type: Easing.OutCubic } }
                    }
                }

                Text {
                    text: root.osdLabel
                    color: root.osdAlert ? colors.error : colors.foreground
                    font.family: colors.fontSans
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                    Layout.maximumWidth: 320
                }

                Rectangle {
                    visible: root.osdBadge !== ""
                    implicitWidth: badgeLbl.implicitWidth + 12
                    height: 20
                    radius: 10
                    color: colors.alpha(colors.primary, 0.22)
                    border.width: 1
                    border.color: colors.alpha(colors.primary, 0.45)
                    Text {
                        id: badgeLbl
                        anchors.centerIn: parent
                        text: root.osdBadge
                        color: colors.primary
                        font.family: colors.fontSans
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }
                }
            }

            // ── PRIORITY 2.5: Live CLI Task / Progress (`island run` / `island progress`) ──
            RowLayout {
                id: taskRow
                anchors.centerIn: parent
                spacing: 9
                visible: opacity > 0.01
                opacity: root.showingTask ? 1 : 0
                scale: root.showingTask ? 1.0 : 0.92
                Behavior on opacity { NumberAnimation { duration: root.showingTask ? 170 : 85; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }

                Text {
                    text: root.taskPct >= 0 ? "󰦖" : "󰑐"
                    color: colors.primary
                    font.family: colors.fontSans
                    font.pixelSize: 14
                    RotationAnimation on rotation {
                        running: root.showingTask && root.taskPct < 0
                        loops: Animation.Infinite
                        from: 0; to: 360; duration: 900
                    }
                }

                Text {
                    text: root.taskLabel
                    color: colors.foreground
                    font.family: colors.fontSans
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                    Layout.maximumWidth: root.taskPct >= 0 ? 190 : 280
                }

                Rectangle {
                    visible: root.taskPct >= 0
                    Layout.preferredWidth: 96
                    height: 5
                    radius: 2.5
                    color: colors.alpha(colors.outline, 0.28)
                    Rectangle {
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                        width: parent.width * (Math.max(0, root.taskPct) / 100.0)
                        radius: 2.5
                        color: colors.primary
                        Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    }
                }

                Rectangle {
                    implicitWidth: taskMetaLbl.implicitWidth + 10
                    height: 19
                    radius: 9.5
                    color: colors.alpha(colors.primary, 0.20)
                    Text {
                        id: taskMetaLbl
                        anchors.centerIn: parent
                        text: root.taskPct >= 0 ? (root.taskPct + "%") : root.fmtTime(root.taskSeconds)
                        color: colors.primary
                        font.family: colors.fontSans
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }
                }
            }

            // ── PRIORITY 3: Compact Resting Notch ────────────────────────────
            RowLayout {
                id: compactRow
                anchors.centerIn: parent
                spacing: 9
                visible: opacity > 0.01
                opacity: (!root.expanded && !root.showingOsd && !root.voxActive && !root.showingTask) ? 1 : 0
                scale: (!root.expanded && !root.showingOsd && !root.voxActive && !root.showingTask) ? 1.0 : 0.94
                Behavior on opacity { NumberAnimation { duration: (!root.expanded && !root.showingOsd && !root.voxActive && !root.showingTask) ? 185 : 80; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                // Clock
                Item {
                    implicitWidth: clockLbl.implicitWidth + 4
                    implicitHeight: 24
                    Text {
                        id: clockLbl
                        anchors.centerIn: parent
                        text: root.clockText
                        color: colors.primary
                        font.family: colors.fontSans
                        font.pixelSize: 13
                        font.weight: Font.ExtraBold
                        font.letterSpacing: 0.9
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.clockWin) root.clockWin.open = !root.clockWin.open
                    }
                }

                // Live Screen Recording Pill
                Rectangle {
                    visible: root.screenRecording
                    implicitWidth: recPillRow.implicitWidth + 12
                    height: 22
                    radius: 11
                    color: colors.alpha(colors.error, 0.22)
                    border.width: 1
                    border.color: colors.alpha(colors.error, 0.55)
                    Row {
                        id: recPillRow
                        anchors.centerIn: parent
                        spacing: 5
                        Rectangle {
                            width: 7; height: 7; radius: 3.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: colors.error
                            SequentialAnimation on opacity {
                                running: root.screenRecording
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.25; duration: 600; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 1.0; duration: 600; easing.type: Easing.InOutSine }
                            }
                        }
                        Text {
                            text: "REC " + root.fmtTime(root.recSeconds)
                            color: colors.error
                            font.family: colors.fontSans
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["sh", "-c", "pkill -INT -x gpu-screen-recorder; pkill -INT -x wf-recorder"])
                    }
                }

                // Live Focus Timer Countdown Pill
                Rectangle {
                    visible: root.timerActive
                    implicitWidth: tmrPillRow.implicitWidth + 12
                    height: 22
                    radius: 11
                    color: colors.alpha(colors.primary, 0.18)
                    border.width: 1
                    border.color: colors.alpha(colors.primary, 0.42)
                    Row {
                        id: tmrPillRow
                        anchors.centerIn: parent
                        spacing: 4
                        Text {
                            text: "󰔟"
                            color: colors.primary
                            font.family: colors.fontSans
                            font.pixelSize: 11
                        }
                        Text {
                            text: root.fmtTime(root.timerRemaining)
                            color: colors.foreground
                            font.family: colors.fontSans
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.activeTab = "timer"
                            root.expanded = true
                        }
                    }
                }

                // Divider
                Rectangle {
                    width: 1; height: 13
                    color: colors.alpha(colors.outline, 0.24)
                }

                // Compact Media cluster (art + smart auto-marquee title + real Cava 4-bar equalizer)
                RowLayout {
                    visible: root.hasPlayer
                    spacing: 8

                    Rectangle {
                        id: miniArt
                        width: 22; height: 22; radius: 6
                        color: colors.alpha(colors.surface, 0.55)
                        border.width: 1
                        border.color: colors.alpha(colors.outline, 0.2)
                        layer.enabled: true
                        layer.effect: OpacityMask {
                            maskSource: Rectangle { width: miniArt.width; height: miniArt.height; radius: 6 }
                        }
                        Image {
                            visible: root.artUrl !== ""
                            anchors.fill: parent
                            source: root.artUrl
                            fillMode: Image.PreserveAspectCrop
                            smooth: true
                            mipmap: true
                            asynchronous: true
                        }
                        Text {
                            visible: root.artUrl === ""
                            anchors.centerIn: parent
                            text: ""
                            color: colors.primary
                            font.family: colors.fontSans
                            font.pixelSize: 11
                        }
                    }

                    // Full song title with smooth marquee ONLY when exceeding 250px (never collides with 9 workspaces)
                    Item {
                        id: titleViewport
                        readonly property real maxW: 250
                        readonly property real overflow: Math.max(0, titleText.implicitWidth - maxW)
                        Layout.preferredWidth: Math.min(maxW, titleText.implicitWidth)
                        Layout.preferredHeight: 18
                        clip: true

                        Text {
                            id: titleText
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.trackTitle
                            color: colors.foreground
                            font.family: colors.fontSans
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            x: 0

                            onTextChanged: {
                                marqueeAnim.stop()
                                x = 0
                                if (titleViewport.overflow > 2 && root.hasPlayer && !root.expanded) {
                                    marqueeAnim.start()
                                }
                            }

                            SequentialAnimation {
                                id: marqueeAnim
                                running: titleViewport.overflow > 2 && root.hasPlayer && !root.expanded && !root.voxActive && !root.showingOsd
                                loops: Animation.Infinite
                                PauseAnimation { duration: 1800 }
                                NumberAnimation {
                                    target: titleText
                                    property: "x"
                                    from: 0
                                    to: -titleViewport.overflow
                                    duration: Math.max(1600, titleViewport.overflow * 28)
                                    easing.type: Easing.InOutSine
                                }
                                PauseAnimation { duration: 1400 }
                                NumberAnimation {
                                    target: titleText
                                    property: "x"
                                    from: -titleViewport.overflow
                                    to: 0
                                    duration: Math.max(1200, titleViewport.overflow * 22)
                                    easing.type: Easing.InOutSine
                                }
                            }
                        }
                    }

                    // Real Cava audio-reactive 4-bar equalizer (toggleable from Quick Settings)
                    Row {
                        visible: root.cavaEnabled
                        spacing: 2
                        height: 14
                        Layout.alignment: Qt.AlignVCenter
                        Repeater {
                            model: 4
                            delegate: Rectangle {
                                required property int index
                                width: 2; radius: 1
                                anchors.bottom: parent.bottom
                                color: colors.primary
                                opacity: root.isPlaying ? (0.68 + index * 0.08) : 0.32
                                height: root.isPlaying ? Math.round(3 + (root.eqLevels[index] || 0.1) * 11) : 3
                                Behavior on height { NumberAnimation { duration: 60; easing.type: Easing.OutQuad } }
                            }
                        }
                    }
                }

                Rectangle {
                    visible: root.hasPlayer
                    width: 1; height: 13
                    color: colors.alpha(colors.outline, 0.24)
                }

                // Mic muted mini indicator
                Text {
                    visible: root.micMuted
                    text: "󰍭"
                    color: colors.error
                    font.family: colors.fontSans
                    font.pixelSize: 12
                }

                // Notification Bell
                Item {
                    readonly property int count: root.ntfy ? root.ntfy.historyCount : 0
                    readonly property bool panelOpen: root.ntfy ? root.ntfy.panelOpen : false
                    implicitWidth: bellLbl.implicitWidth + (count > 0 ? 18 : 6)
                    implicitHeight: 24
                    Text {
                        id: bellLbl
                        anchors.centerIn: parent
                        text: (root.ntfy && root.ntfy.dnd) ? "󰂛" : "󰂚"
                        color: (root.ntfy && root.ntfy.dnd) ? colors.error
                             : parent.panelOpen ? colors.primary
                             : (parent.count > 0 ? colors.foreground : colors.alpha(colors.outline, 0.9))
                        font.family: colors.fontSans
                        font.pixelSize: 13
                    }
                    Rectangle {
                        visible: parent.count > 0
                        anchors { right: parent.right; top: parent.top; margins: 2 }
                        width: badgeTxt.implicitWidth + 5
                        height: 13; radius: 6
                        color: colors.error
                        Text {
                            id: badgeTxt
                            anchors.centerIn: parent
                            text: parent.parent.count > 99 ? "99" : parent.parent.count
                            color: colors.background
                            font.family: colors.fontSans
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.ntfy) root.ntfy.togglePanel()
                    }
                }
            }

            // ── EXPANDED ISLAND (Media & Focus Timer) ────────────────────────
            ColumnLayout {
                id: expandedContainer
                anchors { fill: parent; leftMargin: 14; rightMargin: 14; topMargin: 10; bottomMargin: 12 }
                spacing: 10
                visible: opacity > 0.01
                opacity: root.expanded ? 1 : 0
                scale: root.expanded ? 1.0 : 0.93
                transform: Translate {
                    y: root.expanded ? 0 : -7
                    Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                }
                Behavior on opacity { NumberAnimation { duration: root.expanded ? 210 : 80; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 230; easing.type: Easing.OutCubic } }

                // Top Header Bar: Media/Timer switcher + Multi-Player ‹ › + Bluetooth battery + Clock
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        visible: root.hasPlayer
                        implicitWidth: tabRow.implicitWidth + 6
                        height: 24
                        radius: 12
                        color: colors.alpha(colors.surface, 0.6)
                        border.width: 1
                        border.color: colors.alpha(colors.outline, 0.16)

                        Row {
                            id: tabRow
                            anchors.centerIn: parent
                            spacing: 2
                            Repeater {
                                model: [
                                    { id: "music", icon: "󰎈", label: "Media" },
                                    { id: "timer", icon: "󰔟", label: "Timer" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool active: root.activeTab === modelData.id
                                    implicitWidth: tLbl.implicitWidth + 14
                                    height: 18
                                    radius: 9
                                    color: active ? colors.alpha(colors.primary, 0.25) : (tMa.containsMouse ? colors.alpha(colors.foreground, 0.08) : "transparent")
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Text {
                                        id: tLbl
                                        anchors.centerIn: parent
                                        text: modelData.icon + " " + modelData.label
                                        color: parent.active ? colors.primary : colors.alpha(colors.foreground, 0.72)
                                        font.family: colors.fontSans
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }
                                    MouseArea {
                                        id: tMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.activeTab = modelData.id
                                    }
                                }
                            }
                        }
                    }

                    // Multi-player switcher pill (only appears when 2+ MPRIS players are active)
                    Rectangle {
                        visible: root.activeTab === "music" && root.allPlayers.length > 1
                        implicitWidth: mpRow.implicitWidth + 10
                        height: 24
                        radius: 12
                        color: colors.alpha(colors.surfaceVariant, 0.35)
                        border.width: 1
                        border.color: colors.alpha(colors.outline, 0.18)
                        Row {
                            id: mpRow
                            anchors.centerIn: parent
                            spacing: 4
                            Text {
                                text: "‹"
                                color: mpPrevMa.containsMouse ? colors.primary : colors.alpha(colors.foreground, 0.75)
                                font.family: colors.fontSans; font.pixelSize: 14; font.weight: Font.Bold
                                MouseArea { id: mpPrevMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.cyclePlayer(-1) }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.playerIdentity + " " + (root.currentPlayerIndex + 1) + "/" + root.allPlayers.length
                                color: colors.alpha(colors.foreground, 0.85)
                                font.family: colors.fontSans; font.pixelSize: 10; font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                width: Math.min(implicitWidth, 86)
                            }
                            Text {
                                text: "›"
                                color: mpNextMa.containsMouse ? colors.primary : colors.alpha(colors.foreground, 0.75)
                                font.family: colors.fontSans; font.pixelSize: 14; font.weight: Font.Bold
                                MouseArea { id: mpNextMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.cyclePlayer(1) }
                            }
                        }
                    }

                    Text {
                        visible: !root.hasPlayer
                        text: "󰔟  FOCUS TIMER"
                        color: colors.alpha(colors.outline, 0.85)
                        font.family: colors.fontSans
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        font.letterSpacing: 1.2
                    }

                    Item { Layout.fillWidth: true }

                    // Connected Bluetooth device + battery badge
                    Rectangle {
                        visible: root.btName !== ""
                        implicitWidth: btBadgeRow.implicitWidth + 10
                        height: 22
                        radius: 11
                        color: colors.alpha(colors.surfaceVariant, 0.35)
                        border.width: 1
                        border.color: colors.alpha(colors.outline, 0.18)
                        Row {
                            id: btBadgeRow
                            anchors.centerIn: parent
                            spacing: 4
                            Text {
                                text: root.btIcon.indexOf("audio") !== -1 ? "󰋋" : "󰂯"
                                color: colors.primary
                                font.family: colors.fontSans
                                font.pixelSize: 11
                            }
                            Text {
                                text: root.btBattery >= 0 ? (root.btBattery + "%") : root.btName
                                color: colors.foreground
                                font.family: colors.fontSans
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                width: Math.min(implicitWidth, 72)
                            }
                        }
                    }

                    Text {
                        text: root.clockText
                        color: colors.primary
                        font.family: colors.fontSans
                        font.pixelSize: 12
                        font.weight: Font.ExtraBold
                    }
                }

                // ── TAB 1: Music Player (1:1 Cover + Drag Scrub + Tactile Transport) ──
                RowLayout {
                    id: musicTab
                    visible: root.activeTab === "music" && root.hasPlayer
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 14

                    Rectangle {
                        id: bigCover
                        Layout.preferredWidth: 128
                        Layout.preferredHeight: 128
                        Layout.alignment: Qt.AlignVCenter
                        radius: 15
                        color: colors.alpha(colors.surface, 0.55)
                        border.width: 1
                        border.color: coverMa.containsMouse ? colors.alpha(colors.primary, 0.55) : colors.alpha(colors.outline, 0.22)
                        scale: coverMa.pressed ? 0.95 : (coverMa.containsMouse ? 1.03 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        layer.enabled: true
                        layer.effect: OpacityMask {
                            maskSource: Rectangle { width: bigCover.width; height: bigCover.height; radius: 15 }
                        }
                        Image {
                            id: bigCoverImg
                            visible: root.artUrl !== ""
                            anchors.fill: parent
                            source: root.artUrl
                            sourceSize: Qt.size(640, 640)
                            fillMode: Image.PreserveAspectCrop
                            smooth: true
                            mipmap: true
                            asynchronous: true
                            cache: true
                        }
                        Text {
                            visible: root.artUrl === "" || bigCoverImg.status !== Image.Ready
                            anchors.centerIn: parent
                            text: ""
                            color: colors.primary
                            font.family: colors.fontSans
                            font.pixelSize: 34
                        }
                        Rectangle {
                            anchors.fill: parent
                            color: Qt.rgba(0, 0, 0, coverMa.containsMouse ? 0.34 : 0)
                            Behavior on color { ColorAnimation { duration: 140 } }
                            Text {
                                anchors.centerIn: parent
                                opacity: coverMa.containsMouse ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 140 } }
                                text: root.isPlaying ? "󰏤" : "󰐊"
                                color: "white"
                                font.family: colors.fontSans
                                font.pixelSize: 28
                            }
                        }
                        MouseArea {
                            id: coverMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (root.hasPlayer && root.player.canTogglePlaying) root.player.togglePlaying()
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 5

                        Text {
                            Layout.fillWidth: true
                            text: root.trackTitle
                            color: colors.foreground
                            font.family: colors.fontSans
                            font.pixelSize: 14
                            font.weight: Font.Bold
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: {
                                if (!root.hasPlayer) return ""
                                var a = player.trackArtist
                                return a && a.length > 0 ? a : "Unknown artist"
                            }
                            color: colors.alpha(colors.foreground, 0.62)
                            font.family: colors.fontSans
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }

                        ColumnLayout {
                            visible: root.length > 0
                            Layout.fillWidth: true
                            Layout.topMargin: 3
                            spacing: 2

                            Item {
                                id: seekTrack
                                Layout.fillWidth: true
                                height: 14

                                Rectangle {
                                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                                    height: (seekMa.containsMouse || root.scrubbing) ? 5 : 3
                                    radius: height / 2
                                    color: colors.alpha(colors.outline, 0.28)
                                    Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                                    Rectangle {
                                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                                        width: parent.width * root.displayProgress
                                        radius: height / 2
                                        color: colors.primary
                                    }
                                }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Math.max(0, Math.min(parent.width - width, parent.width * root.displayProgress - width / 2))
                                    width: (seekMa.containsMouse || root.scrubbing) ? 10 : 0
                                    height: width
                                    radius: width / 2
                                    color: colors.primary
                                    border.width: 1.5
                                    border.color: colors.background
                                    Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                }

                                MouseArea {
                                    id: seekMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    preventStealing: true
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: function(mouse) {
                                        if (!root.hasPlayer || !root.player.canSeek || root.length <= 0) return
                                        root.scrubbing = true
                                        root.scrubRatio = Math.max(0, Math.min(1, mouse.x / width))
                                    }
                                    onPositionChanged: function(mouse) {
                                        if (!root.scrubbing) return
                                        root.scrubRatio = Math.max(0, Math.min(1, mouse.x / width))
                                    }
                                    onReleased: function(mouse) {
                                        if (!root.scrubbing) return
                                        var ratio = Math.max(0, Math.min(1, mouse.x / width))
                                        root.scrubbing = false
                                        if (root.hasPlayer && root.player.canSeek && root.length > 0) {
                                            root.player.position = ratio * root.length
                                        }
                                        if (!root.isHovered) collapseTimer.restart()
                                    }
                                    onCanceled: {
                                        root.scrubbing = false
                                        if (!root.isHovered) collapseTimer.restart()
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: root.fmtTime(root.scrubbing ? root.scrubRatio * root.length : root.position)
                                    color: root.scrubbing ? colors.primary : colors.alpha(colors.outline, 0.72)
                                    font.family: colors.fontSans
                                    font.pixelSize: 10
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: root.fmtTime(root.length)
                                    color: colors.alpha(colors.outline, 0.72)
                                    font.family: colors.fontSans
                                    font.pixelSize: 10
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            spacing: 12
                            Item { Layout.fillWidth: true }

                            Rectangle {
                                width: 30; height: 30; radius: 15
                                color: expPrevMa.containsMouse ? colors.alpha(colors.foreground, 0.14) : "transparent"
                                scale: expPrevMa.pressed ? 0.88 : (expPrevMa.containsMouse ? 1.12 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                                Text { anchors.centerIn: parent; text: "󰒮"; color: colors.foreground; font.family: colors.fontSans; font.pixelSize: 15 }
                                MouseArea { id: expPrevMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.hasPlayer && root.player.canGoPrevious) root.player.previous() }
                            }

                            Rectangle {
                                width: 36; height: 36; radius: 18
                                color: expPlayMa.containsMouse ? colors.primary : colors.alpha(colors.primary, 0.22)
                                border.width: 1
                                border.color: expPlayMa.containsMouse ? colors.primary : colors.alpha(colors.primary, 0.45)
                                scale: expPlayMa.pressed ? 0.90 : (expPlayMa.containsMouse ? 1.08 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                                Text { anchors.centerIn: parent; text: root.isPlaying ? "󰏤" : "󰐊"; color: expPlayMa.containsMouse ? colors.background : colors.primary; font.family: colors.fontSans; font.pixelSize: 16 }
                                MouseArea { id: expPlayMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.hasPlayer && root.player.canTogglePlaying) root.player.togglePlaying() }
                            }

                            Rectangle {
                                width: 30; height: 30; radius: 15
                                color: expNextMa.containsMouse ? colors.alpha(colors.foreground, 0.14) : "transparent"
                                scale: expNextMa.pressed ? 0.88 : (expNextMa.containsMouse ? 1.12 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                                Text { anchors.centerIn: parent; text: "󰒭"; color: colors.foreground; font.family: colors.fontSans; font.pixelSize: 15 }
                                MouseArea { id: expNextMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.hasPlayer && root.player.canGoNext) root.player.next() }
                            }

                            Item { Layout.fillWidth: true }
                        }
                    }
                }

                // ── TAB 2: Built-In Focus Timer / Pomodoro ───────────────────
                ColumnLayout {
                    id: timerTab
                    visible: root.activeTab === "timer"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        Text {
                            text: root.fmtTime(root.timerActive ? root.timerRemaining : root.timerTotalSecs)
                            color: root.timerRunning ? colors.primary : colors.foreground
                            font.family: colors.fontSans
                            font.pixelSize: 34
                            font.weight: Font.ExtraBold
                            font.letterSpacing: 1.5
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            width: 78; height: 34; radius: 17
                            color: tPlayMa.containsMouse ? colors.primary : colors.alpha(colors.primary, 0.24)
                            border.width: 1
                            border.color: colors.primary
                            scale: tPlayMa.pressed ? 0.92 : (tPlayMa.containsMouse ? 1.05 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                            Text {
                                anchors.centerIn: parent
                                text: root.timerRunning ? "Pause" : (root.timerActive ? "Resume" : "Start")
                                color: tPlayMa.containsMouse ? colors.background : colors.primary
                                font.family: colors.fontSans
                                font.pixelSize: 12
                                font.weight: Font.Bold
                            }
                            MouseArea {
                                id: tPlayMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.timerRunning) {
                                        root.timerRunning = false
                                    } else {
                                        if (root.timerRemaining <= 0) root.timerRemaining = root.timerTotalSecs
                                        root.timerRunning = true
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: root.timerActive
                            width: 34; height: 34; radius: 17
                            color: tResetMa.containsMouse ? colors.alpha(colors.error, 0.24) : colors.alpha(colors.surface, 0.55)
                            border.width: 1
                            border.color: tResetMa.containsMouse ? colors.error : colors.alpha(colors.outline, 0.22)
                            scale: tResetMa.pressed ? 0.90 : 1.0
                            Behavior on scale { NumberAnimation { duration: 130 } }
                            Text {
                                anchors.centerIn: parent
                                text: "󰜉"
                                color: tResetMa.containsMouse ? colors.error : colors.foreground
                                font.family: colors.fontSans
                                font.pixelSize: 15
                            }
                            MouseArea {
                                id: tResetMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.timerRunning = false
                                    root.timerRemaining = 0
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Repeater {
                            model: [5, 15, 25, 45]
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                height: 32
                                radius: 12
                                readonly property bool selected: !root.timerActive && root.timerTotalSecs === modelData * 60
                                color: selected ? colors.alpha(colors.primary, 0.24) : colors.alpha(colors.surface, presetMa.containsMouse ? 0.7 : 0.48)
                                border.width: 1
                                border.color: selected || presetMa.containsMouse ? colors.alpha(colors.primary, 0.5) : colors.alpha(colors.outline, 0.16)
                                scale: presetMa.pressed ? 0.94 : (presetMa.containsMouse ? 1.04 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData + " min"
                                    color: selected ? colors.primary : colors.foreground
                                    font.family: colors.fontSans
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                }
                                MouseArea {
                                    id: presetMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.startFocusTimer(modelData)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
