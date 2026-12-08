
import QtQuick
import Quickshell

ShellRoot {
    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData

            screen: modelData
            anchors {
                top: true
                left: true
                right: true
            }

            implicitHeight: 36
            color: "#1e1e2e"

            Text {
                anchors.centerIn: parent
                text: "Hello from Quickshell"
                color: "#cdd6f4"
                font.pixelSize: 14
            }
        }
    }
}

