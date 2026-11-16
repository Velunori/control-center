import importlib.util
import json
import math
import subprocess
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch, Mock

spec = importlib.util.spec_from_file_location('cc_backend', Path(__file__).parents[1] / 'backend.py')
backend = importlib.util.module_from_spec(spec)
spec.loader.exec_module(backend)


def monitor(name='DP-1', x=0, **updates):
    row = dict(name=name, x=x, y=0, width=1920, height=1080, mode='1920x1080@60',
               scale=1, transform=0, enabled=True, modes=['1920x1080@60'])
    row.update(updates)
    return row


class LayoutTests(unittest.TestCase):
    def setUp(self):
        policy = patch.object(backend, 'workspace_policy', return_value={'mode': 'global', 'blocks': {}})
        policy.start()
        self.addCleanup(policy.stop)
        self.monitors = [monitor(), monitor('DP-2', 1920)]

    def test_overlap_disabled_and_disconnect_are_rejected(self):
        for rows in ([monitor(), monitor('DP-2')], [monitor(enabled=False), monitor('DP-2', 1920, enabled=False)], [monitor()]):
            with self.assertRaises(ValueError):
                backend.validate_layout({'monitors': rows}, self.monitors)

    def test_rotated_scaled_layout_and_origin_are_normalized(self):
        rows = [monitor(x=100, y=300), monitor('DP-2', 2020, y=300, transform=1)]
        result = backend.validate_layout({'monitors': rows, 'assignments': {'2': 'DP-2'}}, self.monitors)
        self.assertEqual(result['monitors'][0]['x'], 0)
        self.assertEqual(result['monitors'][1]['logicalWidth'], 1080)
        self.assertIn('hl.workspace_rule({ workspace = "2", monitor = "DP-2" })', backend.lua_layout(result))

    def test_workspace_dispatch_is_executable_lua(self):
        command = backend.workspace_move_command(3, 'DP-2')
        self.assertEqual(command[:2], ['hyprctl', 'dispatch'])
        # Reproduce hyprctl's Lua wrapper without accessing the compositor.
        stub = """hl = { dsp = { workspace = { move = function(args)
            assert(args.workspace == "3" and args.monitor == "DP-2")
            return function() return true end
        end } }, dispatch = function(dispatcher) return dispatcher() end }
        """
        subprocess.run(['lua', '-'], input=stub + 'assert(hl.dispatch(' + command[2] + '))', text=True, check=True, capture_output=True)

    def test_disabled_monitor_assignments_become_automatic(self):
        rows = [monitor(), monitor('DP-2', 1920, enabled=False)]
        result = backend.validate_layout({'monitors': rows, 'assignments': {'1': 'DP-1', '2': 'DP-2'}}, self.monitors)
        self.assertEqual(result['assignments'], {'1': 'DP-1'})
        self.assertNotIn('workspace = "2"', backend.lua_layout(result))

    def test_bad_scale_assignment_and_injection_are_rejected(self):
        for payload in ({'monitors': [monitor(scale=1.7), monitor('DP-2', 1920)]},
                        {'monitors': self.monitors, 'assignments': {'1': 'MISSING'}},
                        {'monitors': self.monitors, 'assignments': {'1; os.exit()': 'DP-1'}}):
            with self.assertRaises(ValueError):
                backend.validate_layout(payload, self.monitors)


class TransactionTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        root = Path(self.temp.name)
        self.patchers = [patch.object(backend, name, value) for name, value in {
            'STATE': root / 'state', 'PENDING': root / 'state/pending.json',
            'SETTINGS': root / 'state/displays.json', 'MANAGED': root / 'config/displays.lua',
            'MONITORS_CONFIG': root / 'config/monitors.lua'}.items()]
        for item in self.patchers:
            item.start()
        backend.atomic_write(backend.MONITORS_CONFIG, '-- existing monitor configuration\n')
        policy = patch.object(backend, 'workspace_policy', return_value={'mode': 'global', 'blocks': {}})
        policy.start()
        self.addCleanup(policy.stop)
        self.monitors = [monitor(), monitor('DP-2', 1920)]
        self.snapshot = patch.object(backend, 'monitors_snapshot', return_value=self.monitors)
        self.snapshot.start()
        self.runtime = patch.object(backend, 'apply_runtime')
        self.apply = self.runtime.start()
        self.process = patch.object(backend.subprocess, 'Popen')
        self.spawn = self.process.start()

    def tearDown(self):
        self.process.stop(); self.runtime.stop(); self.snapshot.stop()
        for item in self.patchers:
            item.stop()
        self.temp.cleanup()

    def preview(self):
        return backend.action({'kind': 'display-preview', 'monitors': self.monitors, 'assignments': {'1': 'DP-1'}})['pending']

    def test_preview_arms_detached_rollback_before_apply_and_keep_persists(self):
        calls = []
        self.spawn.side_effect = lambda *args, **kwargs: calls.append('watchdog')
        self.apply.side_effect = lambda *args: calls.append('apply')
        pending = self.preview()
        self.assertEqual(calls, ['watchdog', 'apply'])
        self.assertTrue(self.spawn.call_args.kwargs['start_new_session'])
        self.assertFalse(backend.MANAGED.exists())
        with patch.object(backend, 'run', return_value=''):
            backend.action({'kind': 'display-keep', 'token': pending['token']})
        self.assertTrue(backend.MANAGED.exists())
        self.assertFalse(backend.PENDING.exists())
        self.assertEqual(json.loads(backend.SETTINGS.read_text())['assignments'], {'1': 'DP-1'})
        self.assertIn('-- Velunori Control Center displays', backend.MONITORS_CONFIG.read_text())
        self.assertTrue(list(backend.MONITORS_CONFIG.parent.glob('monitors.lua.before-velunori-*')))

    def test_per_monitor_keep_preserves_legacy_without_moving_workspaces(self):
        backend.atomic_write(backend.SETTINGS, json.dumps({'assignments': {'1': 'DP-1'}}))
        with patch.object(backend, 'workspace_policy', return_value={'mode': 'per-monitor', 'blocks': {'DP-1': 0}}):
            pending = self.preview()
            with patch.object(backend, 'command_json', return_value=[{'id': 1, 'monitor': 'DP-2'}]), patch.object(backend, 'run', return_value='') as runner:
                backend.action({'kind': 'display-keep', 'token': pending['token']})
        saved = json.loads(backend.SETTINGS.read_text())
        self.assertEqual(saved['assignments'], {})
        self.assertEqual(saved['legacyAssignments'], {'1': 'DP-1'})
        self.assertEqual(saved['workspaceMode'], 'per-monitor')
        self.assertNotIn('hl.workspace_rule', backend.MANAGED.read_text())
        self.assertFalse(any(call.args[0][:2] == ['hyprctl', 'dispatch'] for call in runner.call_args_list))

    def test_pinned_shortcuts_persist_only_after_keep(self):
        with patch.object(backend, 'workspace_policy', return_value={'mode':'per-monitor'}):
            pending = backend.action({'kind':'display-preview', 'monitors': self.monitors, 'workspaceShortcutMode':'pinned', 'workspaceShortcutTargets':{'1':'DP-2'}})['pending']
            self.assertFalse(backend.MANAGED.exists())
            with patch.object(backend, 'run', return_value=''):
                backend.action({'kind':'display-keep', 'token':pending['token']})
        self.assertEqual(json.loads(backend.SETTINGS.read_text())['workspaceShortcutTargets'], {'1':'DP-2'})
        self.assertIn('SUPER + code:10', backend.MANAGED.read_text())

    def test_confirmation_is_persisted_only_after_runtime_apply(self):
        def applying(layout):
            state = backend.read_json(backend.PENDING)
            self.assertFalse(state['ready'])
            self.assertEqual(state['confirmationMonitor'], 'DP-1')
        self.apply.side_effect = applying
        pending = self.preview()
        self.assertTrue(pending['ready'])
        self.assertTrue(backend.read_json(backend.PENDING)['ready'])

    def test_confirmation_uses_a_surviving_monitor(self):
        rows = [monitor(enabled=False), monitor('DP-2', 1920)]
        result = backend.action({'kind': 'display-preview', 'monitors': rows, 'confirmationMonitor': 'DP-1'})
        self.assertEqual(result['pending']['confirmationMonitor'], 'DP-2')

    def test_keep_moves_existing_assigned_workspaces(self):
        pending = self.preview()
        with patch.object(backend, 'command_json', return_value=[{'id': 1, 'monitor': 'DP-2'}, {'id': 9, 'monitor': 'DP-2'}]), patch.object(backend, 'run', return_value='') as runner:
            backend.action({'kind': 'display-keep', 'token': pending['token']})
        runner.assert_any_call(['hyprctl', 'dispatch', 'hl.dsp.workspace.move({ workspace = "1", monitor = "DP-1" })'])
        self.assertFalse(any('workspace = "9"' in call.args[0][-1] for call in runner.call_args_list))

    def test_failed_workspace_move_restores_files_and_previous_destinations(self):
        pending = self.preview()
        # Two destinations: the first move succeeds, the second is rejected.
        data = backend.read_json(backend.PENDING)
        data['layout']['assignments']['2'] = 'DP-1'
        backend.atomic_write(backend.PENDING, json.dumps(data))
        def reply(argv, **kwargs):
            if argv == ['hyprctl', 'dispatch', 'hl.dsp.workspace.move({ workspace = "2", monitor = "DP-1" })']:
                return 'Error moving workspace'
            return ''
        with patch.object(backend, 'command_json', return_value=[{'id': 1, 'monitor': 'DP-2'}, {'id': 2, 'monitor': 'DP-2'}]), patch.object(backend, 'run', side_effect=reply) as runner:
            with self.assertRaisesRegex(ValueError, 'Error moving'):
                backend.action({'kind': 'display-keep', 'token': pending['token']})
        runner.assert_any_call(['hyprctl', 'dispatch', 'hl.dsp.workspace.move({ workspace = "1", monitor = "DP-2" })'], optional=True)
        self.assertFalse(backend.MANAGED.exists())
        self.assertFalse(backend.SETTINGS.exists())
        self.assertFalse(backend.PENDING.exists())

    def test_expired_preview_reverts_and_cannot_be_kept(self):
        pending = self.preview()
        with patch.object(backend.time, 'time', return_value=pending['expires'] + 1):
            with self.assertRaisesRegex(ValueError, 'expired'):
                backend.action({'kind': 'display-keep', 'token': pending['token']})
        self.assertFalse(backend.PENDING.exists())
        self.assertFalse(backend.MANAGED.exists())
        self.assertEqual(self.apply.call_args.args[0]['monitors'], self.monitors)

    def test_failed_config_validation_restores_previous_files_and_runtime(self):
        backend.atomic_write(backend.MANAGED, '-- previous\n')
        backend.atomic_write(backend.SETTINGS, '{"previous": true}')
        pending = self.preview()
        with patch.object(backend, 'run', side_effect=lambda argv, **kwargs: 'bad config' if argv[-1] == 'configerrors' else ''):
            with self.assertRaisesRegex(ValueError, 'bad config'):
                backend.action({'kind': 'display-keep', 'token': pending['token']})
        self.assertEqual(backend.MANAGED.read_text(), '-- previous\n')
        self.assertEqual(backend.SETTINGS.read_text(), '{"previous": true}')
        self.assertEqual(backend.MONITORS_CONFIG.read_text(), '-- existing monitor configuration\n')
        self.assertFalse(backend.PENDING.exists())


