#!/usr/bin/env bash
# Explicit desktop smoke test; no dependency on a particular bar plugin.
set -euo pipefail
[[ $(omarchy-shell shell ping) == ok ]]
trap 'omarchy-shell shell hide velunori.control-center >/dev/null 2>&1 || true' EXIT
[[ $(omarchy-shell shell summon velunori.control-center '{}') == ok ]]
ready=false
for attempt in {1..30}; do
  if omarchy-shell velunori.control-center status | python3 -c 'import json,sys;d=json.load(sys.stdin);sys.exit(0 if any(w.get("opened") and w.get("width",0)>0 for w in d.get("instances",[])) else 1)'; then ready=true; break; fi
  sleep 0.1
done
[[ $ready == true ]] || { echo 'Control Center did not open.' >&2; exit 1; }
omarchy-shell shell hide velunori.control-center
echo 'PASS: Control Center opened and closed through the current bar.'
