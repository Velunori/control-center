import QtQuick
import QtQuick.Controls
import "../Model.js" as Model

Text {
    id: root
    property var entry: ({})
    property var devices: []
    property bool application: false
    readonly property string fullName: String((entry || {}).label || (entry || {}).name || "Unavailable")
    text: application ? fullName : Model.audioLabel(entry, devices)
    textFormat: Text.PlainText
    color: "#eeedf3"; font.pixelSize: 12; elide: Text.ElideRight
    HoverHandler { id: hover }
    ToolTip {
        visible: hover.hovered; delay: 500
        width: Math.min(360, Math.max(240, root.width))
        text: root.fullName
        contentItem: Text { text: root.fullName; textFormat: Text.PlainText; wrapMode: Text.WrapAnywhere; color: "#eeedf3"; font.pixelSize: 12 }
        background: Rectangle { color: "#29292f"; radius: 10; border.color: "#48464f" }
    }
}
