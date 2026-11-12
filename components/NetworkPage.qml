pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../velunori.core/kit" as V
import "../Model.js" as Model

Item {
    id: root
    required property var backend
    property color accent: "#a0ddbf"
    readonly property var info: backend.snapshot.network || ({})
    property string provider: info.dnsProvider || "DHCP"
    implicitHeight: body.implicitHeight
    ColumnLayout {
        id: body; width: parent.width; spacing: 16
        RowLayout {
            Text { text: root.info.type || "Network"; color: "#eeedf3"; font.pixelSize: 18; font.weight: Font.DemiBold }
            Item { Layout.fillWidth: true }
            Text { text: root.info.speed > 0 ? root.info.speed + " Mbit/s" : ""; color: root.accent; font.pixelSize: 12 }
        }
        Text { Layout.fillWidth: true; text: root.info.connection || root.info.iface || "Disconnected"; color: "#a4a2b1"; font.pixelSize: 12; wrapMode: Text.WordWrap }
        V.Surface {
            Layout.fillWidth: true; implicitHeight: 140
            TrafficGraph { x: 12; y: 12; width: parent.width - 24; height: 78; samples: root.backend.history; downloadColor: root.accent }
            RowLayout {
                x: 14; y: 104; width: parent.width - 28
                Text { text: "↓ " + Model.rate(root.backend.downloadRate); color: root.accent; font.pixelSize: 13 }
                Item { Layout.fillWidth: true }
                Text { text: "↑ " + Model.rate(root.backend.uploadRate); color: Model.secondaryAccent(root.accent); font.pixelSize: 13 }
            }
        }
        Repeater {
            model: [
                ["IP address", root.info.ip || "—"], ["Gateway", root.info.gateway || "—"],
                ["Ping", root.info.ping !== null && root.info.ping !== undefined ? root.info.ping + " ms" : "—"],
                ["Packet loss (last probe)", root.info.packetLoss !== undefined ? root.info.packetLoss + "%" : "—"],
                ["Downloaded · this interface", Model.bytes(root.backend.network.rx)],
                ["Uploaded · this interface", Model.bytes(root.backend.network.tx)]
            ]
            RowLayout {
                id: detailRow
                required property var modelData
                Layout.fillWidth: true
                Text { text: detailRow.modelData[0]; color: "#a4a2b1"; font.pixelSize: 12 }
                Item { Layout.fillWidth: true }
                Text { text: detailRow.modelData[1]; color: "#eeedf3"; font.pixelSize: 12 }
            }
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#48464f" }
        Text { text: "DNS"; color: root.accent; font.pixelSize: 11; font.letterSpacing: 2 }
        V.Choice { Layout.fillWidth: true; model: ["DHCP", "Cloudflare", "Google", "Custom"]; currentIndex: Math.max(0, model.indexOf(root.provider)); accent: root.accent; onActivated: function(index) { root.provider = model[index]; } }
        TextField {
            id: servers; visible: root.provider === "Custom"; Layout.fillWidth: true
            placeholderText: "1.1.1.1  2606:4700:4700::1111"
            color: "#eeedf3"; selectionColor: root.accent
            background: Rectangle { radius: 10; color: "#29292f"; border.color: "#48464f" }
        }
        Text { Layout.fillWidth: true; text: "Current servers: " + (root.info.dnsServers || []).join(", "); color: "#a4a2b1"; font.pixelSize: 11; wrapMode: Text.WordWrap }
        V.Button { text: "Apply DNS"; primary: true; accent: root.accent; enabled: !root.backend.busy && !root.backend.pendingLayout; onClicked: root.backend.perform({kind: "dns", provider: root.provider, servers: servers.text}) }
    }
}
