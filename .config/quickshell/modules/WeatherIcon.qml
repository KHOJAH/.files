import Quickshell
import QtQuick

// WeatherIcon — Crisp vector Nerd Font weather artwork + smooth QML "life" motion
// (drift, bob, pulse, snow flakes, rain jitter, storm flicker) with zero external SVG deps.
// kind: "clear" | "partly" | "cloud" | "rain" | "snow" | "storm" | "fog"
Item {
    id: root

    property string kind: "cloud"
    property bool animate: true
    property color tint: "#9cc8ff"
    property real tintStrength: 0.0

    readonly property string glyph: {
        switch (kind) {
        case "clear":  return "󰖙"
        case "partly": return "󰖕"
        case "rain":   return "󰖗"
        case "snow":   return "󰖘"
        case "storm":  return "󰖓"
        case "fog":    return "󰖑"
        default:       return "󰖐"
        }
    }

    readonly property color glyphColor: {
        if (root.tintStrength > 0.3) return root.tint
        switch (kind) {
        case "clear":  return "#ffd166"
        case "partly": return "#ffe08a"
        case "rain":   return "#7cc6fe"
        case "snow":   return "#d8f0ff"
        case "storm":  return "#c3a6ff"
        case "fog":    return "#b8c7d9"
        default:       return root.tint
        }
    }

    Item {
        id: mover
        anchors.fill: parent

        Text {
            anchors.centerIn: parent
            text: root.glyph
            color: root.glyphColor
            font.pixelSize: Math.max(16, Math.round(Math.min(parent.width, parent.height) * 0.78))
            renderType: Text.NativeRendering
        }

        // ── snow — slow flake overlay on top of the cloud art ──
        Repeater {
            model: root.kind === "snow" ? 3 : 0
            delegate: Rectangle {
                required property int index
                width: 3.5; height: 3.5; radius: 1.75
                color: "#cfe9ff"
                x: root.width * (0.24 + index * 0.14)
                y: root.height * 0.55
                visible: root.kind === "snow"
                SequentialAnimation on y {
                    running: root.animate; loops: Animation.Infinite
                    PauseAnimation { duration: [0, 600, 1200][index] }
                    NumberAnimation { from: root.height * 0.55; to: root.height * 0.96; duration: [1500, 1700, 1600][index]; easing.type: Easing.InOutSine }
                }
                SequentialAnimation on opacity {
                    running: root.animate; loops: Animation.Infinite
                    PauseAnimation { duration: [0, 600, 1200][index] }
                    NumberAnimation { from: 0; to: 1; duration: 350 }
                    NumberAnimation { from: 1; to: 0; duration: [1150, 1350, 1250][index] }
                }
                SequentialAnimation on x {
                    running: root.animate; loops: Animation.Infinite
                    NumberAnimation { from: x; to: x + 4; duration: 800; easing.type: Easing.InOutSine }
                    NumberAnimation { from: x + 4; to: x; duration: 800; easing.type: Easing.InOutSine }
                }
            }
        }
    }

    // shared life: slow float — all kinds
    SequentialAnimation on y {
        running: root.animate
        loops: Animation.Infinite
        NumberAnimation { from: 0; to: -2.5; duration: 1400; easing.type: Easing.InOutSine }
        NumberAnimation { from: -2.5; to: 0;   duration: 1400; easing.type: Easing.InOutSine }
    }

    // drift side to side — partly / cloud / rain / fog
    SequentialAnimation on x {
        running: root.animate && (root.kind === "partly" || root.kind === "cloud" || root.kind === "rain" || root.kind === "fog")
        loops: Animation.Infinite
        NumberAnimation { from: 0; to: 2.5; duration: 1900; easing.type: Easing.InOutSine }
        NumberAnimation { from: 2.5; to: -2.5; duration: 3800; easing.type: Easing.InOutSine }
        NumberAnimation { from: -2.5; to: 0; duration: 1900; easing.type: Easing.InOutSine }
    }
    // warm pulse — clear / partly
    SequentialAnimation on scale {
        running: root.animate && (root.kind === "clear" || root.kind === "partly")
        loops: Animation.Infinite
        NumberAnimation { from: 1; to: 1.07; duration: 1300; easing.type: Easing.InOutSine }
        NumberAnimation { from: 1.07; to: 1; duration: 1300; easing.type: Easing.InOutSine }
    }
    // rain jitter — fast vibration for falling feel
    SequentialAnimation on y {
        running: root.animate && root.kind === "rain"
        loops: Animation.Infinite
        NumberAnimation { from: 0; to: -0.8; duration: 130; easing.type: Easing.OutQuad }
        NumberAnimation { from: -0.8; to: 0.8; duration: 130; easing.type: Easing.InOutQuad }
        NumberAnimation { from: 0.8; to: 0; duration: 130; easing.type: Easing.InQuad }
    }
    // storm flicker — lightning flash feel over the whole art
    SequentialAnimation on opacity {
        running: root.animate && root.kind === "storm"
        loops: Animation.Infinite
        NumberAnimation { from: 1; to: 0.62; duration: 90 }
        NumberAnimation { from: 0.62; to: 1; duration: 130 }
        PauseAnimation { duration: 900 }
        NumberAnimation { from: 1; to: 0.78; duration: 70 }
        NumberAnimation { from: 0.78; to: 1; duration: 110 }
        PauseAnimation { duration: 2400 }
    }
}
