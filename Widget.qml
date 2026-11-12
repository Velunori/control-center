pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Ui
import "../velunori.core/kit" as V
import "components"
import "Model.js" as Model

Item {
    id: root
    property var bar: null
    property string moduleName: "velunori.control-center"
    property var settings: ({})
    readonly property var anchorWindow: root.QsWindow.window
    property bool opened: false
    property string initialPage: "overview"
    readonly property bool showTraffic: settings.showTraffic !== false
    implicitWidth: showTraffic ? 132 : 34
    implicitHeight: bar ? bar.barSize : 40
    V.Theme { id: designTokens; bar: root.bar }
    Backend { id: centerBackend; active: root.opened; trafficEnabled: root.showTraffic && root.visible }
    function open() {
        opened = true;
        if (bar) bar.requestPopout(root);
        var popup = panel.item;
        if (popup && typeof popup["reset"] === "function") popup["reset"]();
    }
    function close() {
        opened = false;
        if (bar) { bar.releasePopout(root); if (bar.clearAppearancePreview) bar.clearAppearancePreview(); }
    }
    function closeForPopoutSwitch() { close(); }
    function toggle(page) { initialPage = page || "overview"; if (opened) close(); else open(); }
    WidgetButton {
        id: graphButton
        visible: root.showTraffic
        x: 0; width: 96; height: root.height
        bar: root.bar; labelVisible: false; hasVisualContent: true
        tooltipText: "Download " + Model.rate(centerBackend.downloadRate) + " · Upload " + Model.rate(centerBackend.uploadRate)
        onPressed: function(button) { if (button === Qt.LeftButton) root.toggle("network"); }
        TrafficGraph { x: 3; y: 8; width: 42; height: parent.height - 16; samples: centerBackend.history; downloadColor: designTokens.accent }
        Column {
            x: 50; anchors.verticalCenter: parent.verticalCenter; spacing: 2
            Text { width: 44; elide: Text.ElideRight; text: "↓ " + Model.rate(centerBackend.downloadRate).replace("/s", ""); color: designTokens.accent; font.pixelSize: 9 }
            Text { width: 44; elide: Text.ElideRight; text: "↑ " + Model.rate(centerBackend.uploadRate).replace("/s", ""); color: designTokens.secondaryAccent; font.pixelSize: 9 }
        }
    }
    WidgetButton {
        x: root.showTraffic ? 98 : 0; width: 34; height: root.height
        bar: root.bar; labelVisible: false; hasVisualContent: true; active: root.opened
        tooltipText: "Velunori Control Center"
        onPressed: function(button) { if (button === Qt.LeftButton) root.toggle("overview"); }
        Rectangle { anchors.centerIn: parent; width: 28; height: 28; radius: 10; color: root.opened ? "#37363f" : "transparent"; border.color: root.opened ? designTokens.accent : "transparent" }
        Image { anchors.centerIn: parent; width: 16; height: 16; source: "../velunori.core/assets/settings.svg"; sourceSize: Qt.size(32, 32) }
    }
    Loader { id: panel; active: !!root.bar; sourceComponent: popupComponent }
    Component {
        id: popupComponent
        V.Panel {
            anchorItem: root; bar: root.bar; owner: root; open: root.opened
            contentWidth: fittedContentWidth(500)
            contentHeight: fittedContentHeight(content.implicitHeight, screenH > 0 ? Math.floor(screenH * .78) : 720)
            focusTarget: keys
            function reset() { content.page = root.initialPage; content.resetAppearance(); }
            Item {
                id: keys; anchors.fill: parent; focus: true
                Keys.onEscapePressed: root.close()
                Content {
                    id: content; anchors.fill: parent
                    backend: centerBackend; bar: root.bar; active: root.opened
                    onCloseRequested: root.close()
                    preferredMonitor: root.anchorWindow && root.anchorWindow.screen ? root.anchorWindow.screen.name : ""
                }
            }
        }
    }
    IpcHandler {
        target: "velunori.control-center"
        function show(): void { if (root.bar && root.bar.shell) root.bar.shell.summon(root.moduleName, "{}"); else root.open(); }
        function hide(): void { if (root.bar && root.bar.shell) root.bar.shell.hide(root.moduleName); else root.close(); }
        function status(): string {
            var instances = root.bar ? root.bar.moduleWidgets(root.moduleName) : [root];
            return JSON.stringify({instances: instances.map(function(widget) { return {opened: widget.opened, width: widget.width}; }), legacyPanelLinks: false});
        }
    }
}
