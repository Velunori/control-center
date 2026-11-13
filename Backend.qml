import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    visible: false
    property bool active: false
    property bool trafficEnabled: true
    property var snapshot: ({audio: {outputs: [], inputs: [], streams: []}, monitors: [], workspaces: [], saved: {assignments: {}}})
    property var network: ({})
    property var history: []
    property var previousSample: null
    property real downloadRate: 0
    property real uploadRate: 0
    property string errorText: ""
    property var queue: []
    property var pendingLayout: null
    property int revision: 0
    readonly property bool busy: actionProcess.running
    readonly property string helper: decodeURIComponent(Qt.resolvedUrl("backend.py").toString().replace(/^(file|qs):\/\//, ""))
    signal actionCompleted(var request, var result)
    // Read the transaction independently of slow device snapshots, including
    // when the panel is closed or the shell was recreated by a monitor change.
    FileView {
        id: pendingFile
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/velunori/control-center/pending.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { var value = JSON.parse(text()); root.pendingLayout = value.ready === false || value.expires <= Date.now() / 1000 ? null : value; }
            catch (error) { root.pendingLayout = null; }
        }
        onLoadFailed: root.pendingLayout = null
    }
    Timer { interval: 250; running: true; repeat: true; triggeredOnStart: true; onTriggered: pendingFile.reload() }
    function refresh() { if (active && !snapshotProcess.running && !actionProcess.running) snapshotProcess.running = true; }
    function acceptNetwork(sample) {
        if (previousSample && sample.iface === previousSample.iface && sample.time > previousSample.time) {
            let elapsed = sample.time - previousSample.time;
            downloadRate = Math.max(0, ((sample.rx || 0) - (previousSample.rx || 0)) / elapsed);
            uploadRate = Math.max(0, ((sample.tx || 0) - (previousSample.tx || 0)) / elapsed);
        } else { downloadRate = 0; uploadRate = 0; history = []; }
        previousSample = sample;
        network = sample;
        history = history.concat([{down: downloadRate, up: uploadRate}]).slice(-32);
    }
    function perform(request) {
        revision++;
        errorText = "";
        var key = request.kind + ":" + (request.target || request.monitor || "");
        var next = queue.filter(function(item) { return item.key !== key; });
        next.push({key: key, request: request});
        queue = next;
        drain();
    }
    function drain() {
        if (actionProcess.running || queue.length === 0) return;
        actionProcess.request = queue[0].request;
        queue = queue.slice(1);
        actionProcess.result = "";
        actionProcess.running = true;
    }
    function clearError() { errorText = ""; }
    onActiveChanged: if (active) refresh()
    Timer { interval: 2500; running: root.active; repeat: true; onTriggered: root.refresh() }
    Timer {
        interval: 2000; running: root.active || root.trafficEnabled; repeat: true; triggeredOnStart: true
        onTriggered: if (!networkProcess.running) networkProcess.running = true
    }
    Process {
        id: snapshotProcess
        property int revision: 0
        command: ["python3", root.helper, "snapshot"]
        onStarted: revision = root.revision
        stdout: StdioCollector {
            onStreamFinished: {
                if (actionProcess.running || snapshotProcess.revision !== root.revision) return;
                try { let result = JSON.parse(text); if (result.audio) { root.snapshot = result; } }
                catch (error) { root.errorText = "Could not refresh device information."; }
            }
        }
    }
    Process {
        id: networkProcess
        command: ["python3", root.helper, "network"]
        stdout: StdioCollector { onStreamFinished: { try { root.acceptNetwork(JSON.parse(text)); } catch (error) {} } }
    }
    Process {
        id: actionProcess
        property var request: ({})
        property string result: ""
        command: ["python3", root.helper, "action"]
        stdinEnabled: true
        onStarted: write(JSON.stringify(request) + "\n")
        stdout: StdioCollector { onStreamFinished: actionProcess.result = text; }
        onExited: function(exitCode) {
            var response = {};
            try { response = JSON.parse(result); } catch (error) { response = {ok: false, error: "Device action failed."}; }
            if (exitCode !== 0 || !response.ok) root.errorText = response.error || "Device action failed.";
            if (response.pending) root.pendingLayout = response.pending;
            if (request.kind === "display-keep" || request.kind === "display-revert") root.pendingLayout = null;
            root.actionCompleted(request, response);
            Qt.callLater(function() { root.drain(); root.refresh(); });
        }
    }
}
