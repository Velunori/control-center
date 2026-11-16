#!/usr/bin/env python3
"""JSON RPC for Control Center. No shell execution; mutations require explicit actions."""
import concurrent.futures
import contextlib
import fcntl
import ipaddress
import json
import math
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time
import uuid

CONFIG = Path(os.environ.get('XDG_CONFIG_HOME', Path.home() / '.config'))
STATE = Path(os.environ.get('XDG_STATE_HOME', Path.home() / '.local/state')) / 'velunori/control-center'
MANAGED = CONFIG / 'omarchy/velunori/control-center/displays.lua'
MONITORS_CONFIG = CONFIG / 'hypr/monitors.lua'
SETTINGS = STATE / 'displays.json'
PENDING = STATE / 'pending.json'
WORKSPACE_ENGINE = Path(os.environ.get('OMARCHY_PATH', '/usr/share/omarchy')) / 'default/hypr/monitor-workspaces.lua'
WORKSPACE_BLOCKS = Path(os.environ.get('XDG_STATE_HOME', Path.home() / '.local/state')) / 'omarchy/monitor-workspaces'


def workspace_policy():
    blocks = {}
    if WORKSPACE_ENGINE.is_file():
        try:
            for line in WORKSPACE_BLOCKS.read_text().splitlines():
                fields = line.split('\t')
                if len(fields) >= 3 and fields[0].isdigit() and fields[1]:
                    blocks[fields[1]] = int(fields[0])
        except OSError:
            pass
        return {'mode': 'per-monitor', 'blocks': blocks}
    return {'mode': 'global', 'blocks': {}}


def run(argv, *, optional=False, stdin=None, timeout=8, discard_output=False):
    try:
        result = subprocess.run([str(arg) for arg in argv], input=stdin, stdout=subprocess.DEVNULL if discard_output else subprocess.PIPE,
                                stderr=subprocess.DEVNULL if discard_output else subprocess.PIPE, text=True, timeout=timeout)
    except (OSError, subprocess.TimeoutExpired) as error:
        if optional:
            return ''
        raise ValueError(str(error)) from error
    if result.returncode:
        if optional:
            return ''
        raise ValueError((result.stderr or '').strip() or (result.stdout or '').strip() or f'{argv[0]} failed')
    return (result.stdout or '').strip()


def read_json(path, fallback=None):
    try:
        return json.loads(path.read_text())
    except (OSError, ValueError):
        return fallback


def atomic_write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, name = tempfile.mkstemp(dir=path.parent, prefix='.velunori-')
    try:
        with os.fdopen(fd, 'w') as stream:
            stream.write(text)
        os.replace(name, path)
    finally:
        Path(name).unlink(missing_ok=True)


@contextlib.contextmanager
def layout_lock():
    STATE.mkdir(parents=True, exist_ok=True)
    with (STATE / 'layout.lock').open('w') as stream:
        fcntl.flock(stream, fcntl.LOCK_EX)
        yield


def command_json(argv, fallback):
    raw = run(argv, optional=True)
    try:
        return json.loads(raw) if raw else fallback
    except ValueError:
        return fallback


def volume(row):
    values = [v.get('value', 0) / 65536 for v in row.get('volume', {}).values()]
    return sum(values) / len(values) if values else 0


def audio_snapshot():
    commands = {
        'outputs': ['pactl', '-f', 'json', 'list', 'sinks'],
        'inputs': ['pactl', '-f', 'json', 'list', 'sources'],
        'streams': ['pactl', '-f', 'json', 'list', 'sink-inputs'],
    }
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        futures = {key: pool.submit(command_json, cmd, []) for key, cmd in commands.items()}
        rows = {key: future.result() for key, future in futures.items()}
    default_output = run(['pactl', 'get-default-sink'], optional=True)
    physical_output = run(['omarchy-audio-output-sink'], optional=True) or default_output
    default_input = run(['pactl', 'get-default-source'], optional=True)
    result = {'defaultOutput': default_output, 'volumeOutput': physical_output, 'defaultInput': default_input}
    for kind, items in rows.items():
        clean = []
        for item in items:
            props = item.get('properties', {})
            name = item.get('name', str(item.get('index', '')))
            if kind == 'streams' and (not props.get('application.name') or props.get('application.name') == 'EasyEffects'):
                continue
            if kind == 'inputs' and name.endswith('.monitor'):
                continue
            label = (props.get('application.name') or props.get('media.name') or name) if kind == 'streams' else item.get('description', name)
            clean.append({'id': str(item.get('index', '')), 'name': name, 'label': label,
                          'volume': volume(item), 'muted': bool(item.get('mute'))})
        result[kind] = clean
    return result


