//@ pragma OmarchyLoadPatch
import Quickshell
import QtQuick
import "velunori.control-center"
import "velunori.control-center/components"
ShellRoot {
    property string failure: ""
    property bool uiDone: false
    property bool rpcDone: false
    function check(value, message) { if (!value) failure += message + "; "; }
    function finish() {
        if (!uiDone || !rpcDone) return;
        console.log(failure ? "CONTROL_CENTER_TEST_FAILED: " + failure : "CONTROL_CENTER_TEST_PASSED");
        if (!Quickshell.env("VELUNORI_PREVIEW_PATH")) Qt.quit();
        else { content.page = Quickshell.env("VELUNORI_PREVIEW_PAGE") || "overview"; capture.start(); }
    }
    Backend {
        id: transport
        trafficEnabled: false
        onActionCompleted: function(request, response) {
            check(response.ok && response.brightness === 65 && response.monitor === "DP-1", "actual Python RPC transport");
            rpcDone = true; finish();
        }
    }
    Timer { interval: 80; running: true; onTriggered: transport.perform({kind: "brightness", monitor: "DP-1"}) }
    QtObject {
        id: host
        property var velunori: ({apiVersion: 1, style: "orbit", accentName: "mint", motion: false})
        property var desktopState: ({nightlight: true, nightlightAvailable: true, dnd: false, dndAvailable: true, stayAwake: false, stayAwakeAvailable: true})
        function setDesktopToggle(name, enabled) { var next = JSON.parse(JSON.stringify(desktopState)); next[name] = enabled; desktopState = next; return true; }
        function previewAppearance(value) { return true; }
        function applyAppearance(value) { return true; }
        function clearAppearancePreview() {}
    }
    QtObject {
        id: fake
        property bool busy: false
        property string errorText: ""
        property var pendingLayout: null
        property var lastRequest: ({})
        property var history: [{down: 1000, up: 300}, {down: 6000, up: 1000}, {down: 3500, up: 1800}, {down: 8000, up: 500}]
        property real downloadRate: 8000
        property real uploadRate: 500
        property var network: ({rx: 12345678, tx: 1234567})
        property var snapshot: ({
            audio: {defaultOutput: "speakers", volumeOutput: "speakers", defaultInput: "microphone",
                outputs: [{id: "1", name: "speakers", label: "Desktop speakers", volume: .65, muted: false}, {id: "2", name: "headphones", label: "USB headphones", volume: .4, muted: false}],
                inputs: [{id: "3", name: "microphone", label: "USB microphone", volume: .7, muted: false}],
                streams: [{id: "4", name: "4", label: "Browser", volume: .6, muted: false}]},
            monitors: [{name: "DP-1", description: "Main display", x: 0, y: 0, width: 2560, height: 1440, mode: "2560x1440@144", modes: ["2560x1440@144", "1920x1080@60"], scale: 1, transform: 0, enabled: true},
                {name: "DP-2", description: "Secondary display", x: 2560, y: 360, width: 1920, height: 1080, mode: "1920x1080@60", modes: ["1920x1080@60"], scale: 1, transform: 0, enabled: true}],
            workspaces: [], saved: {assignments: {"1": "DP-1", "2": "DP-2"}},
            network: {type: "Ethernet", iface: "enp1s0", ip: "192.0.2.10", gateway: "192.0.2.1", connection: "Wired connection", speed: 1000, ping: 9.6, packetLoss: 0, dnsProvider: "DHCP", dnsServers: ["192.0.2.1"]}
        })
        signal actionCompleted(var request, var response)
        function refresh() {}
        function perform(request) { lastRequest = request; if (request.kind === "brightness") actionCompleted(request, {ok: true, brightness: 65}); }
    }
    FloatingWindow {
        visible: true; implicitWidth: 600; implicitHeight: 740; color: "transparent"
        Rectangle {
            id: surface
            anchors.fill: parent; radius: 18; color: "#202026"; border.color: "#48464f"
            Content { id: content; anchors.fill: parent; anchors.margins: 20; backend: fake; bar: host; active: true; preferredMonitor: "DP-1" }
        }
    }
    MixerRow { id: mixer; width: 450; backend: fake; entry: fake.snapshot.audio.outputs[0] }
    Timer {
        interval: 200; running: true
        onTriggered: {
            mixer.setVolume(.75);
            check(fake.lastRequest.kind === "volume" && fake.lastRequest.target === "speakers", "inline mixer command");
            host.setDesktopToggle("dnd", true);
            check(host.desktopState.dnd, "live desktop toggle");
            content.page = "displays";
            content.page = "audio";
            content.page = "network";
            content.page = "appearance";
            content.page = "tools";
            content.page = "overview";
            uiDone = true;
            finish();
        }
    }
    Timer {
        id: capture; interval: 150
        onTriggered: surface.grabToImage(function(result) { result.saveToFile(Quickshell.env("VELUNORI_PREVIEW_PATH")); Qt.quit(); })
    }
    Timer { interval: 5000; running: true; onTriggered: { console.log("CONTROL_CENTER_TEST_FAILED: transport timeout"); Qt.quit(); } }
}
