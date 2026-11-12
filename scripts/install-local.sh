#!/usr/bin/env bash
set -euo pipefail
repo_dir=$(cd "$(dirname "$0")/.." && pwd -P)
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy"
core_dir="$config_dir/plugins/velunori.core"
plugin_dir="$config_dir/plugins/velunori.control-center"
for executable in python3 pactl ip hyprctl omarchy omarchy-shell; do
  command -v "$executable" >/dev/null || { echo "Missing: $executable" >&2; exit 1; }
done
python3 - "$core_dir/manifest.json" "$config_dir/shell.json" <<'PY'
import json, sys
core = json.load(open(sys.argv[1]))
config = json.load(open(sys.argv[2]))
assert core['id'] == 'velunori.core' and tuple(map(int, core['version'].split('.'))) >= (0, 4, 1), 'Core 0.4.1 or later is required'
assert config.get('bar', {}).get('id') == 'velunori.core', 'Activate Velunori core first'
PY
bash "$core_dir/scripts/prepare-dev-layout.sh"
if [[ -e "$plugin_dir" || -L "$plugin_dir" ]]; then
  [[ -L "$plugin_dir" && $(readlink -f "$plugin_dir") == "$repo_dir" ]] || { echo "Refusing to replace $plugin_dir" >&2; exit 1; }
fi
[[ $(omarchy-shell shell ping) == ok ]]
backup=$(mktemp "$config_dir/shell.json.before-control-center.XXXXXXXX")
cp -p "$config_dir/shell.json" "$backup"
echo "Configuration backup: $backup"
rollback_needed=false
recover() {
  if [[ $rollback_needed == true ]]; then
    cp -p "$backup" "$config_dir/shell.json"
    omarchy-shell shell reloadConfig >/dev/null 2>&1 || true
    echo "Installation failed; restored $backup" >&2
  fi
}
trap recover ERR
[[ -L "$plugin_dir" ]] || ln -s "$repo_dir" "$plugin_dir"
omarchy-shell shell rescanPlugins
ready=false
for attempt in {1..30}; do
  if omarchy-shell shell listPlugins | python3 -c 'import json,sys; sys.exit(0 if any(p["id"] == "velunori.control-center" for p in json.load(sys.stdin)) else 1)'; then ready=true; break; fi
  sleep 0.2
done
[[ $ready == true ]] || { echo 'Plugin discovery failed; saved layout was not changed.' >&2; exit 1; }
rollback_needed=true
# Enable writes configuration before requesting IPC reload. A hot reload can
# temporarily stop responding even though the write succeeded; retry by restart.
if ! omarchy plugin enable velunori.control-center --section right; then
  echo 'Enable IPC interrupted; restarting to verify the saved configuration.' >&2
fi
# Load the new scoped core API and feature plugin together before removing legacy entries.
echo 'Restarting shell to load the updated core API and Control Center.'
omarchy restart shell
ready=false
for attempt in {1..30}; do
  if omarchy-shell velunori status | python3 -c 'import json,sys; d=json.load(sys.stdin); sys.exit(0 if tuple(map(int, d.get("coreVersion", "0.0.0").split("."))) >= (0,4,1) and any(w["id"] == "velunori.control-center" and w["visible"] and w["width"] > 0 for w in d["widgets"]) else 1)'; then ready=true; break; fi
  sleep 0.25
done
if [[ $ready != true ]]; then
  rollback_needed=false
  cp -p "$backup" "$config_dir/shell.json"
  omarchy-shell shell reloadConfig || true
  echo 'Control Center did not load; restored the original widget configuration.' >&2
  exit 1
fi
python3 "$repo_dir/scripts/migrate.py" "$config_dir/shell.json"
omarchy-shell shell reloadConfig || true
ready=false
for attempt in {1..30}; do
  if omarchy-shell velunori status | python3 -c '
import json,sys
s=json.load(sys.stdin)
legacy={"omarchy.monitor","omarchy.network","omarchy.audio","omarchy.power","omarchy.indicators"}
visible=[w for w in s.get("widgets",[]) if w.get("visible") and w.get("width",0)>0]
sys.exit(0 if any(w.get("id")=="velunori.control-center" for w in visible) and not any(w.get("id") in legacy for w in visible) else 1)
'; then ready=true; break; fi
  sleep 0.25
done
[[ $ready == true ]] || { echo 'Migration did not produce a bar without duplicate device controls.' >&2; false; }
rollback_needed=false
trap - ERR
echo 'Control Center installed. No native Omarchy device-panel links remain in the feature.'
echo 'Run the desktop check (the installer already restarted the shell):'
echo "  bash $repo_dir/scripts/check-session.sh"