class ActionTests(unittest.TestCase):
    def test_background_helper_does_not_hold_the_rpc_output_pipe_open(self):
        # Like the native recorder, the helper exits while its child remains.
        backend.run(['/bin/sh', '-c', 'sleep 0.3 &'], timeout=0.15, discard_output=True)

    def test_start_recording_never_toggles_off_an_existing_recording(self):
        with patch.object(backend, 'recording_active', return_value=True), patch.object(backend, 'run') as run:
            with self.assertRaisesRegex(ValueError, 'already running'):
                backend.action({'kind': 'record'})
            run.assert_not_called()
            backend.action({'kind': 'record', 'stop': True})
            run.assert_called_once_with(['omarchy-capture-screenrecording', '--stop-recording'], timeout=20, discard_output=True)

    def test_output_switch_does_not_rewire_dsp_or_easyeffects_streams(self):
        streams = [{'index': 1, 'properties': {}}, {'index': 2, 'properties': {'application.name': 'EasyEffects'}},
                   {'index': 3, 'properties': {'application.name': 'Browser'}}]
        with patch.object(backend, 'command_json', return_value=streams), patch.object(backend, 'run') as run:
            backend.action({'kind': 'default-output', 'target': 'headphones'})
            moved = [call.args[0] for call in run.call_args_list if call.args[0][1] == 'move-sink-input']
            self.assertEqual(moved, [['pactl', 'move-sink-input', '3', 'headphones']])

    def test_volume_and_mute_use_argv_without_shell_interpolation(self):
        with patch.object(backend, 'run') as run:
            backend.action({'kind': 'volume', 'category': 'stream', 'target': '42', 'value': .65})
            run.assert_called_once_with(['pactl', 'set-sink-input-volume', '42', '65%'])
        with patch.object(backend, 'run') as run:
            backend.action({'kind': 'mute', 'category': 'input', 'target': 'alsa_input', 'value': True})
            run.assert_called_once_with(['pactl', 'set-source-mute', 'alsa_input', '1'])

    def test_bad_audio_values_and_custom_dns_never_execute(self):
        with patch.object(backend, 'run') as run:
            for value in (-1, 2, float('nan'), float('inf')):
                with self.assertRaises(ValueError):
                    backend.action({'kind': 'volume', 'target': 'sink', 'value': value})
            with self.assertRaises(ValueError):
                backend.action({'kind': 'dns', 'provider': 'Custom', 'servers': '1.1.1.1;touch /tmp/pwned'})
            run.assert_not_called()

    def test_brightness_targets_are_checked_and_dns_is_sent_on_stdin(self):
        with patch.object(backend, 'monitors_snapshot', return_value=[monitor()]), patch.object(backend, 'run') as run:
            with self.assertRaises(ValueError):
                backend.action({'kind': 'brightness', 'monitor': 'missing', 'value': 30})
            run.assert_not_called()
            backend.action({'kind': 'dns', 'provider': 'Custom', 'servers': '1.1.1.1 2606:4700:4700::1111'})
            self.assertEqual(run.call_args.args[0], ['omarchy-dns', 'Custom'])
            self.assertIn('1.1.1.1', run.call_args.kwargs['stdin'])



