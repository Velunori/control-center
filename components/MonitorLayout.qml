pragma ComponentBehavior: Bound
import QtQuick
import "../../velunori.core/kit" as V
import "../Model.js" as Model

V.Surface {
    id: root
    property var monitors: []
    property string selected: ""
    property color accent: "#a0ddbf"
    property bool interactive: true
    property bool showHint: true
    property bool dragging: false
    property bool dragMoved: false
    property string dragName: ""
    property var dragRows: []
    property var dragStart: ({x: 0, y: 0})
    property var dragOrigin: ({x: 0, y: 0})
    property var frozenExtent: ({x: 0, y: 0, width: 1, height: 1})
    property real frozenZoom: 1
    property var preview: ({rows: [], guides: []})
    readonly property var shown: dragging ? preview.rows : monitors
    readonly property var extent: dragging ? frozenExtent : Model.bounds(monitors)
    readonly property real paddingTop: showHint ? 40 : 10
    readonly property real zoom: dragging ? frozenZoom : Math.max(.001, Math.min((width - 48) / Math.max(1, extent.width), (height - paddingTop - 18) / Math.max(1, extent.height)))
    readonly property real offsetX: (width - extent.width * zoom) / 2
    readonly property real offsetY: paddingTop + (height - paddingTop - 18 - extent.height * zoom) / 2
    readonly property real snapDistance: 16 / zoom
    implicitHeight: 200
    clip: true
    signal moved(string name, real x, real y, real threshold)
    signal selectedMonitor(string name)
    function beginDrag(name, point) {
        if (!interactive) return;
        var row = monitors.find(function(item) { return item.name === name; });
        if (!row) return;
        frozenExtent = Model.bounds(monitors); frozenZoom = zoom;
        dragRows = Model.clone(monitors); dragMoved = false; dragName = name; dragStart = point;
        dragOrigin = {x: row.x, y: row.y}; preview = {rows: dragRows, guides: []};
        dragging = true;
    }
    function updateDrag(point, free) {
        if (!dragging) return;
        if (!dragMoved && Math.hypot(point.x - dragStart.x, point.y - dragStart.y) < 4) return;
        dragMoved = true;
        preview = Model.placement(dragRows, dragName, dragOrigin.x + (point.x - dragStart.x) / zoom,
                                  dragOrigin.y + (point.y - dragStart.y) / zoom, snapDistance, free);
    }
    function finishDrag(commit) {
        if (!dragging) return;
        var row = preview.rows.find(function(item) { return item.name === root.dragName; });
        if (commit && dragMoved && row) moved(dragName, row.x, row.y, snapDistance);
        dragging = false; dragName = ""; preview = {rows: [], guides: []};
    }
    Text { visible: root.showHint; x: 14; y: 12; text: root.dragging ? "Corners & centers snap · hold Alt to move freely" : "Drag displays · magnetic corners & centers"; color: "#a4a2b1"; font.pixelSize: 11 }
    Repeater {
        // Keep delegates alive while preview geometry changes.
        model: root.monitors.filter(function(row) { return row.enabled; })
        Rectangle {
            id: tile
            required property var modelData
            readonly property var row: root.shown.find(function(item) { return item.name === tile.modelData.name; }) || modelData
            readonly property var size: Model.logicalSize(row)
            x: root.offsetX + (row.x - root.extent.x) * root.zoom
            y: root.offsetY + (row.y - root.extent.y) * root.zoom
            width: Math.max(12, size.width * root.zoom); height: Math.max(12, size.height * root.zoom)
            z: root.dragName === modelData.name ? 2 : 1
            radius: 7; color: root.selected === modelData.name ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, .14) : "#33323c"
            border.width: root.selected === modelData.name ? 2 : 1
            border.color: root.selected === modelData.name ? root.accent : "#777381"
            Column {
                anchors.centerIn: parent; width: parent.width - 12; spacing: 4
                Text { width: parent.width; text: tile.row.name; color: "#eeedf3"; font.pixelSize: 12; font.weight: Font.Medium; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter }
                Text { visible: tile.height > 65 && tile.width > 100; width: parent.width; text: Model.modeParts(tile.row.mode).resolution.replace("x", " × "); color: "#a4a2b1"; font.pixelSize: 10; horizontalAlignment: Text.AlignHCenter }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: root.interactive ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.PointingHandCursor
                preventStealing: root.interactive
                onPressed: function(mouse) { root.selectedMonitor(tile.modelData.name); root.beginDrag(tile.modelData.name, mapToItem(root, mouse.x, mouse.y)); }
                onPositionChanged: function(mouse) { if (pressed) root.updateDrag(mapToItem(root, mouse.x, mouse.y), !!(mouse.modifiers & Qt.AltModifier)); }
                onReleased: root.finishDrag(true)
                onCanceled: root.finishDrag(false)
            }
        }
    }
    Canvas {
        id: alignment
        anchors.fill: parent; z: 3; visible: root.dragging
        Connections { target: root; function onPreviewChanged() { alignment.requestPaint(); } function onDraggingChanged() { alignment.requestPaint(); } }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var c = getContext("2d"); c.reset();
            c.strokeStyle = root.accent; c.lineWidth = 1.4; c.setLineDash([4, 4]);
            for (var guide of root.preview.guides) {
                var x = root.offsetX + ((guide.axis === "x" ? guide.value : guide.from) - root.extent.x) * root.zoom;
                var y = root.offsetY + ((guide.axis === "y" ? guide.value : guide.from) - root.extent.y) * root.zoom;
                c.beginPath();
                if (guide.axis === "x") { c.moveTo(x, y - 10); c.lineTo(x, y + (guide.to - guide.from) * root.zoom + 10); }
                else { c.moveTo(x - 10, y); c.lineTo(x + (guide.to - guide.from) * root.zoom + 10, y); }
                c.stroke();
            }
        }
    }
}
