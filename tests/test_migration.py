import importlib.util
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location('migration', Path(__file__).resolve().parents[1] / 'scripts/migrate.py')
migration = importlib.util.module_from_spec(spec)
spec.loader.exec_module(migration)

class MigrationTests(unittest.TestCase):
    def test_preserves_unrelated_widgets_and_is_idempotent(self):
        data = {'bar': {'id':'velunori.core', 'layout': {'left':['omarchy.workspaces'], 'center':['velunori.clock'], 'right':['omarchy.network', {'id':'omarchy.audio'}, {'id':'custom.mail','account':'keep'}, 'omarchy.bluetooth']}}, 'idle': {'lock':300}}
        result = migration.migrate(data)
        self.assertEqual(result['bar']['layout']['right'], [{'id':'custom.mail','account':'keep'}, 'omarchy.bluetooth', {'id':'velunori.control-center','showTraffic':True}])
        self.assertEqual(result, migration.migrate(result))
        self.assertEqual(data['bar']['layout']['right'][0], 'omarchy.network')
        self.assertEqual(result['idle'], data['idle'])

    def test_stock_bar_is_preserved(self):
        result = migration.migrate({'bar': {'id':'omarchy.bar'}})
        self.assertEqual(result['bar']['id'], 'omarchy.bar')
        self.assertEqual(result['bar']['layout']['right'][0]['id'], 'velunori.control-center')
