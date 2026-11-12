pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../velunori.core/kit" as V

Item {
    id: root
    required property var backend
    property color accent: "#a0ddbf"
    readonly property var audio: backend.snapshot.audio || ({outputs: [], inputs: [], streams: []})
    implicitHeight: body.implicitHeight
    ColumnLayout {
        id: body; width: parent.width; spacing: 14
        Text { text: "Audio mixer"; color: "#eeedf3"; font.pixelSize: 18; font.weight: Font.DemiBold }
        RowLayout {
            Layout.fillWidth: true
            Text { text: "OUTPUT"; color: root.accent; font.pixelSize: 11; font.letterSpacing: 2; Layout.fillWidth: true }
            AudioDevicePicker { backend: root.backend; accent: root.accent; maximumWidth: root.width }
        }
        Repeater {
            model: root.audio.outputs
            MixerRow { required property var modelData; objectName: "outputMixerRow"; Layout.fillWidth: true; entry: modelData; devices: root.audio.outputs; backend: root.backend; category: "output"; accent: root.accent; defaultDevice: modelData.name === (root.audio.volumeOutput || root.audio.defaultOutput) }
        }
        Text { visible: root.audio.outputs.length === 0; text: "No output devices available"; color: "#a4a2b1"; font.pixelSize: 12 }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#48464f" }
        RowLayout {
            Layout.fillWidth: true
            Text { text: "MICROPHONE"; color: root.accent; font.pixelSize: 11; font.letterSpacing: 2; Layout.fillWidth: true }
            AudioDevicePicker { backend: root.backend; category: "input"; accent: root.accent; maximumWidth: root.width }
        }
        Repeater {
            model: root.audio.inputs
            MixerRow { required property var modelData; objectName: "inputMixerRow"; Layout.fillWidth: true; entry: modelData; devices: root.audio.inputs; backend: root.backend; category: "input"; accent: root.accent; defaultDevice: modelData.name === root.audio.defaultInput }
        }
        Text { visible: root.audio.inputs.length === 0; text: "No input devices available"; color: "#a4a2b1"; font.pixelSize: 12 }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#48464f" }
        Text { text: "APPLICATIONS"; color: root.accent; font.pixelSize: 11; font.letterSpacing: 2 }
        Text { visible: root.audio.streams.length === 0; text: "No applications are playing audio"; color: "#a4a2b1"; font.pixelSize: 12 }
        Repeater { model: root.audio.streams; MixerRow { required property var modelData; Layout.fillWidth: true; entry: modelData; category: "stream"; backend: root.backend; accent: root.accent } }
    }
}
