import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

AbstractButton {
    id: root
    property string symbol: ""
    property color accent: "#a0ddbf"
    property bool arrow: false
    property bool expanded: false
    property int textSize: 14
    implicitHeight: 34
    implicitWidth: content.implicitWidth + 12
    leftPadding: 6; rightPadding: 6
    Accessible.name: text
    hoverEnabled: true
    contentItem: RowLayout {
        id: content; spacing: 9
        CanvasIcon { visible: root.symbol !== ""; symbol: root.symbol; ink: root.accent; Layout.preferredWidth: 20; Layout.preferredHeight: 20 }
        Text { Layout.fillWidth: true; text: root.text; color: "#eeedf3"; font.pixelSize: root.textSize; font.weight: Font.Medium; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
        CanvasIcon { visible: root.arrow; rotation: root.expanded ? 90 : 0; symbol: "chevron"; ink: "#a4a2b1"; Layout.preferredWidth: 15; Layout.preferredHeight: 15 }
    }
    background: Rectangle { radius: 8; color: root.down ? "#414049" : root.hovered ? "#34343c" : "transparent"; border.width: root.activeFocus ? 1 : 0; border.color: root.accent }
}
