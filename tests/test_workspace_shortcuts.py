import json
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
import test_backend as fixtures

backend = fixtures.backend
monitor = fixtures.monitor


class WorkspaceShortcutTests(unittest.TestCase):
    def validate(self, **changes):
        rows = [monitor(), monitor('DP-2', 1920, description='Display two')]
        payload = {'monitors': rows, **changes}
        with patch.object(backend, 'workspace_policy', return_value={'mode': 'per-monitor'}), patch.object(backend, 'read_json', return_value={}):
            return backend.validate_layout(payload, rows)

    def test_default_keeps_native_shortcuts(self):
        layout = self.validate()
        self.assertEqual(layout['workspaceShortcutMode'], 'local')
        self.assertNotIn('o.rebind', backend.lua_layout(layout))

    def test_pinned_targets_preserve_host_ownership_and_record_identity(self):
        layout = self.validate(workspaceShortcutMode='pinned', workspaceShortcutTargets={'1': 'DP-2'})
        self.assertEqual(layout['workspaceShortcutDescriptions']['DP-2'], 'Display two')
        self.assertEqual(layout['assignments'], {})
        self.assertNotIn('workspace_rule', backend.lua_layout(layout))
        self.assertIn('SUPER + code:10', backend.lua_layout(layout))

    def test_bad_modes_targets_and_slots_rejected(self):
        for changes in [{'workspaceShortcutMode':'bad'}, {'workspaceShortcutTargets':[]},
                        {'workspaceShortcutTargets':{'11':'DP-1'}}, {'workspaceShortcutTargets':{'1':'missing'}},
                        {'workspaceShortcutTargets':{'1':'DP-1") execute()'}}]:
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                self.validate(**changes)

    def test_disconnected_saved_target_retained_and_not_replaced_by_new_target(self):
        rows = [monitor()]
        saved = {'workspaceShortcutTargets':{'1':'DP-2'},'workspaceShortcutDescriptions':{'DP-2':'Display two'}}
        with patch.object(backend, 'workspace_policy', return_value={'mode':'per-monitor'}), patch.object(backend, 'read_json', return_value=saved):
            layout = backend.validate_layout({'monitors':rows,'workspaceShortcutMode':'pinned','workspaceShortcutTargets':{'1':'DP-2'}}, rows)
        self.assertEqual(layout['workspaceShortcutDescriptions'], {'DP-2':'Display two'})

    def test_generated_lua_follows_identity_and_falls_back_when_disconnected(self):
        layout = self.validate(workspaceShortcutMode='pinned', workspaceShortcutTargets={'1':'DP-2', '10':'DP-1'})
        stub = '''
local outputs = {{name="DP-9", description="Display two"}, {name="DP-2", description="Different monitor"}}
local bindings = {}
local picked = {}
hl = {monitor=function() end, get_monitors=function() return outputs end}
o = {rebind=function(key, description, fn) bindings[key] = fn end,
     workspaces={focus=function(slot, output) return function() picked={slot=slot, output=output} end end}}
'''
        assertions = '''
assert(bindings["SUPER + code:10"] and bindings["SUPER + code:19"])
assert(not bindings["SUPER + SHIFT + code:10"])
bindings["SUPER + code:10"]()
assert(picked.slot == 1 and picked.output == "DP-9")
outputs = {{name="DP-2",description="Different monitor"}}
bindings["SUPER + code:10"]()
assert(picked.slot == 1 and picked.output == nil)
bindings["SUPER + code:19"]()
assert(picked.slot == 10 and picked.output == nil)
'''
        subprocess.run(['lua','-'],input=stub+backend.lua_layout(layout)+assertions,text=True,check=True,capture_output=True)

    def test_return_to_local_keeps_choices_without_emitting_rebindings(self):
        layout = self.validate(workspaceShortcutMode='local', workspaceShortcutTargets={'1':'DP-2'})
        self.assertEqual(layout['workspaceShortcutTargets'], {'1':'DP-2'})
        self.assertNotIn('o.rebind', backend.lua_layout(layout))
