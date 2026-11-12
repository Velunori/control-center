pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../velunori.core/kit" as V
import "../Model.js" as Model

Item {
    id: root
    required property var backend
    property var bar: null
    property var displayController: null
    property color accent: "#a0ddbf"
    readonly property var audio: backend.snapshot.audio || ({outputs: []})
    readonly property var output: audio.outputs.find(function(row) { return row.name === root.audio.volumeOutput; }) || audio.outputs[0] || ({label: "No audio output", volume: 0})
    implicitHeight: body.implicitHeight
    signal navigate(string page)
    ColumnLayout {
        id: body; width: parent.width; spacing: 16
        RowLayout {
            Text { text: "Sound"; color: "#eeedf3"; font.pixelSize: 16; font.weight: Font.DemiBold }
            Item { Layout.fillWidth: true }
            V.Button { text: "Devices & mixer"; accent: root.accent; implicitHeight: 30; onClicked: root.navigate("audio") }
        }
        MixerRow { Layout.fillWidth: true; entry: root.output; backend: root.backend; accent: root.accent }
        V.Surface {
            Layout.fillWidth: true; implicitHeight: 126
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 14; spacing: 6
                RowLayout {
                    Text { text: root.displayController && root.displayController.selected ? root.displayController.selected : "Display"; color: "#eeedf3"; font.pixelSize: 15; font.weight: Font.DemiBold }
                    Item { Layout.fillWidth: true }
                    V.Button { text: "Arrange & workspaces"; accent: root.accent; implicitHeight: 28; onClicked: root.navigate("displays") }
                }
                Text { text: root.displayController && root.displayController.brightness !== null ? "Brightness · " + root.displayController.brightness + "%" : "Brightness not supported by this display"; color: "#a4a2b1"; font.pixelSize: 12 }
                V.Slider {
                    Layout.fillWidth: true; from: 0; to: 100; stepSize: 1; accent: root.accent
                    enabled: !!root.displayController && root.displayController.brightness !== null
                    value: enabled ? root.displayController.brightness : 0
                    Accessible.name: "Display brightness"
                    onMoved: root.displayController.queueBrightness(value)
                }
            }
        }
        V.Surface {
            Layout.fillWidth: true; implicitHeight: 112
            RowLayout {
                anchors.fill: parent; anchors.margins: 14; spacing: 16
                TrafficGraph { Layout.preferredWidth: 140; Layout.fillHeight: true; samples: root.backend.history; downloadColor: root.accent }
                ColumnLayout {
                    Layout.fillWidth: true
                    Text { text: "↓ " + Model.rate(root.backend.downloadRate); color: root.accent; font.pixelSize: 12 }
                    Text { text: "↑ " + Model.rate(root.backend.uploadRate); color: Model.secondaryAccent(root.accent); font.pixelSize: 12 }
                }
                V.Button { text: "Network"; accent: root.accent; implicitHeight: 30; onClicked: root.navigate("network") }
            }
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#48464f" }
        Text { text: "SESSION MODES"; color: root.accent; font.pixelSize: 11; font.letterSpacing: 2 }
        GridLayout {
            Layout.fillWidth: true; columns: 3; columnSpacing: 10
            Repeater {
                model: [{id: "nightlight", title: "Night light"}, {id: "dnd", title: "Do not disturb"}, {id: "stayAwake", title: "Stay awake"}]
                V.Surface {
                    id: modeCard
                    required property var modelData
                    Layout.fillWidth: true; implicitHeight: 92
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 12; spacing: 8
                        Text { text: modeCard.modelData.title; color: "#eeedf3"; font.pixelSize: 12 }
                        V.Toggle {
                            accent: root.accent
                            checked: root.bar && root.bar.desktopState ? root.bar.desktopState[modeCard.modelData.id] === true : false
                            enabled: root.bar && root.bar.desktopState && root.bar.desktopState[modeCard.modelData.id + "Available"] === true
                            Accessible.name: modeCard.modelData.title
                            onClicked: root.bar.setDesktopToggle(modeCard.modelData.id, checked)
                        }
                    }
                }
            }
        }
    }
}