class ReminderTests(unittest.TestCase):
    def test_reads_existing_omarchy_timers_in_due_order(self):
        rows = [{'label': 'Later', 'at': 200}, {'label': 'Earlier', 'at': 100}]
        with patch.object(backend, 'run', return_value=json.dumps({'reminders': rows})) as run:
            result = backend.reminders_snapshot()
        self.assertTrue(result['available'])
        self.assertEqual([row['label'] for row in result['items']], ['Earlier', 'Later'])
        run.assert_called_once_with(['omarchy-reminder', 'show', '--json'], optional=True)

    def test_unavailable_is_distinct_from_empty(self):
        for raw in ('', 'invalid', '{}', '{"reminders":null}'):
            with patch.object(backend, 'run', return_value=raw):
                self.assertFalse(backend.reminders_snapshot()['available'])
        with patch.object(backend, 'run', return_value='{"reminders":[]}'):
            self.assertEqual(backend.reminders_snapshot(), {'available': True, 'items': []})


class ReminderRemovalTests(unittest.TestCase):
    def test_only_selected_timer_and_message_are_removed(self):
        with tempfile.TemporaryDirectory() as directory:
            unit = 'omarchy-reminder-15m-1234567890'
            folder = Path(directory) / 'omarchy-reminders'
            folder.mkdir()
            message = folder / (unit + '.message')
            message.write_text('Reminder')
            other = folder / 'omarchy-reminder-30m-1234567890.message'
            other.write_text('Keep')
            with patch.dict(backend.os.environ, {'XDG_RUNTIME_DIR': directory}), patch.object(backend, 'run', return_value='') as run:
                self.assertTrue(backend.action({'kind': 'reminder-remove', 'target': unit})['ok'])
            run.assert_any_call(['systemctl', '--user', 'stop', unit + '.timer', unit + '.service'])
            self.assertFalse(message.exists())
            self.assertTrue(other.exists())

    def test_invalid_units_never_reach_systemctl(self):
        for unit in ('other.service', '../file', 'omarchy-reminder-*.timer', '--all', ''):
            with patch.object(backend, 'run') as run, self.assertRaises(ValueError):
                backend.action({'kind': 'reminder-remove', 'target': unit})
            run.assert_not_called()


