pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../velunori.core/kit" as V
import "../Model.js" as Model

Item {
    id: root
    required property var backend
    property string preferredMonitor: ""
    property color accent: "#a0ddbf"
    property var draft: []
    property var assignments: ({})
    property string selected: ""
    property var brightness: null
    property bool dirty: false
    property var pendingBrightness: null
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
    implicitHeight: body.implicitHeight
    function reset() {
        draft = Model.clone(backend.snapshot.monitors || []);
        assignments = Model.clone((backend.snapshot.saved || {}).assignments || {});
        if (names.indexOf(selected) === -1) selected = names.indexOf(preferredMonitor) !== -1 ? preferredMonitor : (names[0] || "");
        dirty = false;
    }
    function edit(key, value) {
        var next = Model.clone(draft), target = next.find(function(item) { return item.name === selected; });
        if (!target) return;
        target[key] = value;
        draft = next; dirty = true;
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
        function onSnapshotChanged() { if (!root.dirty && !arrange.dragging && !root.backend.pendingLayout) root.reset(); }
        function onActionCompleted(request, response) {
            if (request.kind === "brightness" && request.monitor === root.selected && response.brightness !== undefined) root.brightness = response.brightness;
            if ((request.kind === "display-keep" || request.kind === "display-revert") && response.ok) root.dirty = false;
        }
    }
    ColumnLayout {
        id: body; width: parent.width; spacing: 14
        Text { text: "Your display layout"; color: "#eeedf3"; font.pixelSize: 18; font.weight: Font.DemiBold }
        Text { Layout.fillWidth: true; text: "Arrange, preview, then keep the changes. Unconfirmed layouts revert automatically."; color: "#a4a2b1"; font.pixelSize: 12; wrapMode: Text.WordWrap }
        MonitorLayout {
            id: arrange; objectName: "displayArrangement"
            Layout.fillWidth: true; monitors: root.draft; selected: root.selected; accent: root.accent
            onSelectedMonitor: function(name) { root.selected = name; }
            onMoved: function(name, x, y, threshold) { root.draft = Model.move(root.draft, name, x, y, threshold); root.dirty = true; }
        }
        RowLayout {
            Layout.fillWidth: true
            V.Choice { Layout.fillWidth: true; model: root.names; currentIndex: root.names.indexOf(root.selected); accent: root.accent; onActivated: function(index) { root.selected = root.names[index]; } }
            V.Toggle {
                accent: root.accent; checked: !!root.row && root.row.enabled
                enabled: !!root.row && (!root.row.enabled || root.enabledNames.length > 1)
                Accessible.name: "Display enabled"
                onClicked: root.edit("enabled", checked)
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Text { text: "Resolution"; color: "#a4a2b1"; font.pixelSize: 12 }
            V.Choice { objectName: "displayResolution"; Layout.fillWidth: true; model: root.resolutions; currentIndex: model.indexOf(root.resolution); accent: root.accent; onActivated: function(index) { root.edit("mode", Model.modeForResolution(root.row, root.resolutions[index])); } }
        }
        RowLayout {
            Layout.fillWidth: true
            Text { text: "Refresh rate"; color: "#a4a2b1"; font.pixelSize: 12 }
            V.Choice { objectName: "displayRefreshRate"; Layout.fillWidth: true; model: root.refreshModes.map(function(item) { return item.label; }); currentIndex: Math.max(0, root.refreshModes.findIndex(function(item) { return item.mode === root.row.mode; })); accent: root.accent; onActivated: function(index) { root.edit("mode", root.refreshModes[index].mode); } }
        }
        RowLayout {
            Layout.fillWidth: true
            Text { text: "Scale"; color: "#a4a2b1"; font.pixelSize: 12 }
            V.Choice { Layout.fillWidth: true; model: root.scales; currentIndex: root.row ? root.scales.indexOf(String(root.row.scale)) : -1; accent: root.accent; onActivated: function(index) { root.edit("scale", Number(root.scales[index])); } }
            V.Choice { Layout.fillWidth: true; model: ["Landscape", "Portrait 90°", "Inverted", "Portrait 270°"]; currentIndex: root.row ? root.row.transform : 0; accent: root.accent; onActivated: function(index) { root.edit("transform", index); } }
        }
        RowLayout {
            Text { text: "Brightness"; color: "#a4a2b1"; font.pixelSize: 12 }
            Item { Layout.fillWidth: true }
            Text { text: root.brightness === null ? "Unavailable on this display" : root.brightness + "%"; color: "#a4a2b1"; font.pixelSize: 12 }
        }
        V.Slider {
            Layout.fillWidth: true; from: 0; to: 100; stepSize: 1; accent: root.accent
            enabled: root.brightness !== null; value: root.brightness === null ? 0 : root.brightness
            Accessible.name: "Selected display brightness"
            onMoved: root.queueBrightness(value)
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#48464f" }
        RowLayout {
            Layout.fillWidth: true
            Text { text: "Workspace destinations"; color: "#eeedf3"; font.pixelSize: 15; font.weight: Font.DemiBold }
            Item { Layout.fillWidth: true }
            V.Button { text: showAssignments.checked ? "Hide" : "Configure"; implicitWidth: 90; implicitHeight: 30; accent: root.accent; onClicked: showAssignments.checked = !showAssignments.checked }
        }
        CheckBox { id: showAssignments; visible: false }
        Text { Layout.fillWidth: true; text: "Saved monitor rules apply to workspace placement after reload and creation."; color: "#a4a2b1"; font.pixelSize: 11; wrapMode: Text.WordWrap }
        ColumnLayout {
            visible: showAssignments.checked; Layout.fillWidth: true
            Repeater {
                model: 10
                RowLayout {
                    id: workspaceRow
                    required property int index
                    Layout.fillWidth: true
                    Text { text: "Workspace " + (workspaceRow.index + 1); color: "#eeedf3"; font.pixelSize: 12; Layout.preferredWidth: 110 }
                    V.Choice {
                        Layout.fillWidth: true; model: ["Automatic"].concat(root.enabledNames); accent: root.accent
                        currentIndex: Math.max(0, model.indexOf(root.assignments[String(workspaceRow.index + 1)] || "Automatic"))
                        onActivated: function(index) {
                            var next = Model.clone(root.assignments), key = String(workspaceRow.index + 1);
                            if (index === 0) delete next[key]; else next[key] = root.enabledNames[index - 1];
                            root.assignments = next; root.dirty = true;
                        }
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            V.Button { text: "Reset draft"; accent: root.accent; onClicked: root.reset() }
            Item { Layout.fillWidth: true }
            V.Button { text: "Preview layout"; primary: true; accent: root.accent; enabled: root.dirty && !root.backend.busy && !root.backend.pendingLayout; onClicked: root.backend.perform({kind: "display-preview", monitors: root.draft, assignments: root.assignments}) }
        }
    }
    Timer { id: brightnessDebounce; interval: 150; onTriggered: { if (root.pendingBrightness) root.backend.perform(root.pendingBrightness); root.pendingBrightness = null; } }
}
