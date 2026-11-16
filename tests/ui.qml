//@ pragma OmarchyLoadPatch
import Quickshell
import QtQuick
import qs.Commons
import Quickshell.Io
import QtTest
import Velunori.TestInput
import "velunori.control-center"
import "velunori.control-center/components"
ShellRoot {
    id: testRoot
    property string failure: ""
    property bool uiDone: false
    property int appearanceClears: 0
    property bool rpcDone: false
    property bool recoveryDone: false
    property bool recoverySeen: false
    function check(value, message) { if (!value) failure += message + "; "; }
    function findItem(parent, name) {
        if (parent.objectName === name) return parent;
        var children = parent.children || [];
        for (var i = 0; i < children.length; i++) { var found = findItem(children[i], name); if (found) return found; }
        return null;
    }
    function findItems(parent, name) {
        var results = parent.objectName === name ? [parent] : [];
        for (var child of (parent.children || [])) results = results.concat(findItems(child, name));
        return results;
    }
    function finish() {
        if (!uiDone || !rpcDone || !recoveryDone) return;
        console.log(failure ? "CONTROL_CENTER_TEST_FAILED: " + failure : "CONTROL_CENTER_TEST_PASSED");
        if (!Quickshell.env("VELUNORI_PREVIEW_PATH")) Qt.quit();
        else {
            content.page = Quickshell.env("VELUNORI_PREVIEW_PAGE") || "overview";
            if (content.page === "displays") {
                if (Quickshell.env("VELUNORI_PREVIEW_SHORTCUTS")) {
                    var example = JSON.parse(JSON.stringify(fake.snapshot));
                    example.workspacePolicy = {mode:"per-monitor",blocks:{"DP-1":0,"DP-2":1}};
                    example.saved = {workspaceShortcutMode:"pinned",workspaceShortcutTargets:{"1":"DP-1","2":"DP-2"}};
                    fake.snapshot = example;
                }
                findItem(content, "displayEditor").reset();
            }
            if (Quickshell.env("VELUNORI_PREVIEW_DRAG")) Qt.callLater(function() {
                var diagram = findItem(content, "displayArrangement");
                if (diagram) { diagram.beginDrag("DP-2", {x: 100, y: 100}); diagram.updateDrag({x: 100, y: 100 - 350 * diagram.zoom}, false); }
            });
            capture.start();
        }
    }
    // Simulate a transaction left by a previous shell process. The closed,
    // inactive backend must discover it without a device snapshot or an RPC.
    Process {
        running: true
        command: ["python3", "-c", "import os,json,time; from pathlib import Path; p=Path(os.environ['XDG_STATE_HOME'])/'velunori/control-center/pending.json'; p.parent.mkdir(parents=True,exist_ok=True); p.write_text(json.dumps(dict(token='recovery-fixture',ready=True,expires=time.time()+15,confirmationMonitor='DP-1'))); time.sleep(1.5); p.unlink(); time.sleep(0.7)"]
        onExited: {
            check(testRoot.recoverySeen, "inactive backend recovers persisted preview after shell restart");
            check(transport.pendingLayout === null, "confirmation disappears when transaction file is removed");
            testRoot.recoveryDone = true;
            testRoot.finish();
        }
    }
    Connections {
        target: transport
        function onPendingLayoutChanged() {
            if (transport.pendingLayout && transport.pendingLayout.token === "recovery-fixture") testRoot.recoverySeen = true;
        }
    }
    Backend {
        id: transport
        trafficEnabled: false
        onActionCompleted: function(request, response) {
            check(response.ok && response.brightness === 65 && response.monitor === "DP-1", "actual Python RPC transport");
            rpcDone = true; finish();
        }
    }
    TestEvent { id: inputEvents }
    WheelInput { id: nativeWheel }
    Timer { interval: 80; running: true; onTriggered: transport.perform({kind: "brightness", monitor: "DP-1"}) }
    QtObject {
        id: host
        property var velunori: ({apiVersion: 1, style: "orbit", accentName: "mint", motion: false})
        property var desktopState: ({nightlight: true, nightlightAvailable: true, dnd: false, dndAvailable: true, stayAwake: false, stayAwakeAvailable: true})
        function setDesktopToggle(name, enabled) { var next = JSON.parse(JSON.stringify(desktopState)); next[name] = enabled; desktopState = next; return true; }
        function previewAppearance(value) { return true; }
        function applyAppearance(value) { return true; }
        function clearAppearancePreview() { testRoot.appearanceClears++; }
    }
    QtObject { id: stockBar }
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
            network: {type: "Ethernet", iface: "enp1s0", ip: "192.0.2.10", gateway: "192.0.2.1", connection: "Wired connection", speed: 1000, ping: 9.6, packetLoss: 0, dnsProvider: "DHCP", dnsServers: ["192.0.2.1"]},
            reminders: {available: true, items: [{unit: "omarchy-reminder-15m-1234567890", label: "Stretch", remaining: "14m 2s", at: 1794518174}]}
        })
        signal actionCompleted(var request, var response)
        function refresh() {}
        function perform(request) { lastRequest = request; if (request.kind === "brightness") actionCompleted(request, {ok: true, brightness: 65}); }
    }
    FloatingWindow {
        visible: true; implicitWidth: Number(Quickshell.env("VELUNORI_PREVIEW_WIDTH")) || 440; implicitHeight: Number(Quickshell.env("VELUNORI_PREVIEW_HEIGHT")) || 580; color: "transparent"
        Rectangle {
            id: surface
            anchors.fill: parent; radius: 18; color: "#202026"; border.color: "#48464f"
            Content { id: content; anchors.fill: parent; anchors.margins: 20; backend: fake; bar: host; active: true; preferredMonitor: "DP-1" }
        }
    }
    MonitorLayout {
        id: dragTest
        width: 500; height: 200; monitors: fake.snapshot.monitors
        property int drops: 0
        property real droppedY: 0
        onMoved: function(name, x, y, threshold) { drops++; droppedY = y; }
    }
    BarControls { id: barWidget; width: 132; height: 40; backend: fake }
    MixerRow { id: mixer; width: 450; backend: fake; entry: fake.snapshot.audio.outputs[0] }
    Timer {
        interval: 200; running: true
        onTriggered: {
            barWidget.currentPage = "overview"; barWidget.opened = true;
            check(barWidget.controlsActive && !barWidget.networkActive, "opening Control Center does not highlight traffic");
            barWidget.currentPage = "network";
            check(!barWidget.controlsActive && barWidget.networkActive, "Network has an independent active target");
            var gear = findItem(barWidget, "controlCenterGlyph");
            check(gear && gear.text === "\uf013" && gear.paintedSize === Style.bar.iconSize, "settings uses a native optical glyph at system size");
            var underline = findItem(barWidget,"trafficUnderline");
            check(underline.visible && underline.height === 2 && underline.width === 90, "Network uses a full-width underline instead of an outline");
            barWidget.opened = false; check(!barWidget.networkActive && !barWidget.controlsActive, "closing clears both marks");
            mixer.setVolume(.75);
            check(fake.lastRequest.kind === "volume" && fake.lastRequest.target === "speakers", "inline mixer command");
            host.setDesktopToggle("dnd", true);
            check(host.desktopState.dnd, "live desktop toggle");
            var audioLink = findItem(content, "canvasAudio");
            check(!!audioLink, "audio module header exists");
            if (audioLink) audioLink.clicked();
            check(content.page === "audio", "module header opens inline audio");
            var outputs = findItems(content, "outputMixerRow");
            check(outputs.length === fake.snapshot.audio.outputs.length && outputs.length === 2, "mixer shows all available outputs");
            check(findItems(content,"inputMixerRow").length === fake.snapshot.audio.inputs.length, "mixer shows all available microphones");
            check(outputs.filter(function(row) { return row.defaultDevice; }).length === 1, "default output is marked independently of volume controls");
            outputs[1].setVolume(.3);
            check(fake.lastRequest.target === "headphones" && fake.lastRequest.kind === "volume", "non-default output has an independent mixer control");
            var recordButton = findItem(content, "canvasRecord");
            if (recordButton) recordButton.clicked();
            check(fake.lastRequest.kind === "record" && fake.lastRequest.stop === false, "Canvas capture starts recording");
            var next = JSON.parse(JSON.stringify(fake.snapshot)); next.recording = true; fake.snapshot = next;
            if (recordButton) recordButton.clicked();
            check(fake.lastRequest.kind === "record" && fake.lastRequest.stop === true, "Canvas capture stops a running recording");
            content.navigate("displays"); check(content.page === "displays", "Canvas opens display editor");
            var previewAction = findItem(content,"displayPreview");
            var footerPoint = previewAction.mapToItem(content, 0, 0);
            check(previewAction.visible && footerPoint.y + previewAction.height <= content.height + 1, "display preview action is fully visible outside scroll area");
            check(findItem(content,"stageSettings").columns === 2, "Stage settings use two columns at desktop popup width");
            var controller = findItem(content,"displayEditor");
            var savedSnapshot = fake.snapshot;
            var previewRows = JSON.parse(JSON.stringify(savedSnapshot.monitors));
            previewRows[0].mode = "1920x1080@60";
            var emptySnapshot = JSON.parse(JSON.stringify(savedSnapshot));
            emptySnapshot.monitors = [];
            emptySnapshot.saved = {assignments:{}};
            fake.snapshot = emptySnapshot;
            previewRows.forEach(function(row) { delete row.modes; });
            fake.pendingLayout = {token:"restored-preview",layout:{monitors:previewRows,assignments:{"4":"DP-2"}},before:savedSnapshot.monitors};
            controller.reset();
            check(controller.draft.length === 2 && controller.row && controller.assignments['4'] === "DP-2", "restored preview populates monitors and workspace assignments before any device snapshot");
            check(controller.row.modes.length > 0, "restored preview retains supported device modes");
            fake.snapshot = savedSnapshot;
            check(controller.assignments['4'] === "DP-2", "snapshot arriving during preview does not overwrite transaction assignments");
            fake.pendingLayout = null;
            controller.reset();
            findItem(content,"displayTab_DP-2").clicked(); check(controller.selected === "DP-2", "Stage tabs select a monitor");
            findItem(content,"displayTab_DP-1").clicked();
            findItem(content,"stageWorkspaces").clicked(); check(controller.assignmentsOpen, "workspace summary expands in place");
            findItem(content,"workspaceDestination_3").activated(2);
            check(controller.assignments['3'] === "DP-2" && controller.dirty, "workspace destination edits remain in the preview draft");
            controller.selected = "DP-2";
            controller.edit("enabled", false);
            check(!controller.assignments['2'] && !controller.assignments['3'] && controller.assignments['1'] === "DP-1", "disabling a monitor clears its hidden workspace assignments only");
            check(findItem(content,"workspaceDestination_3").currentIndex === 0, "Automatic matches the submitted workspace destination");
            controller.edit("enabled", true);
            controller.selected = "DP-1";
            findItem(content,"stageWorkspaces").clicked();
            var resolutionControl=findItem(content,"displayResolution");
            var refreshControl=findItem(content,"displayRefreshRate");
            resolutionControl.activated(1);
            check(resolutionControl.displayText === "1920x1080" && refreshControl.displayText === "60 Hz", "resolution change selects a supported refresh rate");
            var legacySnapshot = fake.snapshot;
            var localSnapshot = JSON.parse(JSON.stringify(fake.snapshot));
            localSnapshot.workspacePolicy = {mode:"per-monitor", blocks:{"DP-1":0,"DP-2":1}};
            fake.snapshot = localSnapshot; controller.reset();
            check(controller.shortcutMode === "local", "native workspace shortcuts are the default");
            findItem(content,"workspaceShortcutMode").activated(1);
            findItem(content,"workspaceShortcutTarget_1").activated(2);
            check(controller.shortcutMode === "pinned" && controller.shortcutTargets["1"] === "DP-2", "shortcut monitor selection edits the draft");
            controller.previewLayout();
            check(fake.lastRequest.workspaceShortcutTargets["1"] === "DP-2" && fake.lastRequest.workspaceShortcutMode === "pinned", "preview submits shortcut mode and targets");
            findItem(content,"workspaceShortcutMode").activated(0);
            check(controller.shortcutMode === "local" && controller.shortcutTargets["1"] === "DP-2", "return to local keeps previous choices");
            fake.snapshot = legacySnapshot; controller.reset();
            content.navigate("network"); check(content.page === "network", "Canvas opens inline network");
            var apply = findItem(content, "networkApply");
            check(apply && apply.visible && apply.height >= 40 && apply.y + apply.height <= content.height + 1, "DNS action remains fully visible outside scroller");
            findItem(content,"networkDetails").clicked();
            findItem(content,"networkDNS").clicked();
            check(apply.visible && apply.y + apply.height <= content.height + 1, "expanded Pulse details retain pinned action");
            findItem(content,"networkDetails").clicked(); findItem(content,"networkDNS").clicked();
            content.navigate("appearance");
            content.navigate("overview"); check(appearanceClears === 1, "leaving appearance discards live preview");
            content.bar = stockBar;
            check(!content.hasBarAppearance && !content.destinations.some(function(item) { return item.id === "appearance"; }), "stock bar hides only bar-specific appearance controls");
            check(content.destinations.some(function(item) { return item.id === "audio"; }), "stock bar retains system controls");
            content.bar = host;
            content.navigate("reminders"); check(content.page === "reminders", "reminder footer opens its own page");
            var removeReminder = findItem(content, "removeReminder");
            check(findItems(content, "upcomingReminder").length === 1 && removeReminder && removeReminder.visible && removeReminder.width >= 60, "upcoming reminder has a visible remove action");
            removeReminder.clicked();
            check(fake.lastRequest.kind === "reminder-remove" && fake.lastRequest.target === "omarchy-reminder-15m-1234567890", "remove cancels only the selected reminder");
            check(!findItem(content, "scheduleReminder").enabled, "empty reminder cannot be scheduled");
            content.navigate("capture"); check(content.page === "capture", "capture has its own page");
            var picker = findItem(content, "canvasOutputPicker");
            content.navigate("overview"); picker.clicked();
            check(picker.pickerOpen, "output icon opens the in-panel selector");
            picker.choose("headphones");
            check(!picker.pickerOpen, "choosing output closes selector");
            check(fake.lastRequest.kind === "default-output" && fake.lastRequest.target === "headphones", "output picker changes output directly");
            content.navigate("controls"); check(content.page === "controls", "all controls destination");
            content.navigate("overview");
            var original = JSON.stringify(dragTest.monitors);
            var zoom = dragTest.zoom;
            dragTest.beginDrag("DP-2", {x: 100, y: 100});
            dragTest.updateDrag({x: 100, y: 100 - 350 * zoom}, false);
            check(dragTest.dragging && dragTest.preview.rows[1].y === 0, "corner snaps before pointer release");
            check(dragTest.preview.guides.length > 0, "live alignment guides");
            check(dragTest.zoom === zoom, "preview camera remains fixed during drag");
            check(JSON.stringify(dragTest.monitors) === original, "drag does not mutate monitor state");
            dragTest.finishDrag(false); check(dragTest.drops === 0 && !dragTest.dragging, "cancel restores without a commit");
            dragTest.beginDrag("DP-2", {x: 100, y: 100});
            dragTest.finishDrag(true); check(dragTest.drops === 0, "selection click does not dirty layout");
            dragTest.beginDrag("DP-2", {x: 100, y: 100});
            dragTest.updateDrag({x: 100, y: 100 - 350 * zoom}, false);
            dragTest.finishDrag(true); check(dragTest.drops === 1 && dragTest.droppedY === 0, "release commits the displayed snap once");
            var idle = JSON.parse(JSON.stringify(fake.snapshot)); idle.recording = false; fake.snapshot = idle;
            content.navigate("network");
            findItem(content,"networkDetails").clicked(); findItem(content,"networkDNS").clicked();
            wheelProbe.start();
        }
    }
    Timer {
        id: wheelProbe; interval: 100
        onTriggered: {
            var scroller = findItem(content,"controlCenterScroll");
            scroller.contentY = 0;
            check(inputEvents.mouseWheel(scroller, scroller.width / 2, 50, Qt.NoButton, Qt.NoModifier, 0, -120, 0), "wheel event delivered");

            check(Math.abs(scroller.contentY - Math.min(180, scroller.contentHeight - scroller.height)) < 1, "physical wheel notch uses accelerated scrolling");
            var count = content.scrollDiagnostics.events;
            scroller.contentY = 0;
            check(nativeWheel.send(scroller, -20, 0, true), "native touchpad wheel delivered");
            check(content.scrollDiagnostics.events === count + 1 && Math.abs(scroller.contentY - Math.min(60, scroller.contentHeight - scroller.height)) < 1, "touchpad-classified pixel scrolling uses the accelerated handler");
            content.navigate("overview");
            uiDone = true; finish();
        }
    }
    Timer {
        id: capture; interval: 150
        onTriggered: {
            if (Quickshell.env("VELUNORI_PREVIEW_SHORTCUTS")) {
                var scroll = findItem(content, "controlCenterScroll");
                var choice = findItem(content, "workspaceShortcutMode");
                var point = choice.mapToItem(scroll.contentItem, 0, 0);
                scroll.contentY = Math.max(0, Math.min(point.y - 42, scroll.contentHeight - scroll.height));
            }
            surface.grabToImage(function(result) { result.saveToFile(Quickshell.env("VELUNORI_PREVIEW_PATH")); Qt.quit(); });
        }
    }
    Timer { interval: 5000; running: true; onTriggered: { console.log("CONTROL_CENTER_TEST_FAILED: transport timeout"); Qt.quit(); } }
}