def network_snapshot(details=False):
    routes = command_json(['ip', '-j', 'route', 'get', '1.1.1.1'], [])
    route = routes[0] if routes else {}
    iface = route.get('dev', '')
    data = {'iface': iface, 'ip': route.get('prefsrc', ''), 'gateway': route.get('gateway', ''), 'time': time.monotonic()}
    if not iface or not re.fullmatch(r'[\w.:-]+', iface):
        return data
    base = Path('/sys/class/net') / iface
    data['type'] = 'Wi-Fi' if (base / 'wireless').exists() else 'Ethernet'
    for field, filename in [('rx', 'statistics/rx_bytes'), ('tx', 'statistics/tx_bytes'), ('speed', 'speed')]:
        try:
            data[field] = int((base / filename).read_text())
        except (OSError, ValueError):
            pass
    if details:
        data['connection'] = run(['nmcli', '-g', 'GENERAL.CONNECTION', 'device', 'show', iface], optional=True)
        data['dnsProvider'] = run(['omarchy-dns'], optional=True)
        data['dnsServers'] = run(['nmcli', '-g', 'IP4.DNS,IP6.DNS', 'device', 'show', iface], optional=True).splitlines()
        ping = run(['ping', '-n', '-c', '1', '-W', '1', '1.1.1.1'], optional=True, timeout=3)
        match = re.search(r'time[=<]([\d.]+)', ping)
        data['ping'] = float(match.group(1)) if match else None
        data['packetLoss'] = 0 if match else 100
    return data


def monitors_snapshot():
    rows = command_json(['hyprctl', '-j', 'monitors', 'all'], [])
    monitors = []
    for row in rows:
        width, height = row.get('width', 1920) or 1920, row.get('height', 1080) or 1080
        mode = f'{width}x{height}@{row.get("refreshRate", 60):.5f}'
        monitors.append({'name': row['name'], 'description': row.get('description', row['name']),
                         'width': width, 'height': height, 'mode': mode,
                         'modes': [m.removesuffix('Hz') for m in row.get('availableModes', [])],
                         'scale': row.get('scale', 1) or 1, 'transform': row.get('transform', 0),
                         'x': row.get('x', 0), 'y': row.get('y', 0), 'enabled': not row.get('disabled', False),
                         'activeWorkspace': row.get('activeWorkspace', {}).get('id', 0)})
    return monitors


def recording_active():
    # Match the installed Omarchy recorder's own process probe.
    return bool(run(['pgrep', '-f', '^gpu-screen-recorder'], optional=True))


def reminders_snapshot():
    # Read the same timers as Omarchy's built-in reminders panel; do not keep
    # a separate list that would miss reminders created outside Velunori.
    raw = run(['omarchy-reminder', 'show', '--json'], optional=True)
    try:
        result = json.loads(raw)
        rows = result['reminders']
        if not isinstance(rows, list): raise ValueError('Invalid reminder list')
        rows = [row for row in rows if isinstance(row, dict) and isinstance(row.get('at'), (int, float)) and isinstance(row.get('label'), str)]
        return {'available': True, 'items': sorted(rows, key=lambda row: row['at'])}
    except (ValueError, KeyError, TypeError):
        return {'available': False, 'items': []}


def snapshot():
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        audio = pool.submit(audio_snapshot)
        network = pool.submit(network_snapshot, True)
        monitors = pool.submit(monitors_snapshot)
        reminders = pool.submit(reminders_snapshot)
        return {'audio': audio.result(), 'network': network.result(), 'monitors': monitors.result(),
                'workspaces': command_json(['hyprctl', '-j', 'workspaces'], []),
                'saved': read_json(SETTINGS, {'assignments': {}}), 'workspacePolicy': workspace_policy(),
                'pending': read_json(PENDING), 'recording': recording_active(), 'reminders': reminders.result()}


def finite(value, minimum, maximum):
    value = float(value)
    if not math.isfinite(value) or value < minimum or value > maximum:
        raise ValueError(f'Expected a value between {minimum} and {maximum}')
    return value


