import Quickshell
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects

// NowPlaying — sleek adaptive media cluster inside the Dynamic Island.
// Fixed theme palette (no per-song color tinting); collapses completely when idle.
Item {
    id: root
    property var colors
    signal hoverChanged(bool hovered)

    property var player: Mpris.players.values.find(function(p){ return p.isPlaying }) || Mpris.players.values[0] || null
    readonly property bool hasPlayer: player !== null
    readonly property bool isPlaying: hasPlayer && player.playbackState === MprisPlaybackState.Playing
    readonly property string artUrl: hasPlayer ? (player.trackArtUrl || "") : ""

    implicitWidth: hasPlayer ? row.implicitWidth : 0
    implicitHeight: 26

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 8

        // Compact 22x22 rounded album art thumbnail
        Rectangle {
            id: artFrame
            visible: root.hasPlayer && root.artUrl !== ""
            width: 22; height: 22; radius: 6
            color: colors.alpha(colors.surface, 0.5)
            border.width: 1
            border.color: colors.alpha(colors.outline, 0.2)
            layer.enabled: true
            layer.effect: OpacityMask {
                maskSource: Rectangle { width: artFrame.width; height: artFrame.height; radius: artFrame.radius }
            }
            Image {
                anchors.fill: parent
                source: root.artUrl
                fillMode: Image.PreserveAspectCrop
                smooth: true
                mipmap: true
                asynchronous: true
            }
        }
        Rectangle {
            visible: root.hasPlayer && root.artUrl === ""
            width: 22; height: 22; radius: 6
            color: colors.alpha(colors.surface, 0.5)
            border.width: 1
            border.color: colors.alpha(colors.outline, 0.2)
            Text {
                anchors.centerIn: parent
                text: ""
                color: colors.primary
                font.family: colors.fontSans
                font.pixelSize: 11
            }
        }

        // Full track title — Dynamic Island smoothly adapts its width to fit
        Text {
            visible: root.hasPlayer
            text: root.hasPlayer ? (player.trackTitle || "Unknown") : ""
            color: colors.foreground
            font.family: colors.fontSans
            font.pixelSize: 12
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            Layout.maximumWidth: 520
        }

        // Subtle 4-bar theme-colored equalizer
        Row {
            id: visRow
            visible: root.hasPlayer
            spacing: 2
            Layout.alignment: Qt.AlignVCenter
            Repeater {
                model: 4
                delegate: Rectangle {
                    id: eqBar
                    required property int index
                    width: 2
                    radius: 1
                    anchors.bottom: parent.bottom
                    color: colors.primary
                    opacity: root.isPlaying ? (0.65 + index * 0.08) : 0.35
                    height: root.isPlaying ? 7 : 3
                    Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    Timer {
                        interval: 130 + eqBar.index * 27
                        running: root.isPlaying
                        repeat: true
                        triggeredOnStart: true
                        onTriggered: eqBar.height = 3 + Math.random() * 9
                    }
                }
            }
        }

        // Compact transport controls
        RowLayout {
            visible: root.hasPlayer
            spacing: 2
            Rectangle {
                width: 20; height: 20; radius: 10
                color: prevMa.containsMouse ? colors.alpha(colors.foreground, 0.12) : "transparent"
                scale: prevMa.containsMouse ? 1.1 : 1
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Text { anchors.centerIn: parent; text: "󰒮"; color: colors.alpha(colors.foreground, 0.85); font.family: colors.fontSans; font.pixelSize: 11 }
                MouseArea { id: prevMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.hasPlayer && root.player.canGoPrevious) root.player.previous() }
            }
            Rectangle {
                width: 22; height: 22; radius: 11
                color: playMa.containsMouse ? colors.primary : colors.alpha(colors.primary, 0.16)
                border.width: 1
                border.color: playMa.containsMouse ? colors.primary : colors.alpha(colors.primary, 0.32)
                scale: playMa.containsMouse ? 1.08 : 1
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Text { anchors.centerIn: parent; text: root.isPlaying ? "󰏤" : "󰐊"; color: playMa.containsMouse ? colors.background : colors.primary; font.family: colors.fontSans; font.pixelSize: 11 }
                MouseArea { id: playMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.hasPlayer && root.player.canTogglePlaying) root.player.togglePlaying() }
            }
            Rectangle {
                width: 20; height: 20; radius: 10
                color: nextMa.containsMouse ? colors.alpha(colors.foreground, 0.12) : "transparent"
                scale: nextMa.containsMouse ? 1.1 : 1
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Text { anchors.centerIn: parent; text: "󰒭"; color: colors.alpha(colors.foreground, 0.85); font.family: colors.fontSans; font.pixelSize: 11 }
                MouseArea { id: nextMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.hasPlayer && root.player.canGoNext) root.player.next() }
            }
        }
    }

    // Hover-only catcher behind controls so transport clicks pass straight through
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        onContainsMouseChanged: root.hoverChanged(containsMouse)
    }
}
