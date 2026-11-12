import QtQuick
import QtQuick.Layouts
import "../../velunori.core/kit" as V

V.Surface {
    id: root
    property var entry: ({label: "No audio output", volume: 0, muted: false})
    readonly property var safeEntry: entry || ({label: "No audio output", volume: 0, muted: false})
    property var devices: []
    property bool defaultDevice: false
    property var backend: null
    property string category: "output"
    property color accent: "#c4aff1"
    property real optimistic: -1
    implicitHeight: 86
    function setVolume(value) {
        if (!backend || !safeEntry.name) return;
        optimistic = value;
        backend.perform({kind: "volume", category: category, target: category === "stream" ? safeEntry.id : safeEntry.name, value: value});
        settle.restart();
    }
    Timer { id: settle; interval: 1500; onTriggered: if (!slider.pressed) root.optimistic = -1; else restart(); }
    ColumnLayout {
        anchors.fill: parent; anchors.margins: 12; spacing: 4
        RowLayout {
            Layout.fillWidth: true
            DeviceLabel { Layout.fillWidth: true; entry: root.safeEntry; devices: root.devices; application: root.category === "stream" }
            Text { visible: root.defaultDevice; text: "Default"; color: root.accent; font.pixelSize: 10 }
            Text { text: Math.round((root.optimistic >= 0 ? root.optimistic : root.safeEntry.volume || 0) * 100) + "%"; color: "#a4a2b1"; font.pixelSize: 11 }
            V.Button {
                implicitWidth: 66; implicitHeight: 27; text: root.safeEntry.muted ? "Unmute" : "Mute"; accent: root.accent
                enabled: !!root.safeEntry.name
                onClicked: root.backend.perform({kind: "mute", category: root.category, target: root.category === "stream" ? root.safeEntry.id : root.safeEntry.name, value: !root.safeEntry.muted})
            }
        }
        V.Slider {
            id: slider
            Layout.fillWidth: true; accent: root.accent
            value: root.optimistic >= 0 ? root.optimistic : root.safeEntry.volume || 0
            enabled: !!root.safeEntry.name
            Accessible.name: root.safeEntry.label + " volume"
            onMoved: root.setVolume(value)
        }
    }
}
