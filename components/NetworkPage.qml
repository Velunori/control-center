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
    readonly property bool connected: !!info.iface
    property string provider: info.dnsProvider || "DHCP"
    property bool detailsOpen: false
    property bool dnsOpen: false
    implicitHeight: body.implicitHeight
    function applyDNS() { backend.perform({kind: "dns", provider: provider, servers: servers.text}); }
    ColumnLayout {
        id: body; width: parent.width; spacing: 10
        V.Surface {
            Layout.fillWidth: true; implicitHeight: 66; border.color: "#3b3b45"
            RowLayout {
                anchors.fill: parent; anchors.margins: 12; spacing: 12
                CanvasIcon { symbol: root.info.type === "Wi-Fi" ? "network" : "ethernet"; ink: root.accent; Layout.preferredWidth: 28; Layout.preferredHeight: 28 }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 4
                    RowLayout {
                        Rectangle { implicitWidth: 6; implicitHeight: 6; radius: 3; color: root.connected ? "#a0ddbf" : "#777381" }
                        Text { text: root.connected ? root.info.type || "Network" : "Disconnected"; color: "#eeedf3"; font.pixelSize: 16; font.weight: Font.DemiBold }
                    }
                    Text { Layout.fillWidth: true; text: root.info.connection || root.info.iface || "No active connection"; color: "#a4a2b1"; font.pixelSize: 11; elide: Text.ElideRight }
                }
                Text { visible: root.info.speed > 0; text: root.info.speed >= 1000 ? Number(root.info.speed / 1000).toFixed(1).replace(".0", "") + " Gbit/s" : root.info.speed + " Mbit/s"; color: root.accent; font.pixelSize: 12 }
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 16
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: (root.width - 33) / 2; spacing: 3
                Text { text: "↓  Download"; color: root.accent; font.pixelSize: 11 }
                Text { text: Model.rate(root.backend.downloadRate); color: root.accent; font.pixelSize: 23; font.weight: Font.DemiBold }
            }
            Rectangle { implicitWidth: 1; Layout.preferredHeight: 36; color: "#3b3b45" }
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: (root.width - 33) / 2; spacing: 3
                Text { text: "↑  Upload"; color: Model.secondaryAccent(root.accent); font.pixelSize: 11 }
                Text { text: Model.rate(root.backend.uploadRate); color: Model.secondaryAccent(root.accent); font.pixelSize: 23; font.weight: Font.DemiBold }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true; spacing: 4
            TrafficGraph { id: chart; Layout.fillWidth: true; Layout.preferredHeight: 116; samples: root.backend.history; downloadColor: root.accent; detailed: true }
            RowLayout {
                Layout.fillWidth: true
                Text { text: "Live · 2 s sampling"; color: "#a4a2b1"; font.pixelSize: 10 }
                Item { Layout.fillWidth: true }
                Text { text: "Scale " + Model.rate(chart.peak); color: "#a4a2b1"; font.pixelSize: 10 }
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 10
            Repeater {
                model: [
                    {label: "Ping", value: root.info.ping !== null && root.info.ping !== undefined ? Number(root.info.ping).toFixed(1) + " ms" : "—", note: "Latest probe"},
                    {label: "Loss", value: root.info.packetLoss !== undefined ? root.info.packetLoss + "%" : "—", note: "Latest probe"},
                    {label: "Transferred", value: Model.bytes((root.backend.network.rx || 0) + (root.backend.network.tx || 0)), note: "Interface total"}
                ]
                ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true; Layout.preferredWidth: (root.width - 20) / 3; spacing: 3
                    Text { text: parent.modelData.label; color: "#a4a2b1"; font.pixelSize: 11 }
                    Text { text: parent.modelData.value; color: "#eeedf3"; font.pixelSize: 16; font.weight: Font.DemiBold }
                    Text { text: parent.modelData.note; color: "#a4a2b1"; font.pixelSize: 10 }
                }
            }
        }
        V.Surface {
            Layout.fillWidth: true; implicitHeight: connection.implicitHeight + 12; border.color: "#3b3b45"
            ColumnLayout {
                id: connection; anchors.fill: parent; anchors.margins: 6; spacing: 6
                CanvasLink { objectName: "networkDetails"; Layout.fillWidth: true; text: "Connection details"; arrow: true; expanded: root.detailsOpen; accent: root.accent; onClicked: root.detailsOpen = !root.detailsOpen }
                ColumnLayout {
                    visible: root.detailsOpen; Layout.fillWidth: true; Layout.margins: 6; spacing: 8
                    Repeater {
                        model: [["IP address", root.info.ip || "—"], ["Gateway", root.info.gateway || "—"], ["Interface", root.info.iface || "—"], ["Downloaded", Model.bytes(root.backend.network.rx)], ["Uploaded", Model.bytes(root.backend.network.tx)]]
                        RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            Text { text: parent.modelData[0]; color: "#a4a2b1"; font.pixelSize: 11 }
                            Item { Layout.fillWidth: true }
                            Text { Layout.maximumWidth: root.width * .65; text: parent.modelData[1]; color: "#eeedf3"; font.pixelSize: 11; wrapMode: Text.WrapAnywhere }
                        }
                    }
                }
            }
        }
        V.Surface {
            Layout.fillWidth: true; implicitHeight: dns.implicitHeight + 12; border.color: "#3b3b45"
            ColumnLayout {
                id: dns; anchors.fill: parent; anchors.margins: 6; spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    CanvasLink { objectName: "networkDNS"; Layout.fillWidth: true; text: "DNS settings"; arrow: true; expanded: root.dnsOpen; accent: root.accent; onClicked: root.dnsOpen = !root.dnsOpen }
                    Text { text: root.provider === "DHCP" ? "Automatic" : root.provider; color: "#a4a2b1"; font.pixelSize: 11; rightPadding: 8 }
                }
                ColumnLayout {
                    visible: root.dnsOpen; Layout.fillWidth: true; Layout.margins: 6; spacing: 10
                    V.Choice { Layout.fillWidth: true; model: ["DHCP", "Cloudflare", "Google", "Custom"]; currentIndex: Math.max(0, model.indexOf(root.provider)); accent: root.accent; onActivated: function(index) { root.provider = model[index]; } }
                    TextField {
                        id: servers; visible: root.provider === "Custom"; Layout.fillWidth: true; implicitHeight: 40; leftPadding: 12; rightPadding: 12
                        placeholderText: "1.1.1.1  2606:4700:4700::1111"; placeholderTextColor: "#a4a2b1"; color: "#eeedf3"; selectionColor: root.accent
                        background: Rectangle { radius: 10; color: "#202026"; border.color: servers.activeFocus ? root.accent : "#48464f" }
                    }
                    Text { Layout.fillWidth: true; text: "Current servers\n" + ((root.info.dnsServers || []).join("\n") || "Unavailable"); color: "#a4a2b1"; font.pixelSize: 11; wrapMode: Text.WrapAnywhere }
                }
            }
        }
    }
}