class WorkspacePolicyTests(unittest.TestCase):
    def test_policy_reads_only_fixture_engine_and_blocks(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            with patch.object(backend, 'WORKSPACE_ENGINE', root / 'engine.lua'), patch.object(backend, 'WORKSPACE_BLOCKS', root / 'blocks'):
                self.assertEqual(backend.workspace_policy(), {'mode': 'global', 'blocks': {}})
                (root / 'engine.lua').touch()
                (root / 'blocks').write_text('0\tDP-1\tDisplay one\n1\tDP-2\tDisplay two\ninvalid\n')
                self.assertEqual(backend.workspace_policy(), {'mode': 'per-monitor', 'blocks': {'DP-1': 0, 'DP-2': 1}})


class WorkspaceFocusTests(unittest.TestCase):
    def test_monitor_local_focus_uses_host_dispatch(self):
        with patch.object(backend, 'workspace_policy', return_value={'mode': 'per-monitor'}), patch.object(backend, 'monitors_snapshot', return_value=[monitor('DP-2')]), patch.object(backend, 'run', return_value='ok') as runner:
            self.assertTrue(backend.action({'kind': 'workspace-focus', 'monitor': 'DP-2', 'slot': 3})['ok'])
            runner.assert_called_once_with(['hyprctl', 'dispatch', 'o.workspaces.focus(3, "DP-2")'])

    def test_invalid_slot_output_or_host_never_dispatches(self):
        with patch.object(backend, 'workspace_policy', return_value={'mode': 'per-monitor'}), patch.object(backend, 'monitors_snapshot', return_value=[monitor(), monitor('DP-2', enabled=False)]), patch.object(backend, 'run') as runner:
            for slot, output in [(0, 'DP-1'), (11, 'DP-1'), (True, 'DP-1'), ('1', 'DP-1'), (1, 'MISSING'), (1, 'DP-2'), (1, 'DP-1") malicious')]:
                with self.assertRaises(ValueError):
                    backend.action({'kind': 'workspace-focus', 'monitor': output, 'slot': slot})
            runner.assert_not_called()
            with patch.object(backend, 'workspace_policy', return_value={'mode': 'global'}), self.assertRaises(ValueError):
                backend.action({'kind': 'workspace-focus', 'monitor': 'DP-1', 'slot': 1})

    def test_host_rejection_is_reported(self):
        with patch.object(backend, 'workspace_policy', return_value={'mode': 'per-monitor'}), patch.object(backend, 'monitors_snapshot', return_value=[monitor()]), patch.object(backend, 'run', return_value='Error: monitor disappeared'):
            with self.assertRaisesRegex(ValueError, 'monitor disappeared'):
                backend.action({'kind': 'workspace-focus', 'monitor': 'DP-1', 'slot': 1})


if __name__ == '__main__':
    unittest.main()
