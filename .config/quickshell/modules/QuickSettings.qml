import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

// QuickSettings — Sleek frosted-glass hub for everyday audio, power, look,
// game mode, sizing, layout, and dotfiles maintenance. Trigger: SUPER + S.
PanelWindow {
    id: root
    property var colors
    property bool open: false
    property int activeTab: 0
    property string statusMsg: ""
    property bool busy: false

    // Live state populated by quick-settings.py probe
    property int volume: 50
    property bool muted: false
    property var sinks: []
    property string powerProfile: "balanced"
    property bool stayAwake: false
    property string keymap: "EN"
    property bool blurOn: true
    property bool gapsOn: true
    property bool gameMode: false
    property bool dockEnabled: true
    property bool dockMono: true
    property string barStyle: "capsules"
    property bool islandCava: true
    property string iconTheme: "Papercraft"
    property string layoutName: "dwindle"
    property bool nightlightOn: false
    property int nightlightTemp: 6500
    property real ghosttyOpacity: 0.85
    property string textPreset: "normal"
    property string omarchyVersion: ""
    property string diskFree: ""
    property int diskPct: 0
    property int gitDirty: 0

    readonly property string scriptPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/quick-settings.py"

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: root.open
    focusable: true
    WlrLayershell.namespace: "qs-settings"
    WlrLayershell.layer: WlrLayer.Overlay

    IpcHandler {
        target: "settings"
        function toggle(): void { root.open = !root.open }
        function openTab(idx: int): void { root.activeTab = idx; root.open = true }
    }

    onOpenChanged: {
        if (open) {
            statusMsg = ""
            refresh()
            cardFocus.forceActiveFocus()
        }
    }

    function refresh() {
        if (!probeProc.running) probeProc.running = true
    }

    function runAction(args, msgWhileRunning) {
        if (msgWhileRunning) {
            root.busy = true
            root.statusMsg = msgWhileRunning
        }
        actionProc.command = ["python3", root.scriptPath].concat(args)
        actionProc.running = true
    }

    Timer {
        id: toastClear
        interval: 3200
        onTriggered: if (!root.busy) root.statusMsg = ""
    }

    Process {
        id: probeProc
        command: ["python3", root.scriptPath, "probe"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    var d = JSON.parse(text)
                    root.volume = d.volume !== undefined ? d.volume : 50
                    root.muted = !!d.muted
                    root.sinks = d.sinks || []
                    root.powerProfile = d.powerProfile || "balanced"
                    root.stayAwake = !!d.stayAwake
                    root.keymap = d.keymap || "EN"
                    root.blurOn = d.blur !== false
                    root.gapsOn = d.gapsOn !== false
                    root.gameMode = !!d.gameMode
                    root.dockEnabled = d.dockEnabled !== false
                    root.dockMono = d.dockMono !== false
                    root.barStyle = d.barStyle || "capsules"
                    root.islandCava = d.islandCava !== false
                    root.iconTheme = d.iconTheme || "Papercraft"
                    root.layoutName = d.layout || "dwindle"
                    root.nightlightOn = !!d.nightlightOn
                    root.nightlightTemp = d.nightlightTemp || 6500
                    root.ghosttyOpacity = d.ghosttyOpacity !== undefined ? d.ghosttyOpacity : 0.85
                    root.textPreset = d.textPreset || "normal"
                    root.omarchyVersion = d.omarchyVersion || "Omarchy"
                    root.diskFree = d.diskFree || ""
                    root.diskPct = d.diskPct || 0
                    root.gitDirty = d.gitDirty || 0
                } catch (e) {}
            }
        }
    }

    Process {
        id: actionProc
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                root.busy = false
                var msg = text.trim()
                if (msg) {
                    root.statusMsg = msg
                    toastClear.restart()
                }
                root.refresh()
            }
        }
    }

    // Reusable Matugen-themed sleek slider
    component SleekSlider: Slider {
        id: sl
        Layout.fillWidth: true
        implicitHeight: 24
        background: Rectangle {
            x: sl.leftPadding
            y: sl.topPadding + sl.availableHeight / 2 - height / 2
            width: sl.availableWidth
            height: 6
            radius: 3
            color: colors.alpha(colors.surfaceVariant, 0.65)
            Rectangle {
                width: sl.visualPosition * parent.width
                height: parent.height
                radius: 3
                color: colors.primary
            }
        }
        handle: Rectangle {
            x: sl.leftPadding + sl.visualPosition * (sl.availableWidth - width)
            y: sl.topPadding + sl.availableHeight / 2 - height / 2
            width: 16
            height: 16
            radius: 8
            color: sl.pressed ? colors.secondary : colors.primary
            border.width: 2
            border.color: colors.background
            Behavior on scale { NumberAnimation { duration: 100 } }
            scale: sl.pressed ? 1.15 : 1.0
        }
    }

    // Reusable sleek toggle tile
    component ToggleTile: Rectangle {
        id: tile
        property string icon: ""
        property string title: ""
        property string subtitle: ""
        property bool active: false
        property bool accentDanger: false
        signal clicked()

        Layout.fillWidth: true
        implicitHeight: 68
        radius: 14
        color: tile.active
            ? colors.alpha(tile.accentDanger ? colors.error : colors.primary, tileMa.containsMouse ? 0.28 : 0.20)
            : colors.alpha(colors.surfaceVariant, tileMa.containsMouse ? 0.45 : 0.28)
        border.width: 1
        border.color: tile.active
            ? colors.alpha(tile.accentDanger ? colors.error : colors.primary, 0.55)
            : colors.alpha(colors.outline, 0.22)
        Behavior on color { ColorAnimation { duration: 160 } }
        Behavior on border.color { ColorAnimation { duration: 160 } }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 12

            Rectangle {
                width: 38; height: 38; radius: 11
                color: tile.active
                    ? (tile.accentDanger ? colors.error : colors.primary)
                    : colors.alpha(colors.surfaceVariant, 0.55)
                Text {
                    anchors.centerIn: parent
                    text: tile.icon
                    color: tile.active ? colors.background : colors.foreground
                    font.family: colors.fontSans
                    font.pixelSize: 18
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    text: tile.title
                    color: colors.foreground
                    font.family: colors.fontSans
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Text {
                    text: tile.subtitle
                    color: tile.active ? (tile.accentDanger ? colors.error : colors.primary) : colors.alpha(colors.foreground, 0.65)
                    font.family: colors.fontSans
                    font.pixelSize: 12
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            // Pill switch indicator
            Rectangle {
                width: 42; height: 24; radius: 12
                color: tile.active ? (tile.accentDanger ? colors.error : colors.primary) : colors.alpha(colors.outline, 0.35)
                Behavior on color { ColorAnimation { duration: 160 } }
                Rectangle {
                    width: 18; height: 18; radius: 9
                    anchors.verticalCenter: parent.verticalCenter
                    x: tile.active ? parent.width - width - 3 : 3
                    color: colors.background
                    Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                }
            }
        }

        MouseArea {
            id: tileMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tile.clicked()
        }
    }

    // Reusable segmented pill choice
    component ChoiceCard: Rectangle {
        id: cc
        property string icon: ""
        property string title: ""
        property string sub: ""
        property bool selected: false
        signal clicked()

        Layout.fillWidth: true
        implicitHeight: 74
        radius: 14
        color: cc.selected
            ? colors.alpha(colors.primary, ccMa.containsMouse ? 0.28 : 0.20)
            : colors.alpha(colors.surfaceVariant, ccMa.containsMouse ? 0.45 : 0.26)
        border.width: cc.selected ? 1.5 : 1
        border.color: cc.selected ? colors.primary : colors.alpha(colors.outline, 0.22)
        Behavior on color { ColorAnimation { duration: 150 } }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 4
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: cc.icon + (cc.icon ? "  " : "") + cc.title
                color: cc.selected ? colors.primary : colors.foreground
                font.family: colors.fontSans
                font.pixelSize: 14
                font.weight: Font.Bold
            }
            Text {
                visible: cc.sub !== ""
                Layout.alignment: Qt.AlignHCenter
                text: cc.sub
                color: colors.alpha(colors.foreground, 0.65)
                font.family: colors.fontSans
                font.pixelSize: 12
            }
        }

        MouseArea {
            id: ccMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: cc.clicked()
        }
    }

    // Scrim backdrop
    Rectangle {
        anchors.fill: parent
        color: colors.alpha(colors.background, root.open ? 0.36 : 0)
        Behavior on color { ColorAnimation { duration: 180 } }
        MouseArea { anchors.fill: parent; onClicked: root.open = false }
    }

    // Main frosted glass card
    Rectangle {
        id: cardFocus
        anchors.centerIn: parent
        width: 790
        height: 700
        radius: 22
        color: colors.alpha(colors.background, 0.90)
        border.width: 1
        border.color: colors.alpha(colors.primary, 0.28)
        focus: root.open
        Keys.onEscapePressed: root.open = false

        scale: root.open ? 1.0 : 0.95
        opacity: root.open ? 1.0 : 0.0
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 22
            spacing: 16

            // ── Header ───────────────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Text {
                    text: "󰒓"
                    color: colors.primary
                    font.family: colors.fontSans
                    font.pixelSize: 22
                }
                Text {
                    text: "Quick Settings"
                    color: colors.foreground
                    font.family: colors.fontHeading
                    font.pixelSize: 18
                    font.weight: Font.Bold
                }

                Item { Layout.fillWidth: true }

                // Live toast pill
                Rectangle {
                    visible: root.statusMsg !== ""
                    implicitWidth: toastTxt.implicitWidth + 20
                    implicitHeight: 30
                    radius: 15
                    color: colors.alpha(colors.primary, 0.18)
                    border.width: 1
                    border.color: colors.alpha(colors.primary, 0.45)
                    Text {
                        id: toastTxt
                        anchors.centerIn: parent
                        text: root.statusMsg
                        color: colors.primary
                        font.family: colors.fontSans
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                }

                Rectangle {
                    width: 34; height: 34; radius: 17
                    color: closeMa.containsMouse ? colors.alpha(colors.error, 0.22) : colors.alpha(colors.surfaceVariant, 0.35)
                    Text {
                        anchors.centerIn: parent
                        text: "󰅖"
                        color: closeMa.containsMouse ? colors.error : colors.foreground
                        font.family: colors.fontSans
                        font.pixelSize: 15
                    }
                    MouseArea {
                        id: closeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.open = false
                    }
                }
            }

            // ── Segmented Tab Bar ────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 46
                radius: 14
                color: colors.alpha(colors.surfaceVariant, 0.26)
                border.width: 1
                border.color: colors.alpha(colors.outline, 0.18)

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 4
                    spacing: 4

                    Repeater {
                        model: [
                            { icon: "󰕾", label: "System & Audio" },
                            { icon: "󰔎", label: "Look & Game" },
                            { icon: "󰛖", label: "Sizing & Layout" },
                            { icon: "󰑐", label: "Care & Sync" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 10
                            color: root.activeTab === index
                                ? colors.primary
                                : (tabMa.containsMouse ? colors.alpha(colors.surfaceVariant, 0.45) : "transparent")
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Text {
                                anchors.centerIn: parent
                                text: modelData.icon + "  " + modelData.label
                                color: root.activeTab === index ? colors.background : colors.foreground
                                font.family: colors.fontSans
                                font.pixelSize: 13
                                font.weight: root.activeTab === index ? Font.Bold : Font.Medium
                            }

                            MouseArea {
                                id: tabMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.activeTab = index
                            }
                        }
                    }
                }
            }

            // ── Tab Content ──────────────────────────────────
            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: root.activeTab

                // ═══════════════════════════════════════════════
                // TAB 0: SYSTEM & AUDIO
                // ═══════════════════════════════════════════════
                ColumnLayout {
                    spacing: 14

                    // Master Volume card
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 84
                        radius: 14
                        color: colors.alpha(colors.surfaceVariant, 0.28)
                        border.width: 1
                        border.color: colors.alpha(colors.outline, 0.22)

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: root.muted ? "󰝟  Master Volume (Muted)" : "󰕾  Master Volume"
                                    color: colors.foreground
                                    font.family: colors.fontSans
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: root.volume + "%"
                                    color: colors.primary
                                    font.family: colors.fontSans
                                    font.pixelSize: 14
                                    font.weight: Font.Bold
                                }
                                Rectangle {
                                    implicitWidth: 68; implicitHeight: 28; radius: 9
                                    color: root.muted ? colors.error : colors.alpha(colors.surfaceVariant, 0.55)
                                    Text {
                                        anchors.centerIn: parent
                                        text: root.muted ? "Unmute" : "Mute"
                                        color: root.muted ? colors.background : colors.foreground
                                        font.family: colors.fontSans
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.runAction(["toggle-mute"])
                                    }
                                }
                            }

                            SleekSlider {
                                id: volSlider
                                from: 0; to: 100; stepSize: 2
                                value: root.volume
                                onMoved: root.volume = Math.round(value)
                                onPressedChanged: if (!pressed) root.runAction(["set-volume", String(root.volume)])
                            }
                        }
                    }

                    // Audio Output Device Switcher
                    Text {
                        text: "AUDIO OUTPUT DEVICE"
                        color: colors.alpha(colors.foreground, 0.6)
                        font.family: colors.fontSans
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Repeater {
                            model: root.sinks
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                implicitHeight: 54
                                radius: 13
                                color: modelData.active
                                    ? colors.alpha(colors.primary, 0.22)
                                    : colors.alpha(colors.surfaceVariant, sinkMa.containsMouse ? 0.45 : 0.26)
                                border.width: modelData.active ? 1.5 : 1
                                border.color: modelData.active ? colors.primary : colors.alpha(colors.outline, 0.22)

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 10
                                    Text {
                                        text: modelData.active ? "󰋋" : "󰓃"
                                        color: modelData.active ? colors.primary : colors.foreground
                                        font.family: colors.fontSans
                                        font.pixelSize: 18
                                    }
                                    Text {
                                        text: modelData.name
                                        color: modelData.active ? colors.primary : colors.foreground
                                        font.family: colors.fontSans
                                        font.pixelSize: 13
                                        font.weight: modelData.active ? Font.Bold : Font.Medium
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }

                                MouseArea {
                                    id: sinkMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.runAction(["set-sink", String(modelData.id)])
                                }
                            }
                        }
                    }

                    // Power Profile Switcher
                    Text {
                        text: "POWER PROFILE"
                        color: colors.alpha(colors.foreground, 0.6)
                        font.family: colors.fontSans
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        ChoiceCard {
                            icon: "󰌪"; title: "Power Saver"; sub: "Cool & quiet"
                            selected: root.powerProfile === "power-saver"
                            onClicked: root.runAction(["set-power", "power-saver"])
                        }
                        ChoiceCard {
                            icon: "󰾅"; title: "Balanced"; sub: "Everyday smart"
                            selected: root.powerProfile === "balanced"
                            onClicked: root.runAction(["set-power", "balanced"])
                        }
                        ChoiceCard {
                            icon: "󰓅"; title: "Performance"; sub: "Max speed"
                            selected: root.powerProfile === "performance"
                            onClicked: root.runAction(["set-power", "performance"])
                        }
                    }

                    // Stay Awake & Keyboard Language
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        ToggleTile {
                            icon: "󰅶"
                            title: "Stay Awake (Caffeine)"
                            subtitle: root.stayAwake ? "Screen stays on" : "Auto-lock normal"
                            active: root.stayAwake
                            onClicked: root.runAction(["toggle-awake"])
                        }
                        ToggleTile {
                            icon: "󰌌"
                            title: "Keyboard Language"
                            subtitle: root.keymap === "AR" ? "Arabic (AR) — click for EN" : "English (EN) — click for AR"
                            active: root.keymap === "AR"
                            onClicked: root.runAction(["switch-keymap"])
                        }
                    }

                    Item { Layout.fillHeight: true }
                }

                // ═══════════════════════════════════════════════
                // TAB 1: LOOK & GAME MODE
                // ═══════════════════════════════════════════════
                ColumnLayout {
                    spacing: 10

                    // Hero Game Mode toggle
                    ToggleTile {
                        icon: "󰊗"
                        title: "Game Mode (Max 144Hz FPS)"
                        subtitle: root.gameMode ? "Active — blur, shadows, gaps & animations paused" : "Off — full frosted glass & silky 144Hz animations"
                        active: root.gameMode
                        accentDanger: true
                        onClicked: root.runAction(["toggle-gamemode"])
                    }

                    // Visual switches row
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        rowSpacing: 10
                        columnSpacing: 12

                        ToggleTile {
                            icon: "󰂵"
                            title: "Frosted Glass Blur"
                            subtitle: root.blurOn ? "Enabled" : "Disabled"
                            active: root.blurOn
                            onClicked: root.runAction(["toggle-blur"])
                        }
                        ToggleTile {
                            icon: "󰕮"
                            title: "Window Gaps"
                            subtitle: root.gapsOn ? "Comfortable spacing" : "Edge-to-edge"
                            active: root.gapsOn
                            onClicked: root.runAction(["toggle-gaps"])
                        }
                        ToggleTile {
                            icon: "󰘔"
                            title: "Floating Dock"
                            subtitle: root.dockEnabled ? "Auto-hide on bottom hover" : "Disabled"
                            active: root.dockEnabled
                            onClicked: {
                                root.dockEnabled = !root.dockEnabled
                                Quickshell.execDetached(["quickshell", "-p", Quickshell.env("HOME") + "/.config/quickshell", "ipc", "call", "dock", "toggleEnabled"])
                                root.statusMsg = root.dockEnabled ? "Floating Dock ON" : "Floating Dock OFF"
                                toastClear.restart()
                            }
                        }
                        ToggleTile {
                            icon: "󰖲"
                            title: "Top Bar Style"
                            subtitle: root.barStyle === "strip" ? "Full macOS Strip (30px)" : "3-Island Capsules (38px)"
                            active: root.barStyle === "capsules"
                            onClicked: {
                                root.barStyle = (root.barStyle === "strip") ? "capsules" : "strip"
                                Quickshell.execDetached(["quickshell", "-p", Quickshell.env("HOME") + "/.config/quickshell", "ipc", "call", "bar", "setStyle", root.barStyle])
                                root.statusMsg = root.barStyle === "strip" ? "Top bar: Full macOS Strip" : "Top bar: 3-Island Capsules"
                                toastClear.restart()
                            }
                        }
                        ToggleTile {
                            icon: "󰏘"
                            title: "Monochrome Dock Icons"
                            subtitle: root.dockMono ? "Unified monochrome" : "Full app colors"
                            active: root.dockMono
                            onClicked: {
                                root.dockMono = !root.dockMono
                                Quickshell.execDetached(["quickshell", "-p", Quickshell.env("HOME") + "/.config/quickshell", "ipc", "call", "dock", "setMono", root.dockMono ? "true" : "false"])
                                root.statusMsg = root.dockMono ? "Dock icons: Monochrome" : "Dock icons: Full color"
                                toastClear.restart()
                            }
                        }
                        ToggleTile {
                            icon: "󰎈"
                            title: "Notch Audio Equalizer"
                            subtitle: root.islandCava ? "Live Cava spectrum ON" : "Minimal (EQ hidden)"
                            active: root.islandCava
                            onClicked: {
                                root.islandCava = !root.islandCava
                                Quickshell.execDetached(["quickshell", "-p", Quickshell.env("HOME") + "/.config/quickshell", "ipc", "call", "island", "setCava", root.islandCava ? "true" : "false"])
                                root.statusMsg = root.islandCava ? "Notch Cava EQ ON" : "Notch Cava EQ OFF"
                                toastClear.restart()
                            }
                        }
                    }

                    // App Icon Theme Pack Switcher
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Text {
                            text: "APP ICON THEME"
                            color: colors.alpha(colors.outline, 0.72)
                            font.family: colors.fontSans
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            font.letterSpacing: 1.4
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Repeater {
                                model: [
                                    { name: "Papercraft", sub: "Soft layered SVGs" },
                                    { name: "Arcade",     sub: "Bold retro style" },
                                    { name: "Original",   sub: "Classic brand art" }
                                ]
                                delegate: ChoiceCard {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    icon: "󰀻"
                                    title: modelData.name
                                    sub: modelData.sub
                                    selected: root.iconTheme.toLowerCase() === modelData.name.toLowerCase()
                                    onClicked: {
                                        root.iconTheme = modelData.name
                                        root.runAction(["set-icons", modelData.name], "Applying " + modelData.name + " icons…")
                                    }
                                }
                            }
                        }
                    }

                    // Night Light Warmth Slider
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 68
                        radius: 14
                        color: colors.alpha(colors.surfaceVariant, 0.28)
                        border.width: 1
                        border.color: colors.alpha(colors.outline, 0.22)

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 4
                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "󰖔  Night Light Warmth"
                                    color: colors.foreground
                                    font.family: colors.fontSans
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: root.nightlightTemp >= 6400 ? "Off (6500K Daylight)" : (root.nightlightTemp + "K Warm")
                                    color: colors.primary
                                    font.family: colors.fontSans
                                    font.pixelSize: 13
                                    font.weight: Font.Bold
                                }
                            }
                            SleekSlider {
                                from: 3000; to: 6500; stepSize: 250
                                value: root.nightlightTemp
                                onMoved: root.nightlightTemp = Math.round(value)
                                onPressedChanged: if (!pressed) root.runAction(["set-nightlight", String(root.nightlightTemp)])
                            }
                        }
                    }

                    // Terminal Frosted Opacity Slider
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 68
                        radius: 14
                        color: colors.alpha(colors.surfaceVariant, 0.28)
                        border.width: 1
                        border.color: colors.alpha(colors.outline, 0.22)

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 4
                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "󰆍  Ghostty Glass Opacity"
                                    color: colors.foreground
                                    font.family: colors.fontSans
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: Math.round(root.ghosttyOpacity * 100) + "%"
                                    color: colors.primary
                                    font.family: colors.fontSans
                                    font.pixelSize: 13
                                    font.weight: Font.Bold
                                }
                            }
                            SleekSlider {
                                from: 0.35; to: 1.0; stepSize: 0.05
                                value: root.ghosttyOpacity
                                onMoved: root.ghosttyOpacity = Math.round(value * 100) / 100
                                onPressedChanged: if (!pressed) root.runAction(["set-opacity", root.ghosttyOpacity.toFixed(2)])
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }

                // ═══════════════════════════════════════════════
                // TAB 2: SIZING & LAYOUT
                // ═══════════════════════════════════════════════
                ColumnLayout {
                    spacing: 16

                    Text {
                        text: "UI & TERMINAL TEXT SIZE PRESETS"
                        color: colors.alpha(colors.foreground, 0.6)
                        font.family: colors.fontSans
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        ChoiceCard {
                            icon: "󰙅"; title: "Compact"; sub: "13pt terminal · 1.0x GTK"
                            selected: root.textPreset === "compact"
                            onClicked: root.runAction(["set-text-preset", "compact"])
                        }
                        ChoiceCard {
                            icon: "󰙆"; title: "Normal"; sub: "14pt terminal · 12pt GTK"
                            selected: root.textPreset === "normal"
                            onClicked: root.runAction(["set-text-preset", "normal"])
                        }
                        ChoiceCard {
                            icon: "󰙇"; title: "Large"; sub: "15pt terminal · 13pt GTK"
                            selected: root.textPreset === "large"
                            onClicked: root.runAction(["set-text-preset", "large"])
                        }
                    }

                    Text {
                        text: "WINDOW LAYOUT MODE"
                        color: colors.alpha(colors.foreground, 0.6)
                        font.family: colors.fontSans
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        ChoiceCard {
                            icon: "󰕰"; title: "Tiling (Dwindle)"; sub: "Auto-arranged glass tiles"
                            selected: root.layoutName === "dwindle"
                            onClicked: root.runAction(["set-layout", "dwindle"])
                        }
                        ChoiceCard {
                            icon: "󰘖"; title: "Scrolling Ribbon"; sub: "Full-height horizontal glide"
                            selected: root.layoutName === "scrolling"
                            onClicked: root.runAction(["set-layout", "scrolling"])
                        }
                        ChoiceCard {
                            icon: "󰖯"; title: "Floating"; sub: "Classic overlapping windows"
                            selected: root.layoutName === "floating"
                            onClicked: root.runAction(["set-layout", "floating"])
                        }
                    }

                    // Quick helpful tip card
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 84
                        radius: 14
                        color: colors.alpha(colors.primary, 0.10)
                        border.width: 1
                        border.color: colors.alpha(colors.primary, 0.25)

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 12
                            Text {
                                text: "󰋼"
                                color: colors.primary
                                font.family: colors.fontSans
                                font.pixelSize: 22
                            }
                            Text {
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                                text: "Tip: Press Super + Shift + F anytime to float/tile just the current window, or Super + K to search all your shortcuts live."
                                color: colors.alpha(colors.foreground, 0.85)
                                font.family: colors.fontSans
                                font.pixelSize: 13
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }

                // ═══════════════════════════════════════════════
                // TAB 3: CARE & DOTFILES SYNC
                // ═══════════════════════════════════════════════
                ColumnLayout {
                    spacing: 14

                    // Live System Status Tiles
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        Repeater {
                            model: [
                                { icon: "󰣇", label: "Omarchy", val: root.omarchyVersion || "4.6" },
                                { icon: "󰋊", label: "Disk Free", val: root.diskFree + " (" + root.diskPct + "% used)" },
                                { icon: "󰊤", label: "KHOJAH/.files", val: root.gitDirty === 0 ? "Synced" : (root.gitDirty + " local changes") }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 86
                                radius: 14
                                color: colors.alpha(colors.surfaceVariant, 0.28)
                                border.width: 1
                                border.color: colors.alpha(colors.outline, 0.22)
                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: modelData.icon + "  " + modelData.label
                                        color: colors.alpha(colors.foreground, 0.65)
                                        font.family: colors.fontSans
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: modelData.val
                                        color: colors.primary
                                        font.family: colors.fontSans
                                        font.pixelSize: 15
                                        font.weight: Font.Bold
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        text: "ONE-CLICK ACTIONS"
                        color: colors.alpha(colors.foreground, 0.6)
                        font.family: colors.fontSans
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        rowSpacing: 12
                        columnSpacing: 12

                        ChoiceCard {
                            icon: "󰚰"; title: "Check Updates"; sub: "Check Arch + Omarchy repos"
                            onClicked: root.runAction(["check-updates"], "Checking for updates…")
                        }
                        ChoiceCard {
                            icon: "󰏗"; title: "Run System Update"; sub: "Opens Omarchy update terminal"
                            onClicked: {
                                root.open = false
                                Quickshell.execDetached(["omarchy-launch-floating-terminal-with-presentation", "omarchy update"])
                            }
                        }
                        ChoiceCard {
                            icon: "󰃢"; title: "Clean Dead Caches"; sub: "Browser, npm, mise & yay caches"
                            onClicked: root.runAction(["clean-caches"], "Cleaning caches…")
                        }
                        ChoiceCard {
                            icon: "󰅟"; title: "Sync & Push Dotfiles"; sub: "Run ~/.files/sync.sh → GitHub"
                            selected: root.gitDirty > 0
                            onClicked: root.runAction(["sync-dotfiles"], "Syncing to KHOJAH/.files…")
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }
        }
    }
}
