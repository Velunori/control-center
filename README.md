# Velunori Control Center

A separate Omarchy bar plugin sharing the Velunori core design kit.

- Upload/download graph on the bar; Ethernet/Wi-Fi connection details, counters,
  ping and DNS provider configuration inside the popup.
- Headphone icon in Sound opens the output selector; Mixer settings opens
  all output devices, microphones and the application mixer. The default
  device is marked separately. Device labels use monitor/connector names
  where available, with the complete description in a hover tooltip.
- Canvas overview: asymmetric Sound / Modes, Displays, Network / Capture
  modules, with inline detail pages and a back button.
- Drag monitors with live corner/center magnets and alignment guides. Hold Alt
  for a free preview; releasing still joins the nearest edge. Click selects
  without changing the layout; cancelling a drag leaves the draft untouched.
- Choose resolution and Hz independently, then scale, rotation, brightness and workspace destinations.
  Preview changes before keeping them.
- Session modes use switches. Recording and reminders have separate inline
  pages; appearance retains live layout previews. Leaving Appearance discards
  any unapplied preview. Capture reflects the current recording state.

![Compact Canvas overview using fixture data](docs/canvas-compact.png)

## Local installation

Requires sibling `../core` version 0.4.1+, active as the Omarchy bar, Python 3,
PulseAudio-compatible `pactl`, NetworkManager, Hyprland Lua configuration and
Omarchy's installed helper commands. Developed against Omarchy 4.0.6-1.

```bash
bash ~/dev/Velunori/control-center/scripts/install-local.sh
bash ~/dev/Velunori/control-center/scripts/check-session.sh
```

The installer links this checkout, backs up `shell.json`, enables the widget,
restarts the shell and verifies its visibility before removing legacy network,
audio, monitor, power and indicator widgets. Other widgets and settings stay
in order. Failed installation restores the saved layout. It does not update
Omarchy or modify packaged files. Set widget `showTraffic` to false to hide
the graph while keeping the Control Center button.

## Canvas navigation

Click module headers to open Audio, Displays or Network in the same popup.
The footer opens Appearance, Reminders (with the title field focused), or All
controls. Capture opens recording controls only. Back returns to Canvas; the top-right close control dismisses the
popup. Screen tiles in the overview select the brightness target; Arrange
opens the full editor. The default panel is about 440 px wide including padding, with a compact
overview. Below 390 px of content width, paired modules stack. Available
screen height limits the popup to at most 78% of the display; longer detail pages scroll.

## Display changes

Preview applies monitor settings temporarily. A detached helper restores the
previous layout after 15 seconds unless Keep is pressed, even if the popup or
shell closes. At least one output must remain active; overlapping screens and
invalid scales are rejected.

Keep writes `~/.config/omarchy/velunori/control-center/displays.lua` and a
managed include at the end of `~/.config/hypr/monitors.lua`. The first Keep
backs up the original monitor file beside it. Reload and configuration errors
are checked; failure restores the prior files and runtime layout. Workspace
assignments are persistent rules for placement after reload/creation; existing
workspaces are not explicitly moved by a dispatcher. The UI exposes slots 1–10.

## Validation and limits

```bash
bash scripts/check.sh
```

Backend transaction tests, graph/layout model tests, QML lint and an offscreen
UI test with mocked devices run without changing the desktop. The UI test
injects native mouse and touchpad wheel events and checks actual scroll
distance. Building that test helper requires a C++ compiler, pkg-config and
Qt development headers. Native audio,
monitor dragging and multi-monitor popup placement still need a live session
check. This environment cannot reach the desktop IPC sockets.

This does not fix the installed Quickshell native scanner crash documented in
`../core/docs/stability.md`. Network traffic totals are interface counters,
not billing-period usage; packet loss is the most recent ping probe. Network
connection switching and Wi-Fi credentials are outside this initial version.
Dictation keeps its existing system shortcut; notifications retain Omarchy's
styling. Audio and display controls do not open the old native device panels.

![Tools using fixture data](docs/tools.png)

![Live magnetic alignment using fixture data](docs/canvas-arrange.png)

Network uses the selected **Pulse** design: large live transfer readings,
a dual-channel graph with grid and scale, latest-probe ping/loss, interface
transfer totals, and collapsible connection/DNS details. Apply DNS stays pinned
below the scroll area. Wi-Fi connection management is pending hardware testing.

The bar graph is highlighted only while Network is open. Other Control Center
pages highlight only the gear. Composite widgets use core 0.4.1's zero-width
host-indicator hint and paint their own target marks. Network uses a 2 px underline beneath the
graph and rates.

![Pulse using fixture data](docs/pulse-preview.png)

## Scroll diagnostics

Both mouse and touchpad-classified wheel events use the panel scroll handler.
Full angular wheel steps move 180 px; smooth pixel deltas are amplified 3×.
To inspect the live path after scrolling, run:

```bash
omarchy-shell velunori.control-center status
```

Each instance includes `scroll.events`, received deltas, applied movement and
available overflow. These values contain no network or device identifiers.

Display editing keeps Reset draft / Preview layout in a fixed footer. Detail
pages reserve space for a persistent scrollbar when content overflows, with
bottom padding so the final row can scroll fully into view.

![Display editor with pinned actions](docs/displays-footer.png)

## Stage display editor

Stage prioritizes the magnetic layout canvas, with monitor tabs and an enable
switch beneath it. Resolution and refresh rate are independent selectors in
an adaptive two-column grid with scale (percent) and rotation. Brightness names
the selected display through the existing controller. Workspace destinations
stay collapsed until expanded; numbered chips summarize explicit rules for
the selected output. Reset / Preview remain pinned outside the scroll area.
The existing 15-second preview/keep/revert transaction is unchanged.

![Stage using fixture data](docs/stage-preview.png)
