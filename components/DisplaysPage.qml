pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../lib/kit" as V
import "../Model.js" as Model

Item {
    id: root
    required property var backend
    property string preferredMonitor: ""
    property color accent: "#a0ddbf"
    property var draft: []
    property var assignments: ({})
    property string shortcutMode: "local"
    property var shortcutTargets: ({})
    readonly property var shortcutOutputs: names.concat(Object.keys(shortcutTargets).map(function(k) { return root.shortcutTargets[k]; }).filter(function(name, index, all) { return root.names.indexOf(name) < 0 && all.indexOf(name) === index; }))
    function assignShortcut(slot, output) {
        var next = Model.clone(shortcutTargets);
        if (output) next[String(slot)] = output; else delete next[String(slot)];
        shortcutTargets = next; dirty = true;
    }
    property string selected: ""
    property var brightness: null
    property bool dirty: false
    property var pendingBrightness: null
    property string previewToken: ""
    readonly property var workspacePolicy: backend.snapshot.workspacePolicy || {mode: "global", blocks: {}}
    readonly property bool perMonitorWorkspaces: workspacePolicy.mode === "per-monitor"
    readonly property var workspaceBlock: workspacePolicy.blocks ? workspacePolicy.blocks[selected] : undefined
    readonly property var monitorWorkspaces: (backend.snapshot.workspaces || []).filter(function(workspace) { return workspace.monitor === root.selected && workspace.id > 0; })
    readonly property bool legacyWorkspaceRules: Object.keys((backend.snapshot.saved || {}).assignments || {}).length > 0

    readonly property var row: draft.find(function(item) { return item.name === selected; }) || null
    readonly property var names: draft.map(function(item) { return item.name; })
    readonly property var enabledNames: draft.filter(function(item) { return item.enabled; }).map(function(item) { return item.name; })
    readonly property var modes: row ? [row.mode].concat((row.modes || []).filter(function(mode) { return mode !== row.mode; })) : []
    readonly property var resolutions: Model.resolutions(row)
    readonly property string resolution: Model.modeParts(row ? row.mode : "").resolution
    readonly property var refreshModes: Model.refreshOptions(row, resolution)
    readonly property var scales: row ? [1, 1.25, 1.5, 1.6, 2, 3, 4].filter(function(scale) {
        var size = /^(\d+)x(\d+)/.exec(root.row.mode);
        return size && Math.abs(Number(size[1]) / scale - Math.round(Number(size[1]) / scale)) < 0.02 && Math.abs(Number(size[2]) / scale - Math.round(Number(size[2]) / scale)) < 0.02;
    }).map(String) : []
    readonly property bool canPreview: dirty && !backend.busy && !backend.pendingLayout
    implicitHeight: body.implicitHeight
    function previewLayout() { if (canPreview) backend.perform({kind: "display-preview", monitors: draft, assignments: perMonitorWorkspaces ? {} : assignments, workspaceShortcutMode: shortcutMode, workspaceShortcutTargets: shortcutTargets, confirmationMonitor: preferredMonitor}); }
    function reset() {
        var pending = backend.pendingLayout;
        var source = pending && pending.layout ? pending.layout : null;
        var known = backend.snapshot.monitors || [];
        if (!known.length && pending) known = pending.before || [];
        draft = Model.clone(source ? source.monitors : known).map(function(monitor) {
            var device = known.find(function(item) { return item.name === monitor.name; });
            if (!monitor.modes && device) monitor.modes = Model.clone(device.modes || []);
            return monitor;
        });
        assignments = perMonitorWorkspaces ? {} : Model.clone(source ? source.assignments || {} : (backend.snapshot.saved || {}).assignments || {});
        var saved = source || backend.snapshot.saved || {};
        shortcutMode = saved.workspaceShortcutMode || "local";
        shortcutTargets = Model.clone(saved.workspaceShortcutTargets || {});
        previewToken = pending ? pending.token : "";
        if (names.indexOf(selected) === -1) selected = names.indexOf(preferredMonitor) !== -1 ? preferredMonitor : (names[0] || "");
        pruneAssignments();
        dirty = perMonitorWorkspaces && legacyWorkspaceRules;
    }
    function edit(key, value) {
        var next = Model.clone(draft), target = next.find(function(item) { return item.name === selected; });
        if (!target) return;
        target[key] = value;
        draft = next; pruneAssignments(); dirty = true;
    }
    function pruneAssignments() {
        var next = {};
        Object.keys(assignments).forEach(function(key) {
            if (root.enabledNames.indexOf(root.assignments[key]) !== -1) next[key] = root.assignments[key];
        });
        assignments = next;
    }
    function queryBrightness() { brightness = null; if (selected) backend.perform({kind: "brightness", monitor: selected}); }
    function queueBrightness(value) {
        brightness = Math.round(value);
        pendingBrightness = {kind: "brightness", monitor: selected, value: brightness};
        brightnessDebounce.restart();
    }
    onSelectedChanged: queryBrightness()
    Connections {
        target: root.backend
        function onSnapshotChanged() { if (!root.dirty && !arrange.dragging) root.reset(); }
        function onPendingLayoutChanged() {
            var pending = root.backend.pendingLayout;
            if (pending && pending.token !== root.previewToken) root.reset();
            else if (!pending && root.previewToken) {
                root.previewToken = "";
                root.dirty = false;
                root.backend.refresh();
            }
        }
        function onActionCompleted(request, response) {
            if (request.kind === "brightness" && request.monitor === root.selected && response.brightness !== undefined) root.brightness = response.brightness;
            if ((request.kind === "display-keep" || request.kind === "display-revert") && response.ok) root.dirty = false;
        }
    }
    property bool assignmentsOpen: false
    readonly property var selectedWorkspaces: Object.keys(assignments).filter(function(key) { return root.assignments[key] === root.selected; }).sort(function(a,b) { return Number(a) - Number(b); })
    function assignWorkspace(workspace, monitor) {
        var next = Model.clone(assignments), key = String(workspace);
        if (perMonitorWorkspaces) return;
        if (monitor) next[key] = monitor; else delete next[key];
        assignments = next; dirty = true;
    }
    ColumnLayout {
        id: body; width: parent.width; spacing: 10
        MonitorLayout {
            id: arrange; objectName: "displayArrangement"
            Layout.fillWidth: true; implicitHeight: 180
            monitors: root.draft; selected: root.selected; accent: root.accent
            onSelectedMonitor: function(name) { root.selected = name; }
            onMoved: function(name, x, y, threshold) { root.draft = Model.move(root.draft, name, x, y, threshold); root.dirty = true; }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            Flickable {
                Layout.fillWidth: true; implicitHeight: 30
                contentWidth: monitorTabs.implicitWidth; contentHeight: height; clip: true
                flickableDirection: Flickable.HorizontalFlick; boundsBehavior: Flickable.StopAtBounds
                Row {
                    id: monitorTabs; spacing: 6
                    Repeater {
                        model: root.names
                        V.Button {
                            required property string modelData
                            objectName: "displayTab_" + modelData
                            text: modelData; implicitWidth: 66; implicitHeight: 30
                            primary: root.selected === modelData; accent: root.accent
                            onClicked: root.selected = modelData
                        }
                    }
                }
            }
            Text { text: "Enable"; color: "#a4a2b1"; font.pixelSize: 11 }
            V.Toggle {
                objectName: "displayEnabled"
                accent: root.accent; checked: !!root.row && root.row.enabled
                enabled: !!root.row && (!root.row.enabled || root.enabledNames.length > 1)
                Accessible.name: "Enable selected display"
                onClicked: root.edit("enabled", checked)
            }
        }
        GridLayout {
            objectName: "stageSettings"
            Layout.fillWidth: true; columns: root.width < 300 ? 1 : 2
            columnSpacing: 12; rowSpacing: 10
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 4
                Text { text: "Resolution"; color: "#a4a2b1"; font.pixelSize: 11 }
                V.Choice { objectName: "displayResolution"; Layout.fillWidth: true; model: root.resolutions; currentIndex: model.indexOf(root.resolution); accent: root.accent; enabled: !!root.row; onActivated: function(index) { root.edit("mode", Model.modeForResolution(root.row, root.resolutions[index])); } }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 4
                Text { text: "Refresh rate"; color: "#a4a2b1"; font.pixelSize: 11 }
                V.Choice { objectName: "displayRefreshRate"; Layout.fillWidth: true; model: root.refreshModes.map(function(item) { return item.label; }); currentIndex: Math.max(0, root.refreshModes.findIndex(function(item) { return item.mode === root.row.mode; })); accent: root.accent; enabled: !!root.row; onActivated: function(index) { root.edit("mode", root.refreshModes[index].mode); } }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 4
                Text { text: "Scale"; color: "#a4a2b1"; font.pixelSize: 11 }
                V.Choice { objectName: "displayScale"; Layout.fillWidth: true; model: root.scales.map(function(value) { return Math.round(Number(value) * 100) + "%"; }); currentIndex: root.row ? root.scales.indexOf(String(root.row.scale)) : -1; accent: root.accent; enabled: !!root.row; onActivated: function(index) { root.edit("scale", Number(root.scales[index])); } }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 4
                Text { text: "Rotation"; color: "#a4a2b1"; font.pixelSize: 11 }
                V.Choice { objectName: "displayRotation"; Layout.fillWidth: true; model: ["Landscape", "Portrait 90°", "Inverted", "Portrait 270°"]; currentIndex: root.row ? root.row.transform : 0; accent: root.accent; enabled: !!root.row; onActivated: function(index) { root.edit("transform", index); } }
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CanvasIcon { symbol: "sun"; ink: "#a4a2b1"; Layout.preferredWidth: 18; Layout.preferredHeight: 18 }
            Text { text: "Brightness"; color: "#a4a2b1"; font.pixelSize: 11 }
            V.Slider {
                Layout.fillWidth: true; from: 0; to: 100; stepSize: 1; accent: root.accent
                enabled: root.brightness !== null; value: root.brightness === null ? 0 : root.brightness
                Accessible.name: "Selected display brightness"
                onMoved: root.queueBrightness(value)
            }
            Text { text: root.brightness === null ? "N/A" : root.brightness + "%"; color: "#a4a2b1"; font.pixelSize: 11 }
        }
        V.Surface {
            visible: !root.perMonitorWorkspaces
            Layout.fillWidth: true; implicitHeight: workspaces.implicitHeight + 16; border.color: "#37373f"
            ColumnLayout {
                id: workspaces; anchors.fill: parent; anchors.margins: 8; spacing: 8
                RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    CanvasLink { objectName: "stageWorkspaces"; Layout.fillWidth: true; symbol: "grid"; text: "Workspaces"; implicitHeight: 28; textSize: 13; accent: root.accent; onClicked: root.assignmentsOpen = !root.assignmentsOpen }
                    Repeater {
                        model: root.selectedWorkspaces.slice(0,3)
                        Rectangle {
                            required property string modelData
                            implicitWidth: 22; implicitHeight: 22; radius: 6
                            color: Qt.rgba(root.accent.r,root.accent.g,root.accent.b,.2)
                            Text { anchors.centerIn: parent; text: parent.modelData; color: root.accent; font.pixelSize: 11 }
                        }
                    }
                    Text { visible: root.selectedWorkspaces.length === 0; text: "Automatic"; color: "#a4a2b1"; font.pixelSize: 10 }
                    CanvasLink { text: ""; symbol: "chevron"; implicitWidth: 24; implicitHeight: 28; rotation: root.assignmentsOpen ? 90 : 0; accent: root.accent; Accessible.name: "Configure workspace destinations"; onClicked: root.assignmentsOpen = !root.assignmentsOpen }
                }
                ColumnLayout {
                    visible: root.assignmentsOpen; Layout.fillWidth: true; spacing: 8
                    Text { Layout.fillWidth: true; text: "Keeping the layout moves existing workspaces too. Disabled displays return their workspaces to Automatic."; color: "#a4a2b1"; font.pixelSize: 10; wrapMode: Text.WordWrap }
                    GridLayout {
                        Layout.fillWidth: true; columns: root.width < 340 ? 1 : 2; columnSpacing: 10; rowSpacing: 6
                        Repeater {
                            model: 10
                            RowLayout {
                                id: workspaceRow
                                required property int index
                                Layout.fillWidth: true; Layout.preferredWidth: 1
                                Text { text: String(workspaceRow.index + 1); color: "#a4a2b1"; font.pixelSize: 11; Layout.preferredWidth: 16 }
                                V.Choice {
                                    objectName: "workspaceDestination_" + (workspaceRow.index + 1)
                                    Layout.fillWidth: true; implicitHeight: 30
                                    model: ["Automatic"].concat(root.enabledNames); accent: root.accent
                                    Accessible.name: "Workspace " + (workspaceRow.index + 1) + " monitor"
                                    currentIndex: Math.max(0, model.indexOf(root.assignments[String(workspaceRow.index + 1)] || "Automatic"))
                                    onActivated: function(index) { root.assignWorkspace(workspaceRow.index + 1, index === 0 ? "" : root.enabledNames[index - 1]); }
                                }
                            }
                        }
                    }
                }
            }
        }
        V.Surface {
            objectName: "monitorWorkspaceSummary"
            visible: root.perMonitorWorkspaces
            Layout.fillWidth: true; implicitHeight: localWorkspaces.implicitHeight + 24
            ColumnLayout {
                id: localWorkspaces
                anchors.fill: parent; anchors.margins: 12; spacing: 10
                Text { text: "Workspace shortcuts"; color: "#eeedf3"; font.pixelSize: 13; font.weight: Font.Medium }
                V.Choice {
                    objectName: "workspaceShortcutMode"
                    Layout.fillWidth: true; implicitHeight: 32
                    model: ["Current monitor", "Choose monitors for shortcuts"]; accent: root.accent
                    currentIndex: root.shortcutMode === "pinned" ? 1 : 0
                    Accessible.name: "Workspace shortcut behavior"
                    onActivated: function(index) { root.shortcutMode = index === 1 ? "pinned" : "local"; root.dirty = true; }
                }
                Text {
                    Layout.fillWidth: true; wrapMode: Text.WordWrap; color: "#a4a2b1"; font.pixelSize: 11
                    text: root.shortcutMode === "pinned"
                        ? "Choose where Super + number opens that monitor’s local workspace. Disconnected displays fall back to the current monitor. Changes apply on Keep."
                        : "Super + number opens a workspace on the current monitor. Changes apply on Keep."
                }
                GridLayout {
                    visible: root.shortcutMode === "pinned"
                    Layout.fillWidth: true; columns: root.width < 340 ? 1 : 2; columnSpacing: 10; rowSpacing: 6
                    Repeater {
                        model: 10
                        RowLayout {
                            id: shortcutRow
                            required property int index
                            Layout.fillWidth: true; Layout.preferredWidth: 1
                            Text { text: shortcutRow.index === 9 ? "0" : String(shortcutRow.index + 1); color: "#a4a2b1"; font.pixelSize: 11; Layout.preferredWidth: 16 }
                            V.Choice {
                                objectName: "workspaceShortcutTarget_" + (shortcutRow.index + 1)
                                Layout.fillWidth: true; implicitHeight: 30
                                model: ["Current monitor"].concat(root.shortcutOutputs); accent: root.accent
                                currentIndex: Math.max(0, model.indexOf(root.shortcutTargets[String(shortcutRow.index + 1)] || "Current monitor"))
                                Accessible.name: "Super + " + (shortcutRow.index === 9 ? "0" : String(shortcutRow.index + 1)) + " monitor"
                                onActivated: function(index) { root.assignShortcut(shortcutRow.index + 1, index === 0 ? "" : root.shortcutOutputs[index - 1]); }
                            }
                        }
                    }
                }
                Text {
                    visible: root.shortcutMode === "pinned"
                    Layout.fillWidth: true; wrapMode: Text.WordWrap; color: "#a4a2b1"; font.pixelSize: 10
                    text: "Shift shortcuts still move windows to the current monitor’s local workspace. Space ownership stays managed by Omarchy."
                }
                Text { text: "Workspaces · " + root.selected; color: "#eeedf3"; font.pixelSize: 13; font.weight: Font.Medium }
                Text {
                    Layout.fillWidth: true; wrapMode: Text.WordWrap; color: "#a4a2b1"; font.pixelSize: 11
                    text: "Each display has its own workspaces 1–10. Omarchy remembers them when a display is reconnected."
                }
                Flow {
                    Layout.fillWidth: true; spacing: 6
                    Repeater {
                        model: 10
                        AbstractButton {
                            required property int index
                            objectName: "monitorWorkspace" + (index + 1)
                            readonly property int globalId: root.workspaceBlock === undefined ? -1 : root.workspaceBlock * 10 + index + 1
                            readonly property var currentMonitor: (root.backend.snapshot.monitors || []).find(function(m) { return m.name === root.selected; })
                            readonly property bool current: !!currentMonitor && currentMonitor.activeWorkspace === globalId
                            readonly property bool occupied: root.monitorWorkspaces.some(function(w) { return w.id === globalId; })
                            width: 26; height: 26; padding: 0
                            enabled: !!currentMonitor && currentMonitor.enabled && root.workspaceBlock !== undefined && !root.backend.busy && !root.backend.pendingLayout
                            Accessible.name: "Workspace " + (index + 1) + " on " + root.selected
                            onClicked: root.backend.perform({kind: "workspace-focus", monitor: root.selected, slot: index + 1})
                            background: Rectangle {
                                radius: 6; color: parent.current ? root.accent : Qt.rgba(root.accent.r, root.accent.g, root.accent.b, parent.hovered ? .28 : .12)
                                border.width: parent.occupied ? 1 : 0; border.color: root.accent
                                opacity: parent.enabled ? 1 : .4
                            }
                            contentItem: Text { text: parent.index + 1; color: parent.current ? "#202025" : root.accent; font.pixelSize: 11; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                        }
                    }
                }
                Text {
                    objectName: "monitorWorkspaceRange"
                    Layout.fillWidth: true; wrapMode: Text.WordWrap; color: "#a4a2b1"; font.pixelSize: 11
                    text: !root.row || !root.row.enabled ? "Display disabled · its workspaces return when it is enabled."
                        : root.workspaceBlock === undefined ? "Waiting for this display’s workspace set."
                        : "Workspace IDs " + (root.workspaceBlock * 10 + 1) + "–" + (root.workspaceBlock * 10 + 10) + " · " + root.monitorWorkspaces.length + " open"
                }
                Text {
                    objectName: "legacyWorkspaceNotice"
                    visible: root.legacyWorkspaceRules; Layout.fillWidth: true; wrapMode: Text.WordWrap
                    color: root.accent; font.pixelSize: 11
                    text: "Previous cross-display assignments no longer apply. Preview and Keep this layout to clear them; a copy is retained."
                }
            }
        }

    }
    Timer { id: brightnessDebounce; interval: 150; onTriggered: { if (root.pendingBrightness) root.backend.perform(root.pendingBrightness); root.pendingBrightness = null; } }
}
