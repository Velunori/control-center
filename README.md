# Velunori Control Center

> Sound, displays, network, capture and reminders in a single panel.

![Control Center overview with sound, modes, displays, network and capture](docs/preview.png)

## Features

- Bar icons and icon-only slots follow Omarchy’s active `Style.bar` sizes, including theme/font changes.

- On Omarchy 4.5, monitor-local workspace buttons focus slots 1–10 through the host API, indicate active/occupied slots and preserve the host’s monitor ownership.

- **Overview** with Sound, Modes, Displays, Network and Capture; each opens its detail page in the same panel, with Back to return.
- **Sound**: output volume, an output picker, and a mixer with every output, microphone and application. Labels use monitor and connector names where available.
- **Displays**: drag monitors with magnetic alignment and guides (hold Alt to move freely), then set resolution, refresh rate, scale, rotation, brightness and where workspaces go. Changes are previewed for 15 seconds and revert unless you keep them.
- **Network**: live transfer rates with a graph in the bar and in the panel, ping and packet loss, connection details and DNS provider.
- **Modes**: night light, quiet (do not disturb) and stay awake as switches.
- **Capture**: start and stop screen recording, with or without desktop audio.
- **Reminders**: set one in two rows, see the upcoming ones and remove any of them. The list is Omarchy's own, so reminders set elsewhere appear too.
- **Appearance**: the Floating Bars layout and accent editor with live preview when that bar is active. With the standalone Velunori theme active, Apply also updates Chromium’s accent; synchronization errors appear in the editor.

### Workspace shortcut choices (Omarchy 4.5)

Under Displays, choose **Current monitor** (default) or **Choose monitors for shortcuts**. The latter lets each `Super + number` open that numbered local workspace on a selected monitor. `0` means workspace 10. Unassigned numbers keep the native current-monitor behavior. Existing choices are retained when switching back to Current monitor.

Changes apply only after **Preview → Keep**, through the same backed-up display transaction. Preview does not change keyboard bindings; Revert/timeout leaves them unchanged. A failed Keep restores the previous generated configuration and settings. Personal bindings loaded later in `hypr/bindings.lua` can override these shortcuts.

Targets use the monitor description when available, so reconnecting through a different connector still selects the same display. Disconnected/disabled targets fall back to the current monitor until available again. Shortcut pinning leaves host files and workspace block records untouched and adds no global workspace rules. Saving a 4.5 layout still archives and clears obsolete cross-display assignments as documented above. `Super + Shift + number` and its silent variant retain Omarchy’s current-monitor behavior. This option pins keyboard destinations, not global workspace ownership.

## Requirements

- [Velunori Library](https://github.com/Velunori/lib) API 1 (version 1.x), installed in the real sibling `lib/` directory. Works with the stock Omarchy bar; Floating Bars is optional. Developed against **Omarchy 4.0.6-1**.
- Python 3, `pactl` (PulseAudio or PipeWire), NetworkManager, Hyprland with Lua configuration, and Omarchy's helper commands. Developed against **Omarchy 4.0.6-1**.

## Install

Install the shared library first, then run from this repository directory:

```bash
bash scripts/install-local.sh
```

The installer links this checkout, backs up `shell.json`, enables the widget, restarts the shell and confirms the plugin is enabled. Its migration replaces the built-in network, audio, monitor, power and indicator widgets, while preserving the selected bar. Everything else stays in order, and a failed installation restores the backup. Set `showTraffic` to `false` on the widget to hide the graph and keep the button.

## Display changes

Preview applies monitor settings temporarily. A detached helper restores the previous layout after 15 seconds unless you press Keep, even if the panel or the shell closes. The confirmation is recovered from the pending transaction on one surviving monitor, including after the shell restarts. At least one output must stay active; overlapping screens and invalid scales are rejected.

Keep writes `~/.config/omarchy/velunori/control-center/displays.lua` and adds an include at the end of `~/.config/hypr/monitors.lua`. The first Keep backs up the original monitor file next to it. If reloading reports an error, the previous files and layout are restored. Workspace destinations persist as rules and Keep also moves existing assigned workspaces to their chosen monitors. Disabling a monitor clears its workspace assignments to Automatic, so hidden assignments cannot block saving. Slots 1 to 10 are available.

## Screens

| Displays | Network |
| --- | --- |
| ![Display editor](docs/stage-preview.png) | ![Network page](docs/pulse-preview.png) |

| Arranging monitors | Reminders |
| --- | --- |
| ![Magnetic alignment while dragging](docs/canvas-arrange.png) | ![Reminders page](docs/reminders.png) |

All screenshots use sample data.

## Development

```bash
bash scripts/check.sh
VELUNORI_TEST_LAYOUT=symlink bash scripts/check.sh
```

Backend transaction tests, graph and layout model tests, QML lint and an offscreen UI test with mocked devices run without touching the desktop. The UI test injects mouse and touchpad wheel events and measures the real scroll distance; building that helper needs a C++ compiler, pkg-config and Qt development headers.

`bash scripts/check-session.sh`, run from a desktop terminal, checks the live widget. `omarchy-shell velunori.control-center status` reports scroll diagnostics (events, deltas, applied movement); it contains no network or device identifiers.

## Limits

- Real audio devices, monitor dragging and panel placement on several monitors need a check in the desktop session; the automated tests use mocked devices.
- Switching networks and entering Wi-Fi credentials are not included.
- Traffic totals are interface counters, not billing-period usage. Packet loss is the latest ping probe.
- A reminder that fires at the moment you remove it shows a systemd error instead of quietly refreshing the list.

## Velunori plugins

Velunori is a set of independent plugins for the [Omarchy](https://omarchy.org) shell. Install only the ones you want; each lives in its own repository and can be removed without touching the others.

| Plugin | What it is |
| --- | --- |
| [bar](https://github.com/Velunori/bar) | The Island and Orbit bars, the appearance settings and the shared design kit |
| [clock](https://github.com/velunori/clock) | Clock in the bar with a month calendar |
| **control-center** (this repository) | Sound, displays, network, capture and reminders in one panel |
| [notifications](https://github.com/velunori/notifications) | Notification cards and a session history |
| [menu](https://github.com/velunori/menu) | The Omarchy command menu as a two-pane panel |
| [update](https://github.com/velunori/update) | A window for `omarchy update` with release notes and live progress |
| [weather](https://github.com/velunori/weather) | Weather in the bar with a forecast panel |
| [lockscreen](https://github.com/velunori/lockscreen) | Serene lock screen using Omarchy's session lock and authentication |
| [plugins](https://github.com/Velunori/plugins) | Manage suite modules, installed plugins and the Omarchy Marketplace |

## License

MIT, see [LICENSE](LICENSE). 
