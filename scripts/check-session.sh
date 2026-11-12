#!/usr/bin/env bash
set -euo pipefail
repo_dir=$(cd "$(dirname "$0")/.." && pwd -P)
clock_check="$(dirname "$repo_dir")/clock/scripts/check-session.sh"
if [[ -f "$clock_check" ]]; then bash "$clock_check" "$@"; fi
omarchy-shell velunori status | python3 -c '
import json,sys
s=json.load(sys.stdin)
if tuple(map(int,s.get("coreVersion","0.0.0").split("."))) < (0,4,1):
 sys.exit("Loaded core is outdated. Run the Control Center installer, which restarts the shell.")
legacy={"omarchy.audio","omarchy.network","omarchy.monitor","omarchy.power","omarchy.indicators"}
if any(w.get("id") in legacy and w.get("visible") and w.get("width",0)>0 for w in s.get("widgets",[])):
 sys.exit("Legacy device widgets are still visible. Rerun the Control Center installer to finish migration.")
'
omarchy-shell velunori settings
ready=false
for attempt in {1..30}; do
  if omarchy-shell velunori.control-center status | python3 -c 'import json,sys; d=json.load(sys.stdin); sys.exit(0 if d.get("legacyPanelLinks") is False and any(w.get("opened") for w in d.get("instances",[])) else 1)'; then ready=true; break; fi
  sleep 0.1
done
omarchy-shell velunori hideSettings
[[ $ready == true ]] || { echo 'Control Center did not open; migration or widget loading is incomplete.' >&2; exit 1; }
echo 'PASS: standalone Control Center opened and closed; duplicate device controls are absent.'
