#!/usr/bin/env python3
"""Migrate only known legacy controls, retaining all other settings and widget order."""
import copy
import json
import os
from pathlib import Path
import sys
import tempfile

LEGACY = {'omarchy.indicators', 'omarchy.monitor', 'omarchy.audio', 'omarchy.power', 'omarchy.network'}


def entry_id(entry):
    return entry if isinstance(entry, str) else entry.get('id')


def migrate(document):
    result = copy.deepcopy(document)
    if result.get('bar', {}).get('id') != 'velunori.core':
        raise ValueError('Activate Velunori core before installing Control Center')
    layout = result['bar']['layout']
    for section in ('left', 'center', 'right'):
        layout[section] = [entry for entry in layout.get(section, []) if entry_id(entry) not in LEGACY]
    if not any(entry_id(entry) == 'velunori.control-center' for section in ('left', 'center', 'right') for entry in layout[section]):
        layout['right'].append({'id': 'velunori.control-center', 'showTraffic': True})
    return result


def main():
    path = Path(sys.argv[1])
    result = migrate(json.loads(path.read_text()))
    fd, temp = tempfile.mkstemp(dir=path.parent, prefix='.velunori-migrate-')
    try:
        with os.fdopen(fd, 'w') as stream:
            json.dump(result, stream, indent=2)
            stream.write('\n')
        os.chmod(temp, path.stat().st_mode & 0o777)
        os.replace(temp, path)
    finally:
        Path(temp).unlink(missing_ok=True)


if __name__ == '__main__':
    main()
