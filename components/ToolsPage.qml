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
    readonly property var reminders: backend.snapshot.reminders || ({available: false, items: []})
    onSectionChanged: feedback = ""
    implicitHeight: body.implicitHeight
    readonly property bool canSchedule: title.text.trim() !== "" && minutes.acceptableInput && !backend.busy
    function focusReminder() { title.forceActiveFocus(); }
    function scheduleReminder() { if (canSchedule) backend.perform({kind: "reminder", title: title.text, minutes: Number(minutes.text)}); }
    Connections {
        target: root.backend
        function onActionCompleted(request, response) {
            if (!response.ok) return;
            if (request.kind === "reminder") { root.feedback = "Reminder scheduled"; title.clear(); }
            if (request.kind === "reminder-remove") root.feedback = "Reminder removed";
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
            Layout.fillWidth: true; implicitHeight: reminder.implicitHeight + 24
            ColumnLayout {
                id: reminder; anchors.fill: parent; anchors.margins: 12; spacing: 10
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    TextField {
                        id: title; Layout.fillWidth: true; implicitHeight: 36; leftPadding: 12; rightPadding: 12
                        placeholderText: "What would you like to remember?"; placeholderTextColor: "#a4a2b1"; color: "#eeedf3"; font.pixelSize: 13
                        background: Rectangle { radius: 12; color: "#202026"; border.color: title.activeFocus ? root.accent : "#48464f" }
                        onAccepted: root.scheduleReminder()
                    }
                    V.Button { objectName: "scheduleReminder"; text: "Schedule"; implicitWidth: 92; implicitHeight: 36; primary: true; accent: root.accent; enabled: root.canSchedule; onClicked: root.scheduleReminder() }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Repeater {
                        model: [5, 15, 30, 60]
                        V.Button {
                            required property int modelData
                            Layout.fillWidth: true; implicitWidth: 52; implicitHeight: 28
                            text: modelData === 60 ? "1 hour" : modelData + " min"; accent: root.accent; primary: Number(minutes.text) === modelData
                            onClicked: minutes.text = String(modelData)
                        }
                    }
                    TextField {
                        id: minutes; text: "15"; Layout.preferredWidth: 52; implicitHeight: 28; leftPadding: 8; rightPadding: 8; topPadding: 0; bottomPadding: 0; color: "#eeedf3"; font.pixelSize: 13
                        horizontalAlignment: TextInput.AlignHCenter; verticalAlignment: TextInput.AlignVCenter
                        Accessible.name: "Minutes until reminder"
                        validator: IntValidator { bottom: 1; top: 10080 }
                        background: Rectangle { color: "#202026"; radius: 10; border.color: minutes.activeFocus ? root.accent : "#48464f" }
                        onAccepted: root.scheduleReminder()
                    }
                    Text { text: "min"; color: "#a4a2b1"; font.pixelSize: 13 }
                }
            }
        }
        ColumnLayout {
            visible: root.section === "reminders"
            Layout.fillWidth: true; spacing: 12
            RowLayout {
                Layout.fillWidth: true
                Text { text: "Upcoming"; color: "#eeedf3"; font.pixelSize: 16; font.weight: Font.DemiBold; Layout.fillWidth: true }
                Text { text: String(root.reminders.items.length); color: root.accent; font.pixelSize: 13 }
            }
            Text {
                visible: root.reminders.items.length === 0
                text: root.reminders.available ? "No upcoming reminders" : "Could not load upcoming reminders"
                Layout.fillWidth: true; wrapMode: Text.WordWrap
                color: "#a4a2b1"; font.pixelSize: 13
            }
            Repeater {
                model: root.reminders.items
                ColumnLayout {
                    id: reminderRow
                    required property var modelData
                    objectName: "upcomingReminder"
                    Layout.fillWidth: true; spacing: 8
                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#37373f" }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 12
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 5
                            Text { text: reminderRow.modelData.label; Layout.fillWidth: true; wrapMode: Text.WordWrap; color: "#eeedf3"; font.pixelSize: 13 }
                            Text { text: Qt.formatDateTime(new Date(reminderRow.modelData.at * 1000), "ddd, d MMM · HH:mm") + " · in " + reminderRow.modelData.remaining; color: root.accent; font.pixelSize: 12; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                        }
                        V.Button {
                            objectName: "removeReminder"
                            text: "Remove"; implicitWidth: 72; implicitHeight: 32
                            Accessible.name: "Remove reminder: " + reminderRow.modelData.label
                            enabled: !root.backend.busy; accent: root.accent
                            onClicked: root.backend.perform({kind: "reminder-remove", target: reminderRow.modelData.unit})
                        }
                    }
                }
            }
        }
        Text { visible: root.feedback !== ""; text: root.feedback; color: root.accent; font.pixelSize: 13 }
    }
}
