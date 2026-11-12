import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../velunori.core/kit" as V

Item {
    id: root
    required property var backend
    property color accent: "#a0ddbf"
    implicitHeight: body.implicitHeight
    ColumnLayout {
        id: body; width: parent.width; spacing: 18
        Text { text: "Tools"; color: "#eeedf3"; font.pixelSize: 18; font.weight: Font.DemiBold }
        V.Surface {
            Layout.fillWidth: true; implicitHeight: 140
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 16
                Text { text: "Screen recording"; color: "#eeedf3"; font.pixelSize: 15; font.weight: Font.DemiBold }
                Text { text: "Full-screen capture using your existing recording directory"; color: "#a4a2b1"; font.pixelSize: 11 }
                RowLayout {
                    Text { text: "Desktop audio"; color: "#eeedf3"; font.pixelSize: 12 }
                    V.Toggle { id: recordAudio; accent: root.accent }
                    Item { Layout.fillWidth: true }
                    V.Button { text: "Record"; accent: root.accent; enabled: !root.backend.busy; onClicked: root.backend.perform({kind: "record", audio: recordAudio.checked}) }
                    V.Button { text: "Stop"; accent: root.accent; enabled: !root.backend.busy; onClicked: root.backend.perform({kind: "record", stop: true}) }
                }
            }
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#48464f" }
        Text { text: "New reminder"; color: "#eeedf3"; font.pixelSize: 15; font.weight: Font.DemiBold }
        TextField {
            id: title; Layout.fillWidth: true; placeholderText: "What would you like to remember?"; color: "#eeedf3"
            background: Rectangle { radius: 10; color: "#29292f"; border.color: "#48464f" }
        }
        RowLayout {
            Text { text: "In minutes"; color: "#a4a2b1"; font.pixelSize: 12 }
            TextField { id: minutes; text: "10"; Layout.preferredWidth: 80; color: "#eeedf3"; validator: IntValidator { bottom: 1; top: 10080 }
                background: Rectangle { color: "#29292f"; radius: 10; border.color: "#48464f" } }
            Item { Layout.fillWidth: true }
            V.Button { text: "Create"; primary: true; accent: root.accent; enabled: title.text.trim() !== "" && minutes.acceptableInput && !root.backend.busy; onClicked: root.backend.perform({kind: "reminder", title: title.text, minutes: Number(minutes.text)}) }
        }
        Text { Layout.fillWidth: true; text: "Dictation continues to use your existing system configuration and key binding."; color: "#a4a2b1"; font.pixelSize: 12; wrapMode: Text.WordWrap }
    }
}
