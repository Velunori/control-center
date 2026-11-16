#!/usr/bin/env bash
set -euo pipefail
repo_dir=$(cd "$(dirname "$0")/.." && pwd -P)
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy"
lib_dir="$config_dir/plugins/lib"
plugin_dir="$config_dir/plugins/velunori.control-center"
for executable in python3 pactl ip hyprctl omarchy omarchy-shell; do
  command -v "$executable" >/dev/null || { echo "Missing: $executable" >&2; exit 1; }
done
bash "$lib_dir/scripts/check-install.sh"
bash "$lib_dir/scripts/check-consumer.sh" "$repo_dir"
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
python3 "$repo_dir/scripts/migrate.py" "$config_dir/shell.json"
omarchy restart shell
omarchy-shell shell listPlugins | python3 -c '
import json,sys
plugins=json.load(sys.stdin)
sys.exit(0 if any(p.get("id")=="velunori.control-center" and p.get("enabled") for p in plugins) else 1)
'
rollback_needed=false
trap - ERR
echo 'Control Center installed. No native Omarchy device-panel links remain in the feature.'
echo 'Run the desktop check (the installer already restarted the shell):'
echo "  bash $repo_dir/scripts/check-session.sh"
