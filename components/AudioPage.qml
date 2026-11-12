pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../velunori.core/kit" as V

Item {
    id: root
    required property var backend
    property color accent: "#a0ddbf"
    readonly property var audio: backend.snapshot.audio || {outputs: [], inputs: [], streams: []}
    implicitHeight: body.implicitHeight
    ColumnLayout {
        id: body; width: parent.width; spacing: 12
        Text { text: "Sound devices & mixer"; color: "#eeedf3"; font.pixelSize: 18; font.weight: Font.DemiBold }
        Text { text: "OUTPUT"; color: root.accent; font.pixelSize: 11; font.letterSpacing: 2 }
        Repeater {
            model: root.audio.outputs
            ColumnLayout {
                id: outputRow
                required property var modelData
                Layout.fillWidth: true; spacing: 5
                RowLayout {
                    Layout.fillWidth: true; spacing: 12
                    Text {
                        Layout.fillWidth: true; text: outputRow.modelData.label
                        color: "#eeedf3"; font.pixelSize: 13; wrapMode: Text.WordWrap
                    }
                    V.Button {
                        text: root.audio.defaultOutput === outputRow.modelData.name ? "Selected" : "Use device"
                        primary: root.audio.defaultOutput === outputRow.modelData.name
                        enabled: root.audio.defaultOutput !== outputRow.modelData.name
                        accent: root.accent; implicitHeight: 32; implicitWidth: 100
                        onClicked: root.backend.perform({kind: "default-output", target: outputRow.modelData.name})
                    }
                }
                MixerRow { Layout.fillWidth: true; entry: outputRow.modelData; backend: root.backend; category: "output"; accent: root.accent }
            }
        }
        Text { visible: root.audio.outputs.length === 0; text: "No output devices available"; color: "#a4a2b1"; font.pixelSize: 12 }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#48464f" }
        Text { text: "INPUT"; color: root.accent; font.pixelSize: 11; font.letterSpacing: 2 }
        Repeater {
            model: root.audio.inputs
            ColumnLayout {
                id: inputRow
                required property var modelData
                Layout.fillWidth: true; spacing: 5
                RowLayout {
                    Layout.fillWidth: true; spacing: 12
                    Text {
                        Layout.fillWidth: true; text: inputRow.modelData.label
                        color: "#eeedf3"; font.pixelSize: 13; wrapMode: Text.WordWrap
                    }
                    V.Button {
                        text: root.audio.defaultInput === inputRow.modelData.name ? "Selected" : "Use device"
                        primary: root.audio.defaultInput === inputRow.modelData.name
                        enabled: root.audio.defaultInput !== inputRow.modelData.name
                        accent: root.accent; implicitHeight: 32; implicitWidth: 100
                        onClicked: root.backend.perform({kind: "default-input", target: inputRow.modelData.name})
                    }
                }
                MixerRow { Layout.fillWidth: true; entry: inputRow.modelData; backend: root.backend; category: "input"; accent: root.accent }
            }
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#48464f" }
        Text { text: "APPLICATIONS"; color: root.accent; font.pixelSize: 11; font.letterSpacing: 2 }
        Text { visible: root.audio.streams.length === 0; text: "No applications are playing audio"; color: "#a4a2b1"; font.pixelSize: 12 }
        Repeater { model: root.audio.streams; MixerRow { required property var modelData; Layout.fillWidth: true; entry: modelData; category: "stream"; backend: root.backend; accent: root.accent } }
    }
}