def validate_layout(payload, connected):
    rows = payload.get('monitors', [])
    names = {item['name'] for item in connected}
    if len(rows) != len(names) or {item.get('name') for item in rows} != names:
        raise ValueError('Displays changed. Refresh the layout and try again.')
    clean = []
    for row in rows:
        name = row['name']
        if not re.fullmatch(r'[A-Za-z0-9_.:-]+', name):
            raise ValueError('Invalid output name')
        mode = str(row.get('mode', '')).removesuffix('Hz')
        match = re.fullmatch(r'(\d+)x(\d+)(?:@(\d+(?:\.\d+)?))?', mode)
        if not match:
            raise ValueError('Choose a valid display mode')
        width, height = int(match[1]), int(match[2])
        if not (320 <= width <= 32768 and 200 <= height <= 32768):
            raise ValueError('Display mode is out of range')
        scale = finite(row.get('scale', 1), 0.5, 4)
        if abs(width / scale - round(width / scale)) > .02 or abs(height / scale - round(height / scale)) > .02:
            raise ValueError(f'{name}: choose a scale that produces whole logical pixels')
        transform = int(finite(row.get('transform', 0), 0, 7))
        logical_w, logical_h = width / scale, height / scale
        if transform % 2:
            logical_w, logical_h = logical_h, logical_w
        clean.append({'name': name, 'mode': mode, 'width': width, 'height': height,
                      'scale': scale, 'transform': transform, 'enabled': row.get('enabled') is not False,
                      'x': round(finite(row.get('x', 0), -65536, 65536)),
                      'y': round(finite(row.get('y', 0), -65536, 65536)),
                      'logicalWidth': round(logical_w), 'logicalHeight': round(logical_h)})
    enabled = [row for row in clean if row['enabled']]
    if not enabled:
        raise ValueError('Keep at least one display enabled')
    for index, a in enumerate(enabled):
        for b in enabled[index + 1:]:
            if max(a['x'], b['x']) < min(a['x'] + a['logicalWidth'], b['x'] + b['logicalWidth']) and max(a['y'], b['y']) < min(a['y'] + a['logicalHeight'], b['y'] + b['logicalHeight']):
                raise ValueError('Display rectangles overlap. Drag them next to each other.')
    min_x, min_y = min(row['x'] for row in enabled), min(row['y'] for row in enabled)
    for row in clean:
        row['x'] -= min_x
        row['y'] -= min_y
    assignments = {}
    policy = workspace_policy()
    for workspace, monitor in (payload.get('assignments', {}) if policy['mode'] == 'global' else {}).items():
        if not re.fullmatch(r'[1-9][0-9]{0,2}', str(workspace)) or monitor not in names:
            raise ValueError('Assign workspaces only to enabled displays')
        if policy['mode'] == 'global' and monitor in {row['name'] for row in enabled}:
            assignments[str(int(workspace))] = monitor
    layout = {'monitors': clean, 'assignments': assignments, 'workspaceMode': policy['mode']}
    shortcut_mode = payload.get('workspaceShortcutMode', 'local')
    if shortcut_mode not in ('local', 'pinned'):
        raise ValueError('Choose local or pinned workspace shortcuts')
    if shortcut_mode == 'pinned' and policy['mode'] != 'per-monitor':
        raise ValueError('Pinned shortcuts require monitor-local workspaces')
    targets = payload.get('workspaceShortcutTargets', {})
    if not isinstance(targets, dict) or len(targets) > 10:
        raise ValueError('Invalid workspace shortcut targets')
    previous = read_json(SETTINGS, {})
    known_targets = previous.get('workspaceShortcutTargets', {})
    descriptions = previous.get('workspaceShortcutDescriptions', {}).copy()
    connected_by_name = {row['name']: row for row in connected}
    for slot, output in targets.items():
        if not re.fullmatch(r'(?:[1-9]|10)', str(slot)) or not isinstance(output, str) or not re.fullmatch(r'[A-Za-z0-9_.:-]+', output):
            raise ValueError('Invalid workspace shortcut target')
        if output not in names and known_targets.get(slot) != output:
            raise ValueError('Choose a connected display for a new shortcut')
        if output in connected_by_name:
            descriptions[output] = str(connected_by_name[output].get('description', ''))[:1024]
    layout.update(workspaceShortcutMode=shortcut_mode, workspaceShortcutTargets=dict(targets),
                  workspaceShortcutDescriptions={name: descriptions.get(name, '') for name in set(targets.values())})
    if policy['mode'] == 'per-monitor':
        previous = read_json(SETTINGS, {})
        layout['legacyAssignments'] = previous.get('legacyAssignments', previous.get('assignments', {}))
    return layout


