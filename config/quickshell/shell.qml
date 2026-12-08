import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

ShellRoot {
    id: root

    readonly property color ink: "#e7eaf2"
    readonly property color muted: "#a3abc0"
    readonly property color panel: "#f0141720"
    readonly property color card: "#f01b1f2a"
    readonly property color edge: "#343b4c"
    readonly property color blue: "#91b7ff"
    readonly property color green: "#a8d9b5"
    readonly property color red: "#f28b9b"

    function launch(command) {
        Quickshell.execDetached(["sh", "-lc", command])
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: bar
            required property var modelData
            property var wifiDevice: Networking.devices.values.find(device => device.type === DeviceType.Wifi) || null
            screen: modelData
            anchors { top: true; left: true; right: true }
            implicitHeight: 54
            exclusiveZone: 48
            color: "transparent"

            PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

            Rectangle {
                id: barSurface
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: 7
                width: Math.min(parent.width - 24, 1580)
                height: 40
                radius: 13
                color: root.panel
                border.color: root.edge
                border.width: 1

                // Left zone: preserve the existing launcher and workspace activation.
                Row {
                    id: leftZone
                    anchors.left: parent.left
                    anchors.leftMargin: 11
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Rectangle {
                        width: 30; height: 28; radius: 9
                        color: launcherMouse.containsMouse ? "#343d52" : "transparent"
                        Text { anchors.centerIn: parent; text: "◆"; color: root.blue; font.pixelSize: 15 }
                        MouseArea {
                            id: launcherMouse
                            anchors.fill: parent; hoverEnabled: true
                            onClicked: root.launch("hyprlauncher --toggle || wofi --show drun")
                        }
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3
                        Repeater {
                            model: Hyprland.workspaces
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool focused: Hyprland.focusedWorkspace?.id === modelData.id
                                visible: modelData.id > 0
                                width: wsLabel.implicitWidth + 17
                                height: 26; radius: 8
                                color: focused ? "#344767" : wsMouse.containsMouse ? "#292e3b" : "transparent"
                                Text {
                                    id: wsLabel; anchors.centerIn: parent
                                    text: modelData.name || modelData.id.toString()
                                    color: parent.focused ? root.blue : root.muted
                                    font.pixelSize: 12; font.weight: parent.focused ? Font.DemiBold : Font.Normal
                                }
                                MouseArea { id: wsMouse; anchors.fill: parent; hoverEnabled: true; onClicked: modelData.activate() }
                            }
                        }
                    }
                }

                // Centered clock and weather, independent of the width of either side.
                Row {
                    anchors.centerIn: parent
                    spacing: 5
                    Rectangle {
                        id: clockButton
                        width: clockText.implicitWidth + 20; height: 28; radius: 9
                        color: clockMouse.containsMouse ? "#292e3b" : "transparent"
                        Text {
                            id: clockText
                            anchors.centerIn: parent
                            text: Qt.formatDateTime(new Date(), "dddd  d MMM  ·  HH:mm")
                            color: root.ink; font.pixelSize: 12; font.weight: Font.DemiBold
                            Timer { interval: 1000; running: true; repeat: true; onTriggered: clockText.text = Qt.formatDateTime(new Date(), "dddd  d MMM  ·  HH:mm") }
                        }
                        MouseArea { id: clockMouse; anchors.fill: parent; hoverEnabled: true; onClicked: calendarPopup.visible = !calendarPopup.visible }
                    }
                    Rectangle {
                        id: weatherButton
                        width: weatherText.implicitWidth + 18; height: 28; radius: 9
                        color: weatherMouse.containsMouse ? "#292e3b" : "transparent"
                        Text { id: weatherText; anchors.centerIn: parent; text: weatherValue || "☁  --°"; color: root.muted; font.pixelSize: 12
                            property string weatherValue: ""
                            Process { id: weatherProcess; command: ["sh", "-lc", "~/.config/waybar/scripts/weather.sh 2>/dev/null | jq -r '.text' 2>/dev/null || echo '☁  --°'"]; running: true
                                stdout: SplitParser { onRead: data => weatherText.weatherValue = data.trim() }
                            }
                            Timer { interval: 900000; running: true; repeat: true; onTriggered: weatherProcess.running = true }
                        }
                        MouseArea { id: weatherMouse; anchors.fill: parent; hoverEnabled: true; onClicked: weatherPopup.visible = !weatherPopup.visible }
                    }
                }

                // Right zone follows the Waybar order and uses compact clickable widgets.
                Row {
                    id: rightZone
                    anchors.right: parent.right
                    anchors.rightMargin: 9
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Rectangle {
                        id: mediaButton; width: 28; height: 28; radius: 8
                        color: mediaMouse.containsMouse ? "#292e3b" : "transparent"
                        Text { anchors.centerIn: parent; text: mediaButton.mediaState === "Playing" ? "Ⅱ" : "▶"; color: root.blue; font.pixelSize: 13 }
                        MouseArea { id: mediaMouse; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            onClicked: mouse => root.launch(mouse.button === Qt.MiddleButton ? "playerctl previous" : mouse.button === Qt.RightButton ? "playerctl next" : "playerctl play-pause") }
                        property string mediaState: ""
                        Process { id: mediaProcess; command: ["sh", "-lc", "playerctl status 2>/dev/null || echo Stopped"]; running: true; stdout: SplitParser { onRead: data => mediaButton.mediaState = data.trim() } }
                        Timer { interval: 4000; running: true; repeat: true; onTriggered: mediaProcess.running = true }
                    }

                    Rectangle { id: cpuPill; width: cpuText.implicitWidth + 16; height: 26; radius: 8; color: "#252a36"
                        Text { id: cpuText; anchors.centerIn: parent; text: "CPU --%"; color: root.muted; font.pixelSize: 11
                            Process { id: cpuProcess; command: ["sh", "-lc", "python3 -c 'import time; a=open(\"/proc/stat\").readline().split(); x=list(map(int,a[1:])); idle=x[3]+x[4]; total=sum(x); time.sleep(.12); b=list(map(int,open(\"/proc/stat\").readline().split()[1:])); di=b[3]+b[4]-idle; dt=sum(b)-total; print(\"CPU %d%%\" % (100*(dt-di)//max(dt,1)))'"]; running: true; stdout: SplitParser { onRead: data => cpuText.text = data.trim() } }
                            Timer { interval: 3000; running: true; repeat: true; onTriggered: cpuProcess.running = true }
                        }
                    }
                    Rectangle { id: ramPill; width: ramText.implicitWidth + 16; height: 26; radius: 8; color: "#252a36"
                        Text { id: ramText; anchors.centerIn: parent; text: "RAM --%"; color: root.muted; font.pixelSize: 11
                            Process { id: ramProcess; command: ["sh", "-lc", "free | awk '/Mem:/ {printf \"RAM %d%%\", $3/$2*100}'"]; running: true; stdout: SplitParser { onRead: data => ramText.text = data.trim() } }
                            Timer { interval: 5000; running: true; repeat: true; onTriggered: ramProcess.running = true }
                        }
                    }
                    Rectangle { id: tempPill; width: tempText.implicitWidth + 15; height: 26; radius: 8; color: "#252a36"
                        Text { id: tempText; anchors.centerIn: parent; text: "♨ --°"; color: root.muted; font.pixelSize: 11
                            Process { id: tempProcess; command: ["sh", "-lc", "for f in /sys/class/hwmon/hwmon*/temp*_input; do [ -r \"$f\" ] || continue; n=$(cat \"$f\"); [ \"$n\" -gt 10000 ] && { printf '♨ %d°' $((n/1000)); exit; }; done; printf '♨ --°'"]; running: true; stdout: SplitParser { onRead: data => tempText.text = data.trim() } }
                            Timer { interval: 5000; running: true; repeat: true; onTriggered: tempProcess.running = true }
                        }
                    }

                    Rectangle { id: layoutButton; width: 38; height: 28; radius: 8; color: layoutMouse.containsMouse ? "#292e3b" : "transparent"
                        Text { id: layoutText; anchors.centerIn: parent; text: "EN"; color: root.muted; font.pixelSize: 11; font.weight: Font.DemiBold
                            Process { id: layoutProcess; command: ["sh", "-lc", "hyprctl devices -j | jq -r '([.keyboards[] | select(.main == true) | .active_keymap][0] // [.keyboards[0].active_keymap][0] // \"Keyboard\")' | sed -E 's/.*\\(([^)]*)\\).*/\\1/; s/^(.{3}).*/\\1/' | tr '[:lower:]' '[:upper:]'"]; running: true; stdout: SplitParser { onRead: data => layoutText.text = data.trim() || "—" } }
                            Process { id: layoutCycleProcess; command: ["sh", "-lc", "hyprctl switchxkblayout all next >/dev/null 2>&1; sleep 0.15; hyprctl devices -j | jq -r '([.keyboards[] | select(.main == true) | .active_keymap][0] // [.keyboards[0].active_keymap][0] // \"Keyboard\")' | sed -E 's/.*\\(([^)]*)\\).*/\\1/; s/^(.{3}).*/\\1/' | tr '[:lower:]' '[:upper:]'"]; running: false; stdout: SplitParser { onRead: data => layoutText.text = data.trim() || "—" } }
                            Timer { interval: 1500; running: true; repeat: true; onTriggered: if (!layoutProcess.running) layoutProcess.running = true }
                        }
                        MouseArea { id: layoutMouse; anchors.fill: parent; hoverEnabled: true; onClicked: layoutCycleProcess.running = true }
                    }
                    Rectangle { id: bluetoothButton; width: 30; height: 28; radius: 8; color: btMouse.containsMouse ? "#292e3b" : "transparent"
                        Text { id: btIcon; anchors.centerIn: parent; text: "󰂯"; color: Bluetooth.defaultAdapter?.enabled ? root.blue : "#697184"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16
                        }
                        MouseArea { id: btMouse; anchors.fill: parent; hoverEnabled: true; onClicked: btPopup.visible = !btPopup.visible }
                    }
                    Rectangle { id: wifiButton; width: 30; height: 28; radius: 8; color: wifiMouse.containsMouse ? "#292e3b" : "transparent"
                        Text { id: wifiIcon; anchors.centerIn: parent; text: bar.wifiDevice && bar.wifiDevice.connected ? "󰤨" : Networking.wifiEnabled ? "󰤭" : "󰤮"; color: bar.wifiDevice && bar.wifiDevice.connected ? root.blue : "#697184"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16
                        }
                        MouseArea { id: wifiMouse; anchors.fill: parent; hoverEnabled: true; onClicked: wifiPopup.visible = !wifiPopup.visible }
                    }
                    Rectangle { id: soundButton; width: 34; height: 28; radius: 8; color: soundMouse.containsMouse ? "#292e3b" : "transparent"
                        Text { id: soundText; anchors.centerIn: parent; text: Pipewire.defaultAudioSink?.audio?.muted ? "󰖁" : "󰕾"; color: Pipewire.defaultAudioSink?.audio?.muted ? root.muted : root.ink; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16 }
                        MouseArea { id: soundMouse; anchors.fill: parent; hoverEnabled: true; onClicked: soundPopup.visible = !soundPopup.visible; onWheel: wheel => root.launch(wheel.angleDelta.y > 0 ? "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+" : "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-") }
                    }
                    Rectangle { id: batteryButton; width: 56; height: 28; radius: 8; color: batteryMouse.containsMouse ? "#292e3b" : "transparent"
                        Text { id: batteryText; anchors.centerIn: parent; text: `${UPower.onBattery ? "󰁹" : "󰂄"} ${UPower.displayDevice.ready ? Math.round(UPower.displayDevice.percentage) : "--"}%`; color: !UPower.displayDevice.ready ? root.muted : UPower.displayDevice.percentage < 15 ? root.red : UPower.displayDevice.percentage < 30 ? "#edba86" : root.muted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                        MouseArea { id: batteryMouse; anchors.fill: parent; hoverEnabled: true; onClicked: batteryPopup.visible = !batteryPopup.visible }
                    }
                    Rectangle { id: powerButton; width: 30; height: 28; radius: 8; color: powerMouse.containsMouse ? "#492b38" : "transparent"
                        Text { anchors.centerIn: parent; text: "⏻"; color: root.red; font.pixelSize: 16 }
                        MouseArea { id: powerMouse; anchors.fill: parent; hoverEnabled: true; onClicked: powerPopup.visible = !powerPopup.visible }
                    }
                }
            }

            // All panels are native Quickshell popups anchored to the widget that opened them.
            PopupWindow {
                id: calendarPopup; anchor.item: clockButton; anchor.rect.x: (clockButton.width - width) / 2; anchor.rect.y: clockButton.height; anchor.rect.width: 1; anchor.rect.height: 1; anchor.edges: Edges.Bottom | Edges.Left; anchor.gravity: Edges.Bottom | Edges.Right; anchor.margins.bottom: 14
                width: 300; height: 350; visible: false; grabFocus: true; color: "transparent"
                property int monthOffset: 0
                readonly property var displayedMonth: new Date(new Date().getFullYear(), new Date().getMonth() + monthOffset, 1)
                Rectangle {
                    anchors.fill: parent; radius: 16; color: root.card; border.color: root.edge; border.width: 1
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 18; spacing: 10
                        RowLayout { Layout.fillWidth: true
                            Rectangle { width: 32; height: 30; radius: 9; color: backMonthMouse.containsMouse ? "#343b4c" : "#252a36"
                                Text { anchors.centerIn: parent; text: "‹"; color: root.ink; font.pixelSize: 21 }
                                MouseArea { id: backMonthMouse; anchors.fill: parent; hoverEnabled: true; onClicked: calendarPopup.monthOffset -= 1 }
                            }
                            Text { text: Qt.formatDate(calendarPopup.displayedMonth, "MMMM yyyy"); color: root.ink; font.pixelSize: 17; font.weight: Font.DemiBold; horizontalAlignment: Text.AlignHCenter; Layout.fillWidth: true }
                            Rectangle { width: 32; height: 30; radius: 9; color: nextMonthMouse.containsMouse ? "#343b4c" : "#252a36"
                                Text { anchors.centerIn: parent; text: "›"; color: root.ink; font.pixelSize: 21 }
                                MouseArea { id: nextMonthMouse; anchors.fill: parent; hoverEnabled: true; onClicked: calendarPopup.monthOffset += 1 }
                            }
                        }
                        RowLayout { Layout.fillWidth: true
                            Rectangle { Layout.fillWidth: true; height: 27; radius: 8; color: "#29384b"
                                Text { anchors.centerIn: parent; text: "Today"; color: root.blue; font.pixelSize: 11; font.weight: Font.DemiBold }
                                MouseArea { anchors.fill: parent; onClicked: calendarPopup.monthOffset = 0 }
                            }
                        }
                        RowLayout { Layout.fillWidth: true; spacing: 0
                            Repeater { model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                                Text { required property string modelData; text: modelData; color: root.muted; font.pixelSize: 11; horizontalAlignment: Text.AlignHCenter; Layout.fillWidth: true }
                            }
                        }
                        GridLayout {
                            id: monthGrid; Layout.fillWidth: true; Layout.fillHeight: true; columns: 7; rowSpacing: 5; columnSpacing: 2
                            property var today: new Date()
                            property var firstDay: calendarPopup.displayedMonth
                            property bool isCurrentMonth: today.getFullYear() === firstDay.getFullYear() && today.getMonth() === firstDay.getMonth()
                            property int offset: (firstDay.getDay() + 6) % 7
                            property int days: new Date(firstDay.getFullYear(), firstDay.getMonth() + 1, 0).getDate()
                            Repeater { model: monthGrid.offset; Item { required property int index; Layout.fillWidth: true; Layout.preferredHeight: 28 } }
                            Repeater { model: monthGrid.days
                                Rectangle {
                                    required property int index
                                    readonly property int day: index + 1
                                    Layout.fillWidth: true; Layout.preferredHeight: 28; radius: 8
                                    color: monthGrid.isCurrentMonth && day === monthGrid.today.getDate() ? "#344767" : "transparent"
                                    Text { anchors.centerIn: parent; text: parent.day; color: monthGrid.isCurrentMonth && parent.day === monthGrid.today.getDate() ? root.blue : root.ink; font.pixelSize: 12; font.weight: monthGrid.isCurrentMonth && parent.day === monthGrid.today.getDate() ? Font.Bold : Font.Normal }
                                }
                            }
                        }
                    }
                }
            }

            PopupWindow {
                id: weatherPopup; anchor.item: weatherButton; anchor.rect.x: (weatherButton.width - width) / 2; anchor.rect.y: weatherButton.height; anchor.rect.width: 1; anchor.rect.height: 1; anchor.edges: Edges.Bottom | Edges.Left; anchor.gravity: Edges.Bottom | Edges.Right; anchor.margins.bottom: 14
                width: 330; height: 350; visible: false; grabFocus: true; color: "transparent"
                Rectangle { anchors.fill: parent; radius: 16; color: root.card; border.color: root.edge
                    ColumnLayout { anchors.fill: parent; anchors.margins: 17; spacing: 8
                        RowLayout { Layout.fillWidth: true
                            ColumnLayout { Layout.fillWidth: true; spacing: 2
                                Text { text: "Weather"; color: root.ink; font.pixelSize: 16; font.weight: Font.DemiBold }
                                Text { text: "Praia Seca"; color: root.muted; font.pixelSize: 10 }
                            }
                            Text { text: weatherDetailText.currentWeather || "--°C"; color: root.blue; font.pixelSize: 23; font.weight: Font.DemiBold }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: root.edge }
                        Text { text: "5-DAY FORECAST"; color: root.muted; font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 1 }
                        ListView {
                            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4
                            model: weatherDetailText.forecastDays
                            delegate: Rectangle {
                                required property var modelData
                                width: ListView.view.width; height: 38; radius: 9; color: "#252a36"
                                RowLayout { anchors.fill: parent; anchors.leftMargin: 11; anchors.rightMargin: 11; spacing: 8
                                    Text { text: modelData.day; color: root.ink; font.pixelSize: 11; font.weight: Font.DemiBold; Layout.preferredWidth: 43 }
                                    Text { text: weatherDetailText.weatherGlyph(modelData.code); color: root.blue; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16; Layout.preferredWidth: 22; horizontalAlignment: Text.AlignHCenter }
                                    Text { text: weatherDetailText.weatherName(modelData.code); color: root.muted; font.pixelSize: 10; elide: Text.ElideRight; Layout.fillWidth: true }
                                    Text { text: `${modelData.low}°`; color: root.muted; font.pixelSize: 11 }
                                    Text { text: `${modelData.high}°`; color: root.ink; font.pixelSize: 11; font.weight: Font.DemiBold }
                                }
                            }
                        }
                        Text { visible: weatherDetailText.forecastDays.length === 0; text: "Forecast is loading…"; color: root.muted; font.pixelSize: 10; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter }
                        Text { text: "Weather data from Open-Meteo"; color: root.muted; font.pixelSize: 9; Layout.fillWidth: true }
                        Item {
                            id: weatherDetailText
                            property string currentWeather: ""
                            property var forecastDays: []
                            function weatherName(code) {
                                if (code === 0) return "Clear"
                                if (code <= 3) return "Cloudy"
                                if (code <= 48) return "Fog"
                                if (code <= 57) return "Drizzle"
                                if (code <= 67 || (code >= 80 && code <= 82)) return "Rain"
                                if (code <= 77 || (code >= 85 && code <= 86)) return "Snow"
                                if (code >= 95) return "Storm"
                                return "Variable"
                            }
                            function weatherGlyph(code) {
                                if (code === 0) return "󰖙"
                                if (code <= 3) return "󰖕"
                                if (code <= 48) return "󰖑"
                                if (code <= 57) return "󰖗"
                                if (code <= 67 || (code >= 80 && code <= 82)) return "󰖖"
                                if (code <= 77 || (code >= 85 && code <= 86)) return "󰖘"
                                if (code >= 95) return "󰖓"
                                return "󰖐"
                            }
                            Process {
                                id: weatherDetail
                                command: ["sh", "-lc", "~/.config/waybar/scripts/weather.sh >/dev/null 2>&1; jq -r '\"CURRENT|\\(.current.temperature_2m|round)°C\\t\\(.current.weather_code)\", (range(0; .daily.time|length) as $i | [(.daily.time[$i] | strptime(\"%Y-%m-%d\") | strftime(\"%a\")), (.daily.temperature_2m_min[$i] | round), (.daily.temperature_2m_max[$i] | round), .daily.weather_code[$i]] | @tsv)' ~/.cache/waybar/weather.json 2>/dev/null || echo 'CURRENT|Weather is unavailable'"]
                                running: false
                                stdout: SplitParser {
                                    onRead: data => {
                                        const fields = data.split("\t")
                                        if (fields[0].startsWith("CURRENT|")) weatherDetailText.currentWeather = fields[0].slice(8)
                                        else if (fields.length >= 4) weatherDetailText.forecastDays = [...weatherDetailText.forecastDays, { day: fields[0], low: Number(fields[1]), high: Number(fields[2]), code: Number(fields[3]) }]
                                    }
                                }
                            }
                        }
                    }
                }
                Connections { target: weatherPopup; function onVisibleChanged() { if (weatherPopup.visible) { weatherDetailText.currentWeather = ""; weatherDetailText.forecastDays = []; weatherDetail.running = true } } }
            }

            PopupWindow {
                id: btPopup; anchor.item: bluetoothButton; anchor.rect.x: (bluetoothButton.width - width) / 2; anchor.rect.y: bluetoothButton.height; anchor.rect.width: 1; anchor.rect.height: 1; anchor.edges: Edges.Bottom | Edges.Left; anchor.gravity: Edges.Bottom | Edges.Right; anchor.margins.bottom: 14
                width: 310; height: 286; visible: false; grabFocus: true; color: "transparent"
                Rectangle { anchors.fill: parent; radius: 16; color: root.card; border.color: root.edge
                    ColumnLayout { anchors.fill: parent; anchors.margins: 16; spacing: 10
                        RowLayout { Layout.fillWidth: true
                            ColumnLayout { Layout.fillWidth: true; spacing: 2
                                Text { text: "Bluetooth"; color: root.ink; font.pixelSize: 16; font.weight: Font.DemiBold }
                                Text { text: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.name : "No adapter available"; color: root.muted; font.pixelSize: 11 }
                            }
                            Rectangle { width: 46; height: 26; radius: 13; color: Bluetooth.defaultAdapter?.enabled ? "#5275a5" : "#3a3f4b"
                                Rectangle { x: Bluetooth.defaultAdapter?.enabled ? 23 : 3; y: 3; width: 20; height: 20; radius: 10; color: "#f3f5fa"; Behavior on x { NumberAnimation { duration: 140 } } }
                                MouseArea { anchors.fill: parent; enabled: Bluetooth.defaultAdapter !== null; onClicked: Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled }
                            }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: root.edge }
                        Text { text: "CONNECTED DEVICES"; color: root.muted; font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 1 }
                        Text { visible: Bluetooth.devices.values.length === 0; Layout.fillWidth: true; Layout.fillHeight: true; text: Bluetooth.defaultAdapter?.enabled ? "No connected devices" : "Turn Bluetooth on to use devices"; color: root.muted; font.pixelSize: 12; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; wrapMode: Text.WordWrap }
                        ListView {
                            visible: Bluetooth.devices.values.length > 0; Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 5
                            model: Bluetooth.devices
                            delegate: Rectangle {
                                required property var modelData
                                width: ListView.view.width; height: 48; radius: 10; color: "#252a36"
                                RowLayout { anchors.fill: parent; anchors.leftMargin: 11; anchors.rightMargin: 8; spacing: 8
                                    Text { text: "󰂯"; color: root.blue; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16 }
                                    ColumnLayout { Layout.fillWidth: true; spacing: 1
                                        Text { text: modelData.name || modelData.deviceName; color: root.ink; font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true }
                                        Text { text: modelData.batteryAvailable ? `Connected · ${Math.round(modelData.battery * 100)}%` : "Connected"; color: root.muted; font.pixelSize: 10 }
                                    }
                                    Rectangle { width: 82; height: 30; radius: 8; color: "#3b303b"
                                        Text { anchors.centerIn: parent; text: "Disconnect"; color: root.red; font.pixelSize: 10 }
                                        MouseArea { anchors.fill: parent; onClicked: modelData.disconnect() }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            PopupWindow {
                id: wifiPopup; anchor.item: wifiButton; anchor.rect.x: (wifiButton.width - width) / 2; anchor.rect.y: wifiButton.height; anchor.rect.width: 1; anchor.rect.height: 1; anchor.edges: Edges.Bottom | Edges.Left; anchor.gravity: Edges.Bottom | Edges.Right; anchor.margins.bottom: 14
                width: 340; height: 390; visible: false; grabFocus: true; color: "transparent"
                property var selectedWifiNetwork: null
                property string connectionMessage: ""
                Timer { id: wifiScanTimer; interval: 9000; onTriggered: if (bar.wifiDevice) bar.wifiDevice.scannerEnabled = false }
                Rectangle { anchors.fill: parent; radius: 16; color: root.card; border.color: root.edge
                    ColumnLayout { anchors.fill: parent; anchors.margins: 16; spacing: 9
                        RowLayout { Layout.fillWidth: true
                            ColumnLayout { Layout.fillWidth: true; spacing: 2
                                Text { text: "Wi-Fi"; color: root.ink; font.pixelSize: 16; font.weight: Font.DemiBold }
                                Text { text: bar.wifiDevice?.connected ? "Connected to " + (bar.wifiDevice.networks.values.find(network => network.connected)?.name || "network") : "Choose a network"; color: root.muted; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
                            }
                            Rectangle { width: 46; height: 26; radius: 13; color: Networking.wifiEnabled ? "#5275a5" : "#3a3f4b"
                                Rectangle { x: Networking.wifiEnabled ? 23 : 3; y: 3; width: 20; height: 20; radius: 10; color: "#f3f5fa"; Behavior on x { NumberAnimation { duration: 140 } } }
                                MouseArea { anchors.fill: parent; onClicked: Networking.wifiEnabled = !Networking.wifiEnabled }
                            }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: root.edge }
                        RowLayout { Layout.fillWidth: true
                            Text { text: "AVAILABLE NETWORKS"; color: root.muted; font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 1; Layout.fillWidth: true }
                            Rectangle { width: 66; height: 27; radius: 8; color: "#30384a"; Text { anchors.centerIn: parent; text: bar.wifiDevice?.scannerEnabled ? "Scanning…" : "Scan"; color: root.blue; font.pixelSize: 10 }
                                MouseArea { anchors.fill: parent; enabled: bar.wifiDevice !== null; onClicked: { bar.wifiDevice.scannerEnabled = true; wifiScanTimer.restart() } }
                            }
                        }
                        Text { visible: !Networking.wifiEnabled; Layout.fillWidth: true; Layout.fillHeight: true; text: "Wi-Fi is turned off"; color: root.muted; font.pixelSize: 12; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                        Text { visible: Networking.wifiEnabled && !bar.wifiDevice; Layout.fillWidth: true; Layout.fillHeight: true; text: "No Wi-Fi adapter is available"; color: root.muted; font.pixelSize: 12; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                        ListView {
                            visible: Networking.wifiEnabled && bar.wifiDevice !== null
                            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 5
                            model: bar.wifiDevice ? [...bar.wifiDevice.networks.values].sort((a, b) => a.connected ? -1 : b.connected ? 1 : b.signalStrength - a.signalStrength) : []
                            delegate: Rectangle {
                                required property var modelData
                                width: ListView.view.width; height: 50; radius: 10; color: modelData.connected ? "#29384b" : "#252a36"
                                RowLayout { anchors.fill: parent; anchors.leftMargin: 11; anchors.rightMargin: 8; spacing: 8
                                    Text { text: modelData.connected ? "󰤨" : modelData.signalStrength > 0.55 ? "󰤢" : modelData.signalStrength > 0.25 ? "󰤟" : "󰤯"; color: modelData.connected ? root.blue : root.muted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16 }
                                    ColumnLayout { Layout.fillWidth: true; spacing: 1
                                        Text { text: modelData.name || "Hidden network"; color: root.ink; font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true }
                                        Text { text: `${Math.round(modelData.signalStrength * 100)}% signal · ${WifiSecurityType.toString(modelData.security)}`; color: root.muted; font.pixelSize: 9; elide: Text.ElideRight; Layout.fillWidth: true }
                                    }
                                    Rectangle { width: 76; height: 30; radius: 8; color: modelData.connected ? "#3b303b" : "#344767"
                                        Text { anchors.centerIn: parent; text: modelData.connected ? "Disconnect" : "Connect"; color: modelData.connected ? root.red : root.blue; font.pixelSize: 10 }
                                        MouseArea { anchors.fill: parent; onClicked: {
                                            if (modelData.connected) { modelData.disconnect(); wifiPopup.connectionMessage = "Disconnected from " + modelData.name }
                                            else if (modelData.known || modelData.security === WifiSecurityType.Open || modelData.security === WifiSecurityType.Owe) { modelData.connect(); wifiPopup.connectionMessage = "Connecting to " + modelData.name }
                                            else { wifiPopup.selectedWifiNetwork = modelData; wifiPopup.connectionMessage = "Enter the password for " + modelData.name }
                                        } }
                                    }
                                }
                            }
                        }
                        Text { visible: Networking.wifiEnabled && bar.wifiDevice !== null && bar.wifiDevice.networks.values.length === 0; Layout.fillWidth: true; text: "No networks found. Tap Scan to search again."; color: root.muted; font.pixelSize: 11; horizontalAlignment: Text.AlignHCenter }
                        RowLayout { visible: wifiPopup.selectedWifiNetwork !== null; Layout.fillWidth: true; spacing: 6
                            TextField { id: wifiPassword; Layout.fillWidth: true; placeholderText: "Wi-Fi password"; echoMode: TextInput.Password; selectByMouse: true }
                            Rectangle { width: 72; height: 38; radius: 9; color: "#344767"; Text { anchors.centerIn: parent; text: "Join"; color: root.blue; font.pixelSize: 11; font.weight: Font.DemiBold }
                                MouseArea { anchors.fill: parent; onClicked: {
                                    if (wifiPopup.selectedWifiNetwork) wifiPopup.selectedWifiNetwork.connectWithPsk(wifiPassword.text)
                                    wifiPassword.text = ""; wifiPopup.selectedWifiNetwork = null; wifiPopup.connectionMessage = "Connecting…"
                                } }
                            }
                        }
                        Text { visible: wifiPopup.connectionMessage !== ""; text: wifiPopup.connectionMessage; color: root.muted; font.pixelSize: 10; Layout.fillWidth: true; elide: Text.ElideRight }
                    }
                }
                Connections { target: wifiPopup; function onVisibleChanged() { if (wifiPopup.visible && bar.wifiDevice) { bar.wifiDevice.scannerEnabled = true; wifiScanTimer.restart() } else wifiScanTimer.stop() } }
            }

            PopupWindow {
                id: soundPopup; anchor.item: soundButton; anchor.rect.x: (soundButton.width - width) / 2; anchor.rect.y: soundButton.height; anchor.rect.width: 1; anchor.rect.height: 1; anchor.edges: Edges.Bottom | Edges.Left; anchor.gravity: Edges.Bottom | Edges.Right; anchor.margins.bottom: 14
                width: 310; height: 190; visible: false; grabFocus: true; color: "transparent"
                Rectangle { anchors.fill: parent; radius: 16; color: root.card; border.color: root.edge
                    ColumnLayout { anchors.fill: parent; anchors.margins: 17; spacing: 12
                        RowLayout { Layout.fillWidth: true
                            ColumnLayout { Layout.fillWidth: true; spacing: 2
                                Text { text: "Sound"; color: root.ink; font.pixelSize: 16; font.weight: Font.DemiBold }
                                Text { text: Pipewire.defaultAudioSink?.description || "No audio output"; color: root.muted; font.pixelSize: 10; elide: Text.ElideRight; Layout.fillWidth: true }
                            }
                            Rectangle { width: 70; height: 30; radius: 9; color: "#30384a"; Text { anchors.centerIn: parent; text: Pipewire.defaultAudioSink?.audio?.muted ? "Unmute" : "Mute"; color: root.ink; font.pixelSize: 11 }
                                MouseArea { anchors.fill: parent; enabled: Pipewire.defaultAudioSink !== null; onClicked: Pipewire.defaultAudioSink.audio.muted = !Pipewire.defaultAudioSink.audio.muted }
                            }
                        }
                        RowLayout { Layout.fillWidth: true; spacing: 10
                            Text { text: "󰕾"; color: root.blue; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 17 }
                            Slider { id: volumeSlider; Layout.fillWidth: true; from: 0; to: 1.25; stepSize: 0.01; enabled: Pipewire.defaultAudioSink !== null; value: Pipewire.defaultAudioSink?.audio?.volume ?? 0; onMoved: if (Pipewire.defaultAudioSink) Pipewire.defaultAudioSink.audio.volume = value }
                            Text { text: `${Math.round(volumeSlider.value * 100)}%`; color: root.ink; font.pixelSize: 11; Layout.preferredWidth: 35; horizontalAlignment: Text.AlignRight }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: root.edge }
                        Text { text: "Drag the slider or use the mouse wheel over the sound icon."; color: root.muted; font.pixelSize: 10; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    }
                }
            }

            PopupWindow {
                id: batteryPopup; anchor.item: batteryButton; anchor.rect.x: (batteryButton.width - width) / 2; anchor.rect.y: batteryButton.height; anchor.rect.width: 1; anchor.rect.height: 1; anchor.edges: Edges.Bottom | Edges.Left; anchor.gravity: Edges.Bottom | Edges.Right; anchor.margins.bottom: 14
                width: 300; height: 228; visible: false; grabFocus: true; color: "transparent"
                property real brightnessPercent: 0
                property bool brightnessAvailable: false
                Process {
                    id: brightnessRead
                    command: ["sh", "-lc", "cur=$(brightnessctl get 2>/dev/null) || exit 0; max=$(brightnessctl max 2>/dev/null) || exit 0; awk -v c=\"$cur\" -v m=\"$max\" 'BEGIN { if (m > 0) printf \"%.0f\\n\", c * 100 / m }'"]
                    running: true
                    stdout: SplitParser { onRead: data => { const value = Number(data.trim()); if (Number.isFinite(value)) { batteryPopup.brightnessPercent = Math.max(0, Math.min(100, value)); batteryPopup.brightnessAvailable = true } } }
                }
                Timer { id: brightnessWrite; interval: 120; onTriggered: root.launch("brightnessctl set " + Math.round(brightnessSlider.value) + "%") }
                Timer { interval: 2000; running: batteryPopup.visible; repeat: true; onTriggered: if (!brightnessRead.running) brightnessRead.running = true }
                Rectangle { anchors.fill: parent; radius: 16; color: root.card; border.color: root.edge
                    ColumnLayout { anchors.fill: parent; anchors.margins: 16; spacing: 7
                        Text { text: "Battery"; color: root.ink; font.pixelSize: 16; font.weight: Font.DemiBold }
                        Text { text: UPower.displayDevice.ready ? `${Math.round(UPower.displayDevice.percentage)}% · ${UPowerDeviceState.toString(UPower.displayDevice.state)}` : "Reading battery status…"; color: root.ink; font.pixelSize: 13 }
                        Text { text: UPower.onBattery ? `About ${Math.round(UPower.displayDevice.timeToEmpty / 60)} min remaining` : UPower.displayDevice.timeToFull > 0 ? `About ${Math.round(UPower.displayDevice.timeToFull / 60)} min until charged` : "Connected to power"; color: root.muted; font.pixelSize: 11 }
                        Text { text: UPower.displayDevice.changeRate > 0 ? `Charging at ${UPower.displayDevice.changeRate.toFixed(1)} W` : UPower.onBattery ? `Using ${Math.abs(UPower.displayDevice.changeRate).toFixed(1)} W` : "Power status from UPower"; color: root.muted; font.pixelSize: 11 }
                        Rectangle { Layout.fillWidth: true; height: 1; color: root.edge; Layout.topMargin: 2; Layout.bottomMargin: 2 }
                        RowLayout { Layout.fillWidth: true
                            Text { text: "Screen brightness"; color: root.ink; font.pixelSize: 12; font.weight: Font.DemiBold; Layout.fillWidth: true }
                            Text { text: batteryPopup.brightnessAvailable ? `${Math.round(batteryPopup.brightnessPercent)}%` : "Unavailable"; color: root.blue; font.pixelSize: 11 }
                        }
                        Slider {
                            id: brightnessSlider
                            Layout.fillWidth: true
                            from: 0; to: 100; stepSize: 1
                            enabled: batteryPopup.brightnessAvailable
                            value: batteryPopup.brightnessPercent
                            onMoved: {
                                batteryPopup.brightnessPercent = value
                                brightnessWrite.restart()
                            }
                        }
                        Text { text: "Adjust the display backlight"; color: root.muted; font.pixelSize: 10 }
                    }
                }
            }

            PopupWindow {
                id: powerPopup; anchor.item: powerButton; anchor.rect.x: (powerButton.width - width) / 2; anchor.rect.y: powerButton.height; anchor.rect.width: 1; anchor.rect.height: 1; anchor.edges: Edges.Bottom | Edges.Left; anchor.gravity: Edges.Bottom | Edges.Right; anchor.margins.bottom: 14
                width: 230; height: 220; visible: false; grabFocus: true; color: "transparent"
                property string pendingPower: ""
                Rectangle { anchors.fill: parent; radius: 16; color: root.card; border.color: root.edge
                    ColumnLayout { anchors.fill: parent; anchors.margins: 15; spacing: 6
                        Text { text: powerPopup.pendingPower === "" ? "Power" : "Confirm " + powerPopup.pendingPower.toLowerCase() + "?"; color: root.ink; font.pixelSize: 16; font.weight: Font.DemiBold; Layout.bottomMargin: 3 }
                        Repeater { model: [ ["Lock", "loginctl lock-session"], ["Suspend", "systemctl suspend"], ["Restart", "systemctl reboot"], ["Shut down", "systemctl poweroff"] ]
                            delegate: Rectangle { required property var modelData; Layout.fillWidth: true; height: 34; radius: 8; color: powerActionMouse.containsMouse ? "#343b4c" : "transparent"
                                Text { anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: modelData[0]; color: modelData[0] === "Shut down" ? root.red : root.ink; font.pixelSize: 12 }
                                visible: powerPopup.pendingPower === ""
                                MouseArea { id: powerActionMouse; anchors.fill: parent; hoverEnabled: true; onClicked: {
                                    if (modelData[0] === "Restart" || modelData[0] === "Shut down") powerPopup.pendingPower = modelData[0]
                                    else { root.launch(modelData[1]); powerPopup.visible = false }
                                } }
                            }
                        }
                        RowLayout { visible: powerPopup.pendingPower !== ""; Layout.fillWidth: true; spacing: 8
                            Rectangle { Layout.fillWidth: true; height: 36; radius: 9; color: "#492b38"; Text { anchors.centerIn: parent; text: "Confirm"; color: root.red; font.pixelSize: 12; font.weight: Font.DemiBold } MouseArea { anchors.fill: parent; onClicked: { root.launch(powerPopup.pendingPower === "Restart" ? "systemctl reboot" : "systemctl poweroff"); powerPopup.pendingPower = ""; powerPopup.visible = false } } }
                            Rectangle { Layout.fillWidth: true; height: 36; radius: 9; color: "#30384a"; Text { anchors.centerIn: parent; text: "Cancel"; color: root.ink; font.pixelSize: 12 } MouseArea { anchors.fill: parent; onClicked: powerPopup.pendingPower = "" } }
                        }
                    }
                }
            }
        }
    }
}
