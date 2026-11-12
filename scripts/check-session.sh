#!/usr/bin/env bash
set -euo pipefail
repo_dir=$(cd "$(dirname "$0")/.." && pwd -P)
clock_check="$(dirname "$repo_dir")/clock/scripts/check-session.sh"
if [[ -f "$clock_check" ]]; then bash "$clock_check" "$@"; fi
omarchy-shell velunori settings
status=$(omarchy-shell velunori.control-center status)
python3 -c 'import json,sys; d=json.load(sys.stdin); assert d.get("legacyPanelLinks") is False; assert any(w["opened"] for w in d["instances"]); print("PASS: standalone Control Center is open with native panel links disabled.")' <<< "$status"
omarchy-shell velunori hideSettings
