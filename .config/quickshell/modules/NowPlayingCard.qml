import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects

// NowPlaying hover card — shows the full 1:1 square album cover on hover
// right beneath the Dynamic Island, with title, artist, and progress below it.
PanelWindow {
    id: root

    property var colors
    property bool hovered: false

    property var player: Mpris.players.values.find(function(p){ return p.isPlaying }) || Mpris.players.values[0] || null
    readonly property bool hasPlayer: player !== null
    readonly property bool isPlaying: root.hasPlayer && player.playbackState === MprisPlaybackState.Playing
    readonly property bool open: (root.hovered || cardHover.hovered) && root.hasPlayer
    readonly property string artUrl: root.hasPlayer ? root.hiResArt(root.player.trackArtUrl) : ""

    function hiResArt(u) {
        var s = String(u || "")
        if (s.indexOf("googleusercontent.com") === -1) return s
        return s.replace(/([=&])w\d+-h\d+([-_a-z0-9]*)/gi, "$1w640-h640")
    }

    readonly property real position: root.hasPlayer ? (player.position || 0) : 0
    readonly property real length: root.hasPlayer ? (player.length || 0) : 0
    readonly property real progress: root.length > 0 ? Math.min(1, root.position / root.length) : 0

    Timer {
        interval: 500
        running: root.open
        repeat: true
        triggeredOnStart: true
        onTriggered: root.positionChanged()
    }

    anchors { top: true }
    margins { top: 52 }
    implicitWidth: 244
    implicitHeight: cardCol.implicitHeight + 24
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: root.open
    WlrLayershell.namespace: "qs-nowplaying"

    Rectangle {
        id: card
        anchors.fill: parent
        radius: 18
        color: colors.alpha(colors.background, 0.84)
        border.width: 1
        border.color: colors.alpha(colors.outline, 0.24)

        opacity: root.open ? 1 : 0
        scale: root.open ? 1 : 0.94
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.Bezier; easing.bezierCurve: [0.32, 0.72, 0, 1] } }
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.Bezier; easing.bezierCurve: [0.32, 0.72, 0, 1] } }

        HoverHandler {
            id: cardHover
        }

        ColumnLayout {
            id: cardCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
            spacing: 10

            // Full 1:1 square album cover (220x220)
            Rectangle {
                id: coverBox
                Layout.fillWidth: true
                Layout.preferredWidth: 220
                Layout.preferredHeight: 220
                radius: 13
                color: colors.alpha(colors.surface, 0.55)
                border.width: 1
                border.color: colors.alpha(colors.outline, 0.18)

                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: Rectangle { width: coverBox.width; height: coverBox.height; radius: 13 }
                }

                Image {
                    id: coverImg
                    visible: root.artUrl !== ""
                    anchors.fill: parent
                    source: root.artUrl
                    sourceSize: Qt.size(640, 640)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    mipmap: true
                    smooth: true
                }

                Text {
                    visible: root.artUrl === "" || coverImg.status !== Image.Ready
                    anchors.centerIn: parent
                    text: ""
                    color: colors.primary
                    font.family: colors.fontSans
                    font.pixelSize: 44
                }
            }

            // Track info + progress cleanly below the 1:1 cover
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                Text {
                    Layout.fillWidth: true
                    text: root.hasPlayer ? (player.trackTitle || "Unknown") : ""
                    color: colors.foreground
                    font.family: colors.fontSans
                    font.pixelSize: 13
                    font.weight: Font.Bold
                    wrapMode: Text.Wrap
                }
                Text {
                    Layout.fillWidth: true
                    text: {
                        if (!root.hasPlayer) return ""
                        var a = player.trackArtist
                        return (a && a.length > 0 ? a : "Unknown artist") + "  ·  " + (root.isPlaying ? "Playing" : "Paused")
                    }
                    color: colors.alpha(colors.foreground, 0.62)
                    font.family: colors.fontSans
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
                Rectangle {
                    visible: root.length > 0
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    height: 3
                    radius: 1.5
                    color: colors.alpha(colors.outline, 0.28)
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * root.progress
                        radius: 1.5
                        color: colors.primary
                    }
                }
            }
        }
    }
}