def lua_layout(layout):
    lines = ['-- Managed by Velunori Control Center. Original monitor rules are preserved.']
    for row in layout['monitors']:
        if row['enabled']:
            lines.append('hl.monitor({ output = %s, mode = %s, position = %s, scale = %s, transform = %s, disabled = false })' % (
                json.dumps(row['name']), json.dumps(row['mode']), json.dumps(f'{row["x"]}x{row["y"]}'), row['scale'], row['transform']))
        else:
            lines.append('hl.monitor({ output = %s, disabled = true })' % json.dumps(row['name']))
    assignments = {} if layout.get('workspaceMode') == 'per-monitor' else layout.get('assignments', {})
    for workspace, monitor in sorted(assignments.items(), key=lambda pair: int(pair[0])):
        lines.append('hl.workspace_rule({ workspace = %s, monitor = %s })' % (json.dumps(workspace), json.dumps(monitor)))
    if layout.get('workspaceMode') == 'per-monitor' and layout.get('workspaceShortcutMode') == 'pinned':
        lines.extend(workspace_shortcut_lua(layout))
    return '\n'.join(lines) + '\n'


def workspace_shortcut_lua(layout):
    # Only keyboard destinations change; the host retains workspace ownership,
    # numbering, hotplug reconciliation and window-moving shortcuts.
    lines = ['do', '  local function destination(name, description)',
             '    for _, monitor in ipairs(hl.get_monitors()) do',
             '      if not monitor.disabled and ((description ~= "" and monitor.description == description) or (description == "" and monitor.name == name)) then return monitor.name end',
             '    end', '    return nil', '  end']
    for slot, name in sorted(layout.get('workspaceShortcutTargets', {}).items(), key=lambda item: int(item[0])):
        description = layout.get('workspaceShortcutDescriptions', {}).get(name, '')
        quote = lambda text: json.dumps(text, ensure_ascii=False)
        lines.append('  o.rebind(%s, %s, function()' % (quote('SUPER + code:' + str(int(slot) + 9)), quote('Workspace ' + slot + ' on ' + name)))
        lines.append('    return o.workspaces.focus(%d, destination(%s, %s))()' % (int(slot), quote(name), quote(description)))
        lines.append('  end)')
    lines.append('end')
    return lines


def apply_runtime(layout):
    # Enable and position the remaining displays before disabling any output.
    lines = lua_layout({'monitors': sorted(layout['monitors'], key=lambda row: not row['enabled']), 'assignments': {}})
    lines = '\n'.join(line for line in lines.splitlines() if not line.startswith('--'))
    reply = run(['hyprctl', 'eval', lines])
    if reply and re.search(r'\b(error|invalid|failed)\b', reply, re.I):
        raise ValueError(reply)


def workspace_move_command(workspace, monitor):
    # hyprctl dispatch now accepts a Lua dispatcher expression, not legacy
    # dispatcher + positional arguments. Encode selectors as Lua strings.
    expression = 'hl.dsp.workspace.move({ workspace = %s, monitor = %s })' % (
        json.dumps(str(workspace)), json.dumps(str(monitor)))
    return ['hyprctl', 'dispatch', expression]


def install_display_include():
    original = MONITORS_CONFIG.read_text()
    marker = '-- Velunori Control Center displays'
    if marker in original:
        return None
    backup = MONITORS_CONFIG.with_name(MONITORS_CONFIG.name + '.before-velunori-' + uuid.uuid4().hex[:10])
    atomic_write(backup, original)
    path = json.dumps(str(MANAGED), ensure_ascii=False)
    block = '\n' + marker + '\ndo\n  local path = ' + path + '\n  local file = io.open(path, "r")\n  if file then file:close(); dofile(path) end\nend\n'
    atomic_write(MONITORS_CONFIG, original + block)
    return str(backup)


def revert_pending(token):
    pending = read_json(PENDING)
    if not pending or pending['token'] != token:
        return {'ok': True, 'reverted': False}
    try:
        apply_runtime({'monitors': pending['before'], 'assignments': {}})
    finally:
        PENDING.unlink(missing_ok=True)
    return {'ok': True, 'reverted': True}


