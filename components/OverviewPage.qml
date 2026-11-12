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
    readonly property bool compact: width < 390
    readonly property var audio: backend.snapshot.audio || ({outputs: []})
    readonly property var output: audio.outputs.find(function(row) { return row.name === root.audio.volumeOutput; }) || audio.outputs[0] || ({label: "No audio output", volume: 0})
    readonly property bool recording: backend.snapshot.recording === true
    property real optimisticVolume: -1
    implicitHeight: body.implicitHeight
    signal navigate(string page)
    function setVolume(value) {
        if (!output.name) return;
        optimisticVolume = value;
        backend.perform({kind: "volume", category: "output", target: output.name, value: value});
        settle.restart();
    }
    Timer { id: settle; interval: 1500; onTriggered: if (!volume.pressed) root.optimisticVolume = -1; else restart(); }
    ColumnLayout {
        id: body; width: parent.width; spacing: 10
        GridLayout {
            Layout.fillWidth: true; columns: root.compact ? 1 : 2; columnSpacing: 10; rowSpacing: 10
            V.Surface {
                Layout.fillWidth: true; Layout.preferredWidth: root.width * .61; implicitHeight: 148
                border.color: "#37373f"
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 14; spacing: 4
                    RowLayout {
                        Layout.fillWidth: true
                        CanvasIcon { symbol: "sound"; ink: root.accent }
                        Text { Layout.fillWidth: true; text: "Sound"; color: "#eeedf3"; font.pixelSize: 17; font.weight: Font.Medium }
                        AudioDevicePicker { objectName: "canvasOutputPicker"; backend: root.backend; accent: root.accent; maximumWidth: parent.width }
                    }
                    Text { Layout.fillWidth: true; text: root.output.label; color: "#a4a2b1"; font.pixelSize: 12; elide: Text.ElideRight }
                    Item { Layout.fillHeight: true }
                    RowLayout {
                        CanvasLink { implicitWidth: 32; symbol: root.output.muted ? "mute" : "sound"; text: ""; Accessible.name: root.output.muted ? "Unmute output" : "Mute output"; accent: root.accent; enabled: !!root.output.name; onClicked: root.backend.perform({kind: "mute", category: "output", target: root.output.name, value: !root.output.muted}) }
                        V.Slider { id: volume; Layout.fillWidth: true; accent: root.accent; enabled: !!root.output.name; value: root.optimisticVolume >= 0 ? root.optimisticVolume : root.output.volume || 0; Accessible.name: "Output volume"; onMoved: root.setVolume(value) }
                        Text { text: Math.round((root.optimisticVolume >= 0 ? root.optimisticVolume : root.output.volume || 0) * 100) + "%"; color: "#eeedf3"; font.pixelSize: 12; Layout.preferredWidth: 32; horizontalAlignment: Text.AlignRight }
                    }
                    CanvasLink { objectName: "canvasAudio"; text: "Mixer settings"; textSize: 11; implicitHeight: 24; arrow: true; accent: root.accent; Layout.fillWidth: true; onClicked: root.navigate("audio") }
                }
            }
            V.Surface {
                Layout.fillWidth: true; Layout.preferredWidth: root.width * .39; implicitHeight: 148
                border.color: "#37373f"
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 14; spacing: 4
                    Text { text: "Modes"; color: "#eeedf3"; font.pixelSize: 17; font.weight: Font.Medium }
                    Item { Layout.preferredHeight: 4 }
                    Repeater {
                        model: [{id: "nightlight", title: "Night light", icon: "sun"}, {id: "dnd", title: "Quiet", icon: "moon"}, {id: "stayAwake", title: "Awake", icon: "awake"}]
                        RowLayout {
                            id: modeRow
                            required property var modelData
                            Layout.fillWidth: true; spacing: 7
                            CanvasIcon { symbol: modeRow.modelData.icon; ink: root.accent; Layout.preferredWidth: 17; Layout.preferredHeight: 17 }
                            Text { text: modeRow.modelData.title; Layout.fillWidth: true; color: "#eeedf3"; font.pixelSize: 11; elide: Text.ElideRight }
                            V.Toggle {
                                accent: root.accent
                                checked: root.bar && root.bar.desktopState ? root.bar.desktopState[modeRow.modelData.id] === true : false
                                enabled: root.bar && root.bar.desktopState && root.bar.desktopState[modeRow.modelData.id + "Available"] === true
                                Accessible.name: modeRow.modelData.id === "dnd" ? "Do not disturb" : modeRow.modelData.title
                                onClicked: root.bar.setDesktopToggle(modeRow.modelData.id, checked)
                            }
                        }
                    }
                }
            }
        }
        V.Surface {
            Layout.fillWidth: true; implicitHeight: 206; border.color: "#37373f"
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 14; spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    CanvasIcon { symbol: "display"; ink: root.accent }
                    Text { text: "Displays"; color: "#eeedf3"; font.pixelSize: 17; font.weight: Font.Medium; Layout.fillWidth: true }
                    CanvasLink { text: "Arrange"; arrow: true; accent: root.accent; onClicked: root.navigate("displays") }
                }
                MonitorLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    monitors: root.backend.snapshot.monitors || []; selected: root.displayController ? root.displayController.selected : ""
                    interactive: false; showHint: false; accent: root.accent; color: "transparent"; border.width: 0
                    onSelectedMonitor: function(name) { if (root.displayController) root.displayController.selected = name; }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 12
                    CanvasIcon { symbol: "sun"; ink: "#a4a2b1"; Layout.preferredWidth: 18; Layout.preferredHeight: 18 }
                    V.Slider {
                        Layout.fillWidth: true; from: 0; to: 100; stepSize: 1; accent: root.accent
                        enabled: !!root.displayController && root.displayController.brightness !== null
                        value: enabled ? root.displayController.brightness : 0
                        Accessible.name: "Selected display brightness"
                        onMoved: root.displayController.queueBrightness(value)
                    }
                    Text { text: root.displayController && root.displayController.brightness !== null ? root.displayController.brightness + "%" : "N/A"; color: "#a4a2b1"; font.pixelSize: 12 }
                }
                Text { Layout.fillWidth: true; text: (root.displayController ? root.displayController.selected : "") + " · select a screen to adjust its brightness"; color: "#a4a2b1"; font.pixelSize: 11; elide: Text.ElideRight }
            }
        }
        GridLayout {
            Layout.fillWidth: true; columns: root.compact ? 1 : 2; columnSpacing: 10; rowSpacing: 10
            V.Surface {
                Layout.fillWidth: true; Layout.preferredWidth: root.width * .61; implicitHeight: 132; border.color: "#37373f"
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 14; spacing: 6
                    CanvasLink { Layout.fillWidth: true; symbol: "network"; text: "Network"; textSize: 17; arrow: true; accent: root.accent; onClicked: root.navigate("network") }
                    RowLayout {
                        Text { text: "↓ " + Model.rate(root.backend.downloadRate); color: root.accent; font.pixelSize: 12 }
                        Item { Layout.fillWidth: true }
                        Text { text: "↑ " + Model.rate(root.backend.uploadRate); color: Model.secondaryAccent(root.accent); font.pixelSize: 12 }
                    }
                    TrafficGraph { Layout.fillWidth: true; Layout.fillHeight: true; samples: root.backend.history; downloadColor: root.accent }
                }
            }
            V.Surface {
                Layout.fillWidth: true; Layout.preferredWidth: root.width * .39; implicitHeight: 132; border.color: "#37373f"
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 14; spacing: 8
                    CanvasLink { Layout.fillWidth: true; symbol: "capture"; text: "Capture"; textSize: 17; arrow: true; accent: Model.secondaryAccent(root.accent); onClicked: root.navigate("capture") }
                    Text { text: root.recording ? "Recording in progress" : "Screen recording"; color: root.recording ? root.accent : "#a4a2b1"; font.pixelSize: 12 }
                    Item { Layout.fillHeight: true }
                    V.Button { objectName: "canvasRecord"; Layout.fillWidth: true; implicitWidth: 130; text: root.recording ? "Stop recording" : "Start recording"; primary: true; accent: root.accent; enabled: !root.backend.busy; onClicked: root.backend.perform({kind: "record", audio: false, stop: root.recording}) }
                }
            }
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#37373f" }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CanvasLink { Layout.fillWidth: true; symbol: "appearance"; text: "Appearance"; textSize: 12; accent: root.accent; onClicked: root.navigate("appearance") }
            CanvasLink { Layout.fillWidth: true; symbol: "bell"; text: "Reminders"; textSize: 12; accent: root.accent; onClicked: root.navigate("reminders") }
            CanvasLink { Layout.fillWidth: true; symbol: "grid"; text: "All controls"; textSize: 12; accent: root.accent; onClicked: root.navigate("controls") }
        }
    }
}
