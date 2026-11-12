pragma ComponentBehavior: Bound
import QtQuick
import "../../velunori.core/kit" as V
import "../Model.js" as Model

V.Surface {
    id: root
    property var monitors: []
    property string selected: ""
    property color accent: "#a0ddbf"
    property bool dragging: false
    readonly property var extent: Model.bounds(monitors)
    readonly property real zoom: Math.min((width - 40) / Math.max(1, extent.width), 155 / Math.max(1, extent.height))
    implicitHeight: 200
    clip: true
    signal moved(string name, real x, real y, real threshold)
    signal selectedMonitor(string name)
    Text { x: 14; y: 12; text: "Drag displays · edges snap on release"; color: "#a4a2b1"; font.pixelSize: 11 }
    Repeater {
        model: root.monitors.filter(function(row) { return row.enabled; })
        Rectangle {
            id: tile
            required property var modelData
            property bool moving: false
            readonly property var size: Model.logicalSize(modelData)
            x: 20 + (modelData.x - root.extent.x) * root.zoom
            y: 34 + (modelData.y - root.extent.y) * root.zoom
            width: Math.max(32, size.width * root.zoom); height: Math.max(22, size.height * root.zoom)
            radius: 8; color: root.selected === modelData.name ? "#3b4642" : "#33323c"
            border.color: root.selected === modelData.name ? root.accent : "#777381"
            Text { anchors.centerIn: parent; text: tile.modelData.name; color: "#eeedf3"; font.pixelSize: 11; elide: Text.ElideRight; width: parent.width - 8; horizontalAlignment: Text.AlignHCenter }
            MouseArea {
                anchors.fill: parent
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                drag.target: tile
                onPressed: { tile.moving = true; root.dragging = true; root.selectedMonitor(tile.modelData.name); }
                onReleased: {
                    var logicalX = (tile.x - 20) / root.zoom + root.extent.x;
                    var logicalY = (tile.y - 34) / root.zoom + root.extent.y;
                    tile.moving = false;
                    root.moved(tile.modelData.name, logicalX, logicalY, 12 / root.zoom);
                    root.dragging = false;
                }
                onCanceled: { root.moved(tile.modelData.name, tile.modelData.x, tile.modelData.y, 0); root.dragging = false; }
            }
        }
    }
}
