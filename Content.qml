pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../velunori.core/kit" as V
import "components"

Item {
    id: root
    required property var backend
    property var bar: null
    property bool active: false
    property string preferredMonitor: ""
    property string page: "overview"
    property int secondsLeft: 0
    implicitHeight: Math.min(740, header.implicitHeight + 12 + tabs.height + 12 + pages.implicitHeight + errorLabel.implicitHeight + 40)
    V.Theme { id: designTokens; bar: root.bar }
    function resetAppearance() {
        var style = bar && bar.velunori ? bar.velunori : {};
        editor.reset({style: style.style, accent: style.accentName, motion: style.motion});
    }
    onActiveChanged: if (active) Qt.callLater(function() { if (root.active) { root.resetAppearance(); displays.reset(); } })
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        RowLayout {
            id: header
            Layout.fillWidth: true
            Text { text: "VELUNORI"; color: designTokens.accent; font.pixelSize: 12; font.letterSpacing: 3 }
            Item { Layout.fillWidth: true }
            Text { text: "Control Center"; color: designTokens.muted; font.pixelSize: 12 }
        }
        Flickable {
            id: tabs
            Layout.fillWidth: true; implicitHeight: 36
            contentWidth: tabRow.width; contentHeight: height; clip: true
            Row {
                id: tabRow; spacing: 5
                Repeater {
                    model: [{id: "overview", label: "Overview"}, {id: "audio", label: "Audio"}, {id: "displays", label: "Displays"}, {id: "network", label: "Network"}, {id: "appearance", label: "Appearance"}, {id: "tools", label: "Tools"}]
                    V.Button {
                        required property var modelData
                        implicitWidth: modelData.label === "Appearance" ? 100 : 78
                        implicitHeight: 34; text: modelData.label; accent: designTokens.accent; primary: root.page === modelData.id
                        onClicked: root.page = modelData.id
                    }
                }
            }
        }
        V.Surface {
            visible: root.backend.pendingLayout !== null
            Layout.fillWidth: true; implicitHeight: 68
            RowLayout {
                anchors.fill: parent; anchors.margins: 12
                Text { Layout.fillWidth: true; text: "Keep display layout?\nReverts in " + root.secondsLeft + " seconds"; color: designTokens.text; font.pixelSize: 12 }
                V.Button { text: "Revert"; accent: designTokens.accent; implicitWidth: 80; enabled: !root.backend.busy; onClicked: root.backend.perform({kind: "display-revert", token: root.backend.pendingLayout.token}) }
                V.Button { text: "Keep"; accent: designTokens.accent; primary: true; implicitWidth: 80; enabled: !root.backend.busy; onClicked: root.backend.perform({kind: "display-keep", token: root.backend.pendingLayout.token}) }
            }
        }
        Text {
            id: errorLabel
            Layout.fillWidth: true; visible: text !== ""
            text: root.backend.errorText; color: "#f0a6a6"; font.pixelSize: 12; wrapMode: Text.WordWrap
        }
        Flickable {
            Layout.fillWidth: true; Layout.fillHeight: true
            contentWidth: width; contentHeight: pages.implicitHeight; clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            Column {
                id: pages
                width: parent.width
                OverviewPage { visible: root.page === "overview"; width: parent.width; backend: root.backend; bar: root.bar; accent: designTokens.accent; displayController: displays; onNavigate: function(page) { root.page = page; } }
                AudioPage { visible: root.page === "audio"; width: parent.width; backend: root.backend; accent: designTokens.accent }
                DisplaysPage { id: displays; visible: root.page === "displays"; width: parent.width; backend: root.backend; preferredMonitor: root.preferredMonitor; accent: designTokens.accent }
                NetworkPage { visible: root.page === "network"; width: parent.width; backend: root.backend; accent: designTokens.accent }
                V.AppearanceEditor {
                    id: editor
                    visible: root.page === "appearance"; width: parent.width
                    onPreviewRequested: function(value) { if (root.bar && root.bar.previewAppearance) root.bar.previewAppearance(value); }
                    onApplyRequested: function(value) {
                        if (root.bar && root.bar.applyAppearance && root.bar.applyAppearance(value)) errorText = "";
                        else errorText = "Appearance changes require an active Velunori core.";
                    }
                    onCancelRequested: { if (root.bar && root.bar.clearAppearancePreview) root.bar.clearAppearancePreview(); root.resetAppearance(); }
                }
                ToolsPage { visible: root.page === "tools"; width: parent.width; backend: root.backend; accent: designTokens.accent }
            }
        }
    }
    Timer {
        interval: 500; running: root.active && root.backend.pendingLayout !== null; repeat: true; triggeredOnStart: true
        onTriggered: {
            var pending = root.backend.pendingLayout;
            if (!pending) return;
            root.secondsLeft = Math.max(0, Math.ceil(pending.expires - Date.now() / 1000));
            if (root.secondsLeft === 0) root.backend.refresh();
        }
    }
}
