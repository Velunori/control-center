# Velunori Control Center

A separate Omarchy bar plugin sharing the Velunori core design kit.

- Upload/download graph on the bar; Ethernet/Wi-Fi connection details, counters,
  ping and DNS provider configuration inside the popup.
- Integrated output/input selection, device volume, mute and application mixer.
- Drag monitors to arrange them with mandatory edge snapping on release; choose resolution, scale, rotation, brightness
  and workspace destinations. Preview changes before keeping them.
- Overview uses switches and a separator for session modes. Recording and
  reminders have their own Tools tab; appearance retains live layout previews.

![Overview using fixture data](docs/overview.png)

## Local installation

Requires sibling `../core` version 0.4.0+, active as the Omarchy bar, Python 3,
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
UI test with mocked devices run without changing the desktop. Native audio,
monitor dragging and multi-monitor popup placement still need a live session
check. This environment cannot reach the desktop IPC sockets.

This does not fix the installed Quickshell native scanner crash documented in
`../core/docs/stability.md`. Network traffic totals are interface counters,
not billing-period usage; packet loss is the most recent ping probe. Network
connection switching and Wi-Fi credentials are outside this initial version.
Dictation keeps its existing system shortcut; notifications retain Omarchy's
styling. Audio and display controls do not open the old native device panels.

![Tools using fixture data](docs/tools.png)
