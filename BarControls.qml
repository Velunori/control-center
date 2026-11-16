pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons
import qs.Ui
import "../lib/kit" as V
import "components"
import "Model.js" as Model

Item {
    id: root
    property var bar: null
    required property var backend
    property bool showTraffic: true
    property bool opened: false
    property string currentPage: "overview"
    readonly property bool networkActive: opened && currentPage === "network"
    readonly property bool controlsActive: opened && !networkActive
    implicitWidth: showTraffic ? 132 : 34
    implicitHeight: bar ? bar.barSize : 40
    signal requested(string page)
    V.Theme { id: designTokens; bar: root.bar }
    WidgetButton {
        id: graphButton; objectName: "trafficButton"
        visible: root.showTraffic
        x: 0; width: 96; height: root.height
        bar: root.bar; labelVisible: false; hasVisualContent: true
        active: root.networkActive
        Rectangle { objectName: "trafficUnderline"; x: 3; y: parent.height - 4; width: parent.width - 6; height: 2; radius: 1; color: designTokens.accent; visible: root.networkActive }
        tooltipText: "Download " + Model.rate(root.backend.downloadRate) + " · Upload " + Model.rate(root.backend.uploadRate)
        onPressed: function(button) { if (button === Qt.LeftButton) root.requested("network"); }
        TrafficGraph { x: 3; y: 8; width: 42; height: parent.height - 16; samples: root.backend.history; downloadColor: designTokens.accent }
        Column {
            x: 50; anchors.verticalCenter: parent.verticalCenter; spacing: 2
            Text { width: 44; elide: Text.ElideRight; text: "↓ " + Model.rate(root.backend.downloadRate).replace("/s", ""); color: designTokens.accent; font.pixelSize: 9 }
            Text { width: 44; elide: Text.ElideRight; text: "↑ " + Model.rate(root.backend.uploadRate).replace("/s", ""); color: designTokens.secondaryAccent; font.pixelSize: 9 }
        }
    }
    WidgetButton {
        objectName: "controlCenterButton"
        x: root.showTraffic ? 98 : 0; width: Style.bar.iconSlot; height: root.height
        bar: root.bar; labelVisible: false; hasVisualContent: true; active: root.controlsActive
        tooltipText: "Velunori Control Center"
        onPressed: function(button) { if (button === Qt.LeftButton) root.requested("overview"); }
        Rectangle { anchors.centerIn: parent; width: Math.min(Style.bar.iconSlot, root.height - 4); height: width; radius: 10; color: root.controlsActive ? "#37363f" : "transparent"; border.color: root.controlsActive ? designTokens.accent : "transparent" }
        OpticalGlyph {
            objectName: "controlCenterGlyph"
            anchors.centerIn: parent; width: Style.bar.iconCanvas; height: width
            text: "\uf013"; color: designTokens.text
            fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
            fontSize: Style.bar.iconFont; paintedSize: Style.bar.iconSize
        }
    }
}