def action(request):
    kind = request.get('kind')
    if kind == 'workspace-focus':
        monitor = request.get('monitor')
        slot = request.get('slot')
        if workspace_policy()['mode'] != 'per-monitor':
            raise ValueError('Monitor-local workspaces are unavailable')
        if type(slot) is not int or not 1 <= slot <= 10:
            raise ValueError('Choose a workspace from 1 to 10')
        if not any(row['name'] == monitor and row['enabled'] for row in monitors_snapshot()):
            raise ValueError('Choose a connected, enabled display')
        expression = 'o.workspaces.focus(%d, %s)' % (slot, json.dumps(monitor))
        reply = run(['hyprctl', 'dispatch', expression])
        if reply and re.search(r'\b(error|invalid|failed)\b', reply, re.I):
            raise ValueError(reply)
        return {'ok': True}
    elif kind in ('volume', 'mute', 'default-output', 'default-input'):
        category = request.get('category', 'output')
        if category not in ('output', 'input', 'stream'):
            raise ValueError('Unknown audio category')
        target = str(request.get('target', ''))
        if not target or target.startswith('-') or any(ord(c) < 32 for c in target):
            raise ValueError('Invalid audio target')
        noun = {'output': 'sink', 'input': 'source', 'stream': 'sink-input'}[category]
        if kind == 'volume':
            value = round(finite(request.get('value'), 0, 1) * 100)
            run(['pactl', f'set-{noun}-volume', target, f'{value}%'])
        elif kind == 'mute':
            run(['pactl', f'set-{noun}-mute', target, '1' if request.get('value') else '0'])
        elif kind == 'default-output':
            run(['pactl', 'set-default-sink', target])
            for stream in command_json(['pactl', '-f', 'json', 'list', 'sink-inputs'], []):
                # Never reroute a DSP filter-chain into itself.
                app = stream.get('properties', {}).get('application.name')
                if app and app != 'EasyEffects':
                    run(['pactl', 'move-sink-input', str(stream['index']), target], optional=True)
        elif kind == 'default-input':
            run(['pactl', 'set-default-source', target])
            for stream in command_json(['pactl', '-f', 'json', 'list', 'source-outputs'], []):
                run(['pactl', 'move-source-output', str(stream['index']), target], optional=True)
    elif kind == 'brightness':
        monitor = request.get('monitor', '')
        if monitor not in {row['name'] for row in monitors_snapshot()}:
            raise ValueError('Display is no longer connected')
        if 'value' in request:
            value = round(finite(request['value'], 0, 100))
            run(['omarchy-brightness-display', '--no-osd', '--monitor', monitor, f'{value}%'], timeout=12)
        else:
            raw = run(['omarchy-brightness-display', '--monitor', monitor], optional=True, timeout=5)
            return {'ok': True, 'monitor': monitor, 'brightness': int(raw) if raw.isdigit() else None}
    elif kind == 'dns':
        provider = request.get('provider')
        if provider not in ('DHCP', 'Cloudflare', 'Google', 'Custom'):
            raise ValueError('Unknown DNS provider')
        servers = request.get('servers', '').replace(',', ' ').split()
        if provider == 'Custom':
            if not servers:
                raise ValueError('Enter one or more DNS server IP addresses')
            servers = [str(ipaddress.ip_address(server)) for server in servers]
        run(['omarchy-dns', provider], stdin=' '.join(servers) + '\n', timeout=120)
    elif kind == 'display-preview':
        with layout_lock():
            if read_json(PENDING):
                raise ValueError('Keep or revert the previous display preview first')
            before = monitors_snapshot()
            layout = validate_layout(request, before)
            token = uuid.uuid4().hex
            enabled_names = [row['name'] for row in layout['monitors'] if row['enabled']]
            confirmation_monitor = request.get('confirmationMonitor')
            if confirmation_monitor not in enabled_names:
                confirmation_monitor = enabled_names[0]
            pending = {'token': token, 'before': before, 'layout': layout, 'expires': time.time() + 15,
                       'confirmationMonitor': confirmation_monitor, 'ready': False}
            atomic_write(PENDING, json.dumps(pending))
            # Arm rollback BEFORE applying: recovery survives a killed UI or helper.
            subprocess.Popen([sys.executable, str(Path(__file__).resolve()), 'watchdog', token],
                             stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                             start_new_session=True, close_fds=True)
            try:
                apply_runtime(layout)
                pending['ready'] = True
                atomic_write(PENDING, json.dumps(pending))
            except Exception:
                revert_pending(token)
                raise
            return {'ok': True, 'pending': pending}
    elif kind in ('display-keep', 'display-revert'):
        with layout_lock():
            token = str(request.get('token', ''))
            pending = read_json(PENDING)
            if not pending or pending['token'] != token:
                raise ValueError('Display preview expired; refresh and try again')
            if kind == 'display-revert':
                return revert_pending(token)
            if time.time() >= pending['expires']:
                revert_pending(token)
                raise ValueError('Display preview expired and was reverted')
            old_lua = MANAGED.read_text() if MANAGED.exists() else None
            old_settings = SETTINGS.read_text() if SETTINGS.exists() else None
            old_monitors = MONITORS_CONFIG.read_text()
            previous_workspaces = command_json(['hyprctl', '-j', 'workspaces'], [])
            moved_workspaces = []
            # Also handle a shell/host change while a preview was pending.
            # The 4.5 engine owns block membership and reconcile; never move
            # its global IDs according to old 1-10 cross-monitor assignments.
            if workspace_policy()['mode'] == 'per-monitor':
                layout = pending['layout']
                layout['legacyAssignments'] = layout.get('legacyAssignments', layout.get('assignments', {}))
                layout['assignments'] = {}
                layout['workspaceMode'] = 'per-monitor'
            try:
                backup = install_display_include()
                atomic_write(MANAGED, lua_layout(pending['layout']))
                atomic_write(SETTINGS, json.dumps(pending['layout']))
                run(['hyprctl', 'reload'])
                errors = run(['hyprctl', 'configerrors'])
                if errors.strip().lower() not in ('', 'ok', 'no errors'):
                    raise ValueError(errors)
                for workspace in previous_workspaces:
                    destination = pending['layout'].get('assignments', {}).get(str(workspace.get('id')))
                    if destination and destination != workspace.get('monitor'):
                        reply = run(workspace_move_command(workspace['id'], destination))
                        if reply and re.search(r'\b(error|invalid|failed)\b', reply, re.I):
                            raise ValueError(reply)
                        moved_workspaces.append(workspace)
            except Exception:
                atomic_write(MONITORS_CONFIG, old_monitors)
                if old_lua is None:
                    MANAGED.unlink(missing_ok=True)
                else:
                    atomic_write(MANAGED, old_lua)
                if old_settings is None:
                    SETTINGS.unlink(missing_ok=True)
                else:
                    atomic_write(SETTINGS, old_settings)
                run(['hyprctl', 'reload'], optional=True)
                revert_pending(token)
                for workspace in moved_workspaces:
                    run(workspace_move_command(workspace['id'], workspace['monitor']), optional=True)
                raise
            PENDING.unlink(missing_ok=True)
            return {'ok': True, 'configBackup': backup}
    elif kind == 'record':
        if not request.get('stop') and recording_active():
            raise ValueError('A recording is already running')
        args = ['--stop-recording'] if request.get('stop') else ['--fullscreen']
        if request.get('audio') and not request.get('stop'):
            args.append('--with-desktop-audio')
        # The recorder is backgrounded by Omarchy and inherits stdout. Pipes
        # would keep communicate() waiting for the entire recording.
        run(['omarchy-capture-screenrecording', *args], timeout=20, discard_output=True)
    elif kind == 'reminder-remove':
        unit = str(request.get('target', ''))
        if not re.fullmatch(r'omarchy-reminder-[0-9]+m-[0-9]+', unit):
            raise ValueError('Invalid reminder')
        # Cancel both the timer and an already queued service for this reminder.
        run(['systemctl', '--user', 'stop', unit + '.timer', unit + '.service'])
        message = Path(os.environ.get('XDG_RUNTIME_DIR', '/tmp')) / 'omarchy-reminders' / (unit + '.message')
        message.unlink(missing_ok=True)
        run(['omarchy-shell', '-q', 'omarchy.indicators', 'refresh'], optional=True)
    elif kind == 'reminder':
        minutes = int(finite(request.get('minutes', 10), 1, 10080))
        title = str(request.get('title', '')).strip()
        if not title or len(title) > 200:
            raise ValueError('Enter a reminder title (up to 200 characters)')
        run(['omarchy-reminder', str(minutes), title])
    else:
        raise ValueError('Unknown action')
    return {'ok': True}


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else 'snapshot'
    if mode == 'snapshot':
        result = snapshot()
    elif mode == 'network':
        result = network_snapshot()
    elif mode == 'action':
        result = action(json.loads(sys.stdin.readline()))
    elif mode == 'watchdog':
        time.sleep(15)
        with layout_lock():
            result = revert_pending(sys.argv[2])
    else:
        raise ValueError('Unknown operation')
    print(json.dumps(result))


if __name__ == '__main__':
    try:
        main()
    except Exception as error:
        print(json.dumps({'ok': False, 'error': str(error)}))
        sys.exit(1)
