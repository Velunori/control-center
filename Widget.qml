pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons
import Quickshell
import Quickshell.Io
import qs.Ui
import "../lib/kit" as V
import "components"
import "Model.js" as Model

Item {
    id: root
    property var bar: null
    property string moduleName: "velunori.control-center"
    property var settings: ({})
    readonly property var anchorWindow: root.QsWindow.window
    property bool opened: false
    property string currentPage: "overview"
    property var scrollDiagnostics: ({events: 0})
    // This combined widget paints distinct marks for its two click targets.
    readonly property real openPanelIndicatorWidth: 0
    readonly property bool networkActive: barControls.networkActive
    readonly property bool controlsActive: barControls.controlsActive
    property string initialPage: "overview"
    readonly property bool showTraffic: settings.showTraffic !== false
    implicitWidth: (showTraffic ? 98 : 0) + Style.bar.iconSlot
    implicitHeight: bar ? bar.barSize : 40
    V.Theme { id: designTokens; bar: root.bar }
    Backend { id: centerBackend; active: root.controlsActive; trafficEnabled: root.showTraffic && root.visible }
    // Recover the confirmation from persisted transaction state after output
    // recreation or a shell restart. Only its surviving target monitor opens.
    Timer {
        interval: 650; running: !!centerBackend.pendingLayout; repeat: true
        onTriggered: {
            var pending = centerBackend.pendingLayout;
            var screen = root.anchorWindow ? root.anchorWindow.screen : null;
            if (!pending || !screen || screen.name !== pending.confirmationMonitor) return;
            if (!root.opened || root.currentPage !== "displays" || (root.bar && root.bar.activePopout !== root)) {
                root.initialPage = "displays";
                root.open();
            }
        }
    }
    function open() {
        currentPage = initialPage;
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
    function toggle(page) {
        var destination = page || "overview";
        if (opened && currentPage === destination) { close(); return; }
        if (opened && bar && bar.clearAppearancePreview) bar.clearAppearancePreview();
        initialPage = destination;
        open();
    }
    BarControls {
        id: barControls
        anchors.fill: parent; bar: root.bar; backend: centerBackend; showTraffic: root.showTraffic
        opened: root.opened; currentPage: root.currentPage
        onRequested: function(page) { root.toggle(page); }
    }
    Loader { id: panel; active: !!root.bar; sourceComponent: popupComponent }
    Component {
        id: popupComponent
        V.Panel {
            anchorItem: root; bar: root.bar; owner: root; open: root.opened
            contentWidth: fittedContentWidth(440)
            contentHeight: fittedContentHeight(content.implicitHeight, screenH > 0 ? Math.floor(screenH * .78) : 720)
            focusTarget: keys
            function reset() { content.page = root.initialPage; content.resetAppearance(); }
            Item {
                id: keys; anchors.fill: parent; focus: true
                Keys.onEscapePressed: root.close()
                Content {
                    id: content; anchors.fill: parent
                    backend: centerBackend; bar: root.bar; active: root.controlsActive
                    onPageChanged: root.currentPage = page
                    onScrollDiagnosticsChanged: root.scrollDiagnostics = scrollDiagnostics
                    onCloseRequested: root.close()
                    preferredMonitor: root.anchorWindow && root.anchorWindow.screen ? root.anchorWindow.screen.name : ""
                }
            }
        }
    }
    IpcHandler {
        // Each output has its own widget, but the shell has one IPC namespace.
        // Screen list changes transfer ownership when an output disappears.
        enabled: !!root.QsWindow.window && root.QsWindow.window.screen === Quickshell.screens[0]
        target: "velunori.control-center"
        function show(): void { if (root.bar && root.bar.shell) root.bar.shell.summon(root.moduleName, "{}"); else root.open(); }
        function hide(): void { if (root.bar && root.bar.shell) root.bar.shell.hide(root.moduleName); else root.close(); }
        function status(): string {
            var instances = root.bar ? root.bar.moduleWidgets(root.moduleName) : [root];
            return JSON.stringify({instances: instances.map(function(widget) { return {opened: widget.opened, width: widget.width, scroll: widget.scrollDiagnostics}; }), legacyPanelLinks: false});
        }
    }
}
