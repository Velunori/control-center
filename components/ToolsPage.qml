pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../velunori.core/kit" as V

Item {
    id: root
    required property var backend
    property color accent: "#a0ddbf"
    property string section: "capture"
    property string feedback: ""
    onSectionChanged: feedback = ""
    implicitHeight: body.implicitHeight
    function focusReminder() { title.forceActiveFocus(); }
    Connections {
        target: root.backend
        function onActionCompleted(request, response) {
            if (!response.ok) return;
            if (request.kind === "reminder") { root.feedback = "Reminder scheduled"; title.clear(); }
            if (request.kind === "record") root.feedback = request.stop ? "Recording stopped" : "Recording started";
        }
    }
    ColumnLayout {
        id: body; width: parent.width; spacing: 16
        Text { text: root.section === "reminders" ? "Reminders" : "Screen capture"; color: "#eeedf3"; font.pixelSize: 18; font.weight: Font.DemiBold }
        V.Surface {
            visible: root.section === "capture"
            Layout.fillWidth: true; implicitHeight: capture.implicitHeight + 40
            ColumnLayout {
                id: capture; anchors.fill: parent; anchors.margins: 20; spacing: 16
                RowLayout {
                    Text { text: "●"; color: root.accent; font.pixelSize: 22 }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 4
                        Text { text: "Screen recording"; color: "#eeedf3"; font.pixelSize: 16; font.weight: Font.DemiBold }
                        Text { text: "Full desktop · saved to your recording folder"; color: "#a4a2b1"; font.pixelSize: 12; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                    }
                }
                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#48464f" }
                RowLayout {
                    Text { text: "Include desktop audio"; color: "#eeedf3"; font.pixelSize: 13; Layout.fillWidth: true }
                    V.Toggle { id: recordAudio; accent: root.accent; Accessible.name: "Include desktop audio" }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 10
                    V.Button { Layout.fillWidth: true; text: "Start recording"; primary: true; accent: root.accent; enabled: !root.backend.busy && root.backend.snapshot.recording !== true; onClicked: root.backend.perform({kind: "record", audio: recordAudio.checked}) }
                    V.Button { text: "Stop"; implicitWidth: 80; accent: root.accent; enabled: !root.backend.busy && root.backend.snapshot.recording === true; onClicked: root.backend.perform({kind: "record", stop: true}) }
                }
            }
        }
        V.Surface {
            visible: root.section === "reminders"
            Layout.fillWidth: true; implicitHeight: reminder.implicitHeight + 40
            ColumnLayout {
                id: reminder; anchors.fill: parent; anchors.margins: 20; spacing: 14
                Text { text: "Remind me"; color: "#eeedf3"; font.pixelSize: 16; font.weight: Font.DemiBold }
                TextField {
                    id: title; Layout.fillWidth: true; implicitHeight: 46; leftPadding: 14; rightPadding: 14
                    placeholderText: "What would you like to remember?"; placeholderTextColor: "#a4a2b1"; color: "#eeedf3"; font.pixelSize: 13
                    background: Rectangle { radius: 12; color: "#202026"; border.color: title.activeFocus ? root.accent : "#48464f" }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Repeater {
                        model: [5, 15, 30, 60]
                        V.Button {
                            required property int modelData
                            Layout.fillWidth: true; implicitWidth: 60; implicitHeight: 34
                            text: modelData === 60 ? "1 hour" : modelData + " min"; accent: root.accent; primary: Number(minutes.text) === modelData
                            onClicked: minutes.text = String(modelData)
                        }
                    }
                }
                RowLayout {
                    Text { text: "After"; color: "#a4a2b1"; font.pixelSize: 13 }
                    TextField {
                        id: minutes; text: "15"; Layout.preferredWidth: 68; implicitHeight: 38; leftPadding: 12; color: "#eeedf3"; font.pixelSize: 13
                        validator: IntValidator { bottom: 1; top: 10080 }
                        background: Rectangle { color: "#202026"; radius: 10; border.color: minutes.activeFocus ? root.accent : "#48464f" }
                    }
                    Text { text: "minutes"; color: "#a4a2b1"; font.pixelSize: 13 }
                    Item { Layout.fillWidth: true }
                    V.Button { text: "Schedule"; primary: true; accent: root.accent; enabled: title.text.trim() !== "" && minutes.acceptableInput && !root.backend.busy; onClicked: root.backend.perform({kind: "reminder", title: title.text, minutes: Number(minutes.text)}) }
                }
            }
        }
        Text { visible: root.feedback !== ""; text: root.feedback; color: root.accent; font.pixelSize: 13 }
    }
}
