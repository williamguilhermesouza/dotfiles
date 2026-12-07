import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

PanelWindow {
    id: bar

    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: 34
    exclusiveZone: 34
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        color: "#e6191b26"
        border.color: "#343849"
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 14

            // Omarchy-inspired launcher affordance; use the local Ubuntu launcher.
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "◆"
                color: "#7aa2f7"
                font.pixelSize: 16
                MouseArea {
                    anchors.fill: parent
                    onClicked: Quickshell.execDetached(["sh", "-lc", "hyprlauncher --toggle || wofi --show drun"])
                }
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Repeater {
                    model: Hyprland.workspaces
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool focused: Hyprland.focusedWorkspace?.id === modelData.id
                        visible: modelData.id > 0
                        width: label.implicitWidth + 16
                        height: 24
                        radius: 5
                        color: focused ? "#7aa2f7" : "#282c3d"

                        Text {
                            id: label
                            anchors.centerIn: parent
                            text: modelData.name || modelData.id.toString()
                            color: parent.focused ? "#161821" : "#c0caf5"
                            font.pixelSize: 12
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: modelData.activate()
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // MPRIS controls are backed by playerctl, which is optional.
            Text {
                id: mediaLabel
                anchors.verticalCenter: parent.verticalCenter
                text: mediaText || ""
                color: "#a9b1d6"
                font.pixelSize: 12
                elide: Text.ElideRight
                width: 280
                property string mediaText: ""
                Process {
                    id: mediaProcess
                    command: ["sh", "-lc", "playerctl metadata --format '{{artist}} — {{title}}' 2>/dev/null | head -c 160"]
                    running: true
                    stdout: SplitParser {
                        onRead: data => mediaLabel.mediaText = data.trim()
                    }
                }
                Timer {
                    interval: 5000
                    running: true
                    repeat: true
                    onTriggered: mediaProcess.running = true
                }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    onClicked: mouse => {
                        const action = mouse.button === Qt.MiddleButton ? "previous" :
                            mouse.button === Qt.RightButton ? "next" : "play-pause";
                        Quickshell.execDetached(["playerctl", action]);
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Text {
                id: networkLabel
                anchors.verticalCenter: parent.verticalCenter
                text: networkText || "NET --"
                color: "#c0caf5"
                font.pixelSize: 12
                property string networkText: ""
                Process {
                    id: networkProcess
                    command: ["sh", "-lc", "nmcli -t -f TYPE,STATE device 2>/dev/null | awk -F: '$2==\"connected\" { if ($1==\"wifi\") {print \"WIFI\"; exit} else if ($1==\"ethernet\") {print \"ETH\"; exit} } END {if (NR==0) print \"NET --\"}'"]
                    running: true
                    stdout: SplitParser {
                        onRead: data => networkLabel.networkText = data.trim()
                    }
                }
                Timer {
                    interval: 15000
                    running: true
                    repeat: true
                    onTriggered: networkProcess.running = true
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: Quickshell.execDetached(["nm-connection-editor"])
                }
            }

            Text {
                id: batteryLabel
                anchors.verticalCenter: parent.verticalCenter
                text: batteryText || "BAT --"
                color: "#c0caf5"
                font.pixelSize: 12
                property string batteryText: ""
                Process {
                    id: batteryProcess
                    command: ["sh", "-lc", "for f in /sys/class/power_supply/BAT*/capacity; do if [ -r \"$f\" ]; then printf \"BAT %s%%\\n\" \"$(cat \"$f\")\"; exit; fi; done; printf 'AC'"]
                    running: true
                    stdout: SplitParser {
                        onRead: data => batteryLabel.batteryText = data.trim()
                    }
                }
                Timer {
                    interval: 30000
                    running: true
                    repeat: true
                    onTriggered: batteryProcess.running = true
                }
            }

            Text {
                id: volumeLabel
                anchors.verticalCenter: parent.verticalCenter
                text: volumeText || "VOL --"
                color: "#c0caf5"
                font.pixelSize: 12
                property string volumeText: ""
                Process {
                    id: volumeProcess
                    command: ["sh", "-lc", "wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null | awk '{printf \"VOL %d%%\\n\", $2*100}'"]
                    running: true
                    stdout: SplitParser {
                        onRead: data => volumeLabel.volumeText = data.trim()
                    }
                }
                Timer {
                    interval: 5000
                    running: true
                    repeat: true
                    onTriggered: volumeProcess.running = true
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: Quickshell.execDetached(["pavucontrol"])
                }
            }

            Text {
                id: clockLabel
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(new Date(), "ddd MMM d  HH:mm")
                color: "#c0caf5"
                font.pixelSize: 12
                Timer {
                    interval: 1000
                    running: true
                    repeat: true
                    onTriggered: clockLabel.text = Qt.formatDateTime(new Date(), "ddd MMM d  HH:mm")
                }
            }
        }
    }
}

