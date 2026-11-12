pragma ComponentBehavior: Bound
import QtQuick
import qs.Ui
import "../velunori.core/kit" as V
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
        Rectangle { anchors.fill: parent; anchors.margins: 2; radius: 9; color: root.networkActive ? "#37363f" : "transparent"; border.color: root.networkActive ? designTokens.accent : "transparent" }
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
        x: root.showTraffic ? 98 : 0; width: 34; height: root.height
        bar: root.bar; labelVisible: false; hasVisualContent: true; active: root.controlsActive
        tooltipText: "Velunori Control Center"
        onPressed: function(button) { if (button === Qt.LeftButton) root.requested("overview"); }
        Rectangle { anchors.centerIn: parent; width: 28; height: 28; radius: 10; color: root.controlsActive ? "#37363f" : "transparent"; border.color: root.controlsActive ? designTokens.accent : "transparent" }
        Image { anchors.centerIn: parent; width: 16; height: 16; source: "../velunori.core/assets/settings.svg"; sourceSize: Qt.size(32, 32) }
    }
}
