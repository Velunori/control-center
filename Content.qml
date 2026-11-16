pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../lib/kit" as V
import "components"

Item {
    id: root
    required property var backend
    property var bar: null
    property bool active: false
    property string preferredMonitor: ""
    property string page: "overview"
    property int secondsLeft: 0
    property var scrollDiagnostics: ({events: 0})
    readonly property bool hasBarAppearance: !!bar && typeof bar.applyAppearance === "function"
    readonly property var destinations: [
        {id: "audio", title: "Audio", subtitle: "Devices, inputs and application mixer", icon: "sound"},
        {id: "displays", title: "Displays", subtitle: "Arrange screens and workspace destinations", icon: "display"},
        {id: "network", title: "Network", subtitle: "Traffic, connection details and DNS", icon: "network"},
        {id: "appearance", title: "Appearance", subtitle: "Layout previews, accent and motion", icon: "appearance"},
        {id: "capture", title: "Capture", subtitle: "Record your desktop", icon: "capture"},
        {id: "reminders", title: "Reminders", subtitle: "Schedule a reminder", icon: "bell"}
    ].filter(function(item) { return item.id !== "appearance" || root.hasBarAppearance; })
    readonly property string pageTitle: page === "controls" ? "All controls" : ((destinations.find(function(item) { return item.id === root.page; }) || {}).title || "Control Center")
    implicitHeight: Math.min(page === "overview" ? 610 : 680, header.implicitHeight + (navigation.visible ? navigation.implicitHeight + 12 : 0) + pages.implicitHeight + (errorLabel.visible ? errorLabel.implicitHeight + 12 : 0) + (displayActions.visible ? displayActions.implicitHeight + 12 : 0) + (networkAction.visible ? networkAction.implicitHeight + 12 : 0) + (confirmation.visible ? confirmation.implicitHeight + 12 : 0) + 24)
    signal closeRequested()
    function navigate(destination) {
        if (page === "appearance" && destination !== "appearance" && bar && bar.clearAppearancePreview) bar.clearAppearancePreview();
        page = destination === "tools" ? "capture" : destination;
        if (destination === "reminders") Qt.callLater(function() { if (root.page === "reminders") tools.focusReminder(); });
    }
    onPageChanged: { scroller.contentY = 0; if (page === "appearance") Qt.callLater(root.resetAppearance); }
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
            Layout.minimumHeight: 34; Layout.maximumHeight: 34
            Layout.fillWidth: true
            Text { text: "VELUNORI"; color: designTokens.accent; font.pixelSize: 12; font.letterSpacing: 3 }
            Item { Layout.fillWidth: true }
            Text { text: "Control Center"; color: designTokens.muted; font.pixelSize: 12 }
            CanvasLink { text: ""; symbol: "close"; implicitWidth: 30; accent: designTokens.muted; Accessible.name: "Close Control Center"; onClicked: root.closeRequested() }
        }
        RowLayout {
            id: navigation
            Layout.minimumHeight: 34; Layout.maximumHeight: 34
            Layout.fillWidth: true; visible: root.page !== "overview"
            CanvasLink { text: "Back"; symbol: "back"; accent: designTokens.accent; onClicked: root.navigate("overview") }
            Item { visible: root.page !== "displays"; Layout.fillWidth: true }
            Rectangle { visible: root.page === "displays"; implicitWidth: 1; implicitHeight: 18; color: "#48464f" }
            CanvasIcon { visible: root.page === "displays"; symbol: "display"; ink: designTokens.accent; Layout.preferredWidth: 20; Layout.preferredHeight: 20 }
            Text { text: root.pageTitle; color: root.page === "displays" ? designTokens.text : designTokens.muted; font.pixelSize: root.page === "displays" ? 16 : 12; Layout.fillWidth: root.page === "displays" }
        }
        V.Surface {
            id: confirmation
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
            id: scroller; objectName: "controlCenterScroll"
            function scrollByWheel(event) {
                // Wayland can classify smooth wheels as touchpads. Handle
                // both devices; pixel deltas already carry continuous motion.
                var delta = event.pixelDelta.y ? event.pixelDelta.y * 3 : event.angleDelta.y / 120 * 180;
                if (!delta) { event.accepted = false; return; }
                var before = contentY;
                cancelFlick();
                contentY = Math.max(0, Math.min(Math.max(0, contentHeight - height), contentY - delta));
                root.scrollDiagnostics = {events: (root.scrollDiagnostics.events || 0) + 1, angleY: event.angleDelta.y, pixelY: event.pixelDelta.y, delta: delta, before: before, after: contentY, overflow: Math.max(0, contentHeight - height)};
                event.accepted = true;
            }
            Layout.minimumHeight: 0
            Layout.fillWidth: true; Layout.fillHeight: true
            contentWidth: width; contentHeight: pages.implicitHeight; clip: true
            boundsBehavior: Flickable.StopAtBounds
            WheelHandler {
                target: null
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                blocking: true
                onWheel: function(event) { scroller.scrollByWheel(event); }
            }
            ScrollBar.vertical: ScrollBar {
                policy: scroller.contentHeight > scroller.height + 1 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                minimumSize: 0.08; implicitWidth: 7
                stepSize: Math.min(1, 180 / Math.max(1, scroller.contentHeight - scroller.height))
                contentItem: Rectangle { implicitWidth: 5; radius: 3; color: designTokens.accent; opacity: 0.65 }
                background: Rectangle { radius: 3; color: "#34343c" }
            }
            Column {
                id: pages
                width: Math.max(0, parent.width - (root.page === "overview" ? 0 : 12))
                OverviewPage { visible: root.page === "overview"; width: parent.width; backend: root.backend; bar: root.bar; accent: designTokens.accent; displayController: displays; onNavigate: function(page) { root.navigate(page); } }
                ColumnLayout {
                    visible: root.page === "controls"; width: parent.width; spacing: 8
                    Repeater {
                        model: root.destinations
                        V.Surface {
                            id: destinationRow
                            required property var modelData
                            Layout.fillWidth: true; implicitHeight: 82; border.color: "#37373f"
                            ColumnLayout {
                                anchors.fill: parent; anchors.margins: 12; spacing: 2
                                CanvasLink { Layout.fillWidth: true; text: destinationRow.modelData.title; symbol: destinationRow.modelData.icon; arrow: true; accent: designTokens.accent; onClicked: root.navigate(destinationRow.modelData.id) }
                                Text { Layout.fillWidth: true; text: destinationRow.modelData.subtitle; color: designTokens.muted; font.pixelSize: 11; elide: Text.ElideRight }
                            }
                        }
                    }
                }
                AudioPage { visible: root.page === "audio"; width: parent.width; backend: root.backend; accent: designTokens.accent }
                DisplaysPage { id: displays; objectName: "displayEditor"; visible: root.page === "displays"; width: parent.width; backend: root.backend; preferredMonitor: root.preferredMonitor; accent: designTokens.accent }
                NetworkPage { id: networkPage; visible: root.page === "network"; width: parent.width; backend: root.backend; accent: designTokens.accent }
                V.AppearanceEditor {
                    id: editor
                    syncError: root.bar ? root.bar.appearanceSyncError || "" : ""
                    visible: root.page === "appearance"; width: parent.width
                    onPreviewRequested: function(value) { if (root.bar && root.bar.previewAppearance) root.bar.previewAppearance(value); }
                    onApplyRequested: function(value) {
                        if (root.bar && root.bar.applyAppearance && root.bar.applyAppearance(value)) errorText = "";
                        else errorText = "Floating Bars appearance is unavailable with the current bar.";
                    }
                    onCancelRequested: { if (root.bar && root.bar.clearAppearancePreview) root.bar.clearAppearancePreview(); root.resetAppearance(); }
                }
                ToolsPage { id: tools; section: root.page; visible: root.page === "capture" || root.page === "reminders"; width: parent.width; backend: root.backend; accent: designTokens.accent }
                Item { width: 1; height: 12 }
            }
        }
        ColumnLayout {
            id: displayActions
            visible: root.page === "displays"
            Layout.fillWidth: true; spacing: 10
            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#37373f" }
            RowLayout {
                Layout.fillWidth: true
                V.Button { objectName: "displayReset"; text: "Reset draft"; accent: designTokens.accent; onClicked: displays.reset() }
                Item { Layout.fillWidth: true }
                V.Button { objectName: "displayPreview"; text: "Preview layout"; primary: true; accent: designTokens.accent; enabled: displays.canPreview; onClicked: displays.previewLayout() }
            }
        }
        V.Button {
            id: networkAction; objectName: "networkApply"
            visible: root.page === "network"; text: "Apply DNS"; primary: true; accent: designTokens.accent
            Layout.fillWidth: true; Layout.minimumHeight: 40; Layout.maximumHeight: 40
            enabled: !root.backend.busy && !root.backend.pendingLayout
            onClicked: networkPage.applyDNS()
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
