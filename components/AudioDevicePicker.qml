pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

CanvasLink {
    id: root
    required property var backend
    property string category: "output"
    property real maximumWidth: 320
    readonly property bool pickerOpen: picker.visible
    readonly property var audio: backend.snapshot.audio || ({outputs: [], inputs: []})
    readonly property var devices: category === "input" ? audio.inputs : audio.outputs
    readonly property string selectedName: category === "input" ? (audio.defaultInput || "") : (audio.volumeOutput || audio.defaultOutput || "")
    symbol: category === "input" ? "mic" : "headphones"; text: ""; implicitWidth: 32
    Accessible.name: category === "input" ? "Choose microphone" : "Choose sound output"
    enabled: devices.length > 0
    onClicked: picker.open()
    function choose(name) {
        if (!devices.some(function(device) { return device.name === name; })) return;
        backend.perform({kind: category === "input" ? "default-input" : "default-output", target: name});
        picker.close();
    }
    Popup {
        id: picker
        x: root.width - width; y: root.height + 4
        width: Math.min(330, root.maximumWidth); height: Math.min(options.implicitHeight + 20, 260)
        padding: 10; modal: false; focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        background: Rectangle { color: "#29292f"; radius: 14; border.color: "#48464f" }
        contentItem: Flickable {
            contentHeight: options.implicitHeight; clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            ColumnLayout {
                id: options; width: parent.width; spacing: 5
                Text { text: root.category === "input" ? "MICROPHONE" : "SOUND OUTPUT"; color: root.accent; font.pixelSize: 10; font.letterSpacing: 1.5; bottomPadding: 6 }
                Repeater {
                    model: root.devices
                    AbstractButton {
                        id: deviceRow
                        required property var modelData
                        Layout.fillWidth: true; implicitHeight: Math.max(42, label.implicitHeight + 16)
                        Accessible.name: modelData.label
                        onClicked: root.choose(modelData.name)
                        contentItem: RowLayout {
                            spacing: 10
                            DeviceLabel { id: label; entry: deviceRow.modelData; devices: root.devices; Layout.fillWidth: true; elide: Text.ElideNone; wrapMode: Text.WordWrap }
                            Text { text: root.selectedName === deviceRow.modelData.name ? "✓" : ""; color: root.accent; font.pixelSize: 16; Layout.preferredWidth: 18 }
                        }
                        leftPadding: 10; rightPadding: 10
                        background: Rectangle { radius: 9; color: deviceRow.activeFocus || deviceRow.hovered || root.selectedName === deviceRow.modelData.name ? "#3a3943" : "transparent" }
                    }
                }
            }
        }
    }
}
