#!/usr/bin/env bash
set -euo pipefail
repo_dir=$(cd "$(dirname "$0")/.." && pwd -P)
core_dir="${VELUNORI_CORE_PATH:-$(dirname "$repo_dir")/core}"
layout="${VELUNORI_TEST_LAYOUT:-copy}"
[[ "$layout" == copy || "$layout" == symlink ]] || { echo 'Unknown installation layout' >&2; exit 1; }
python3 -m unittest discover -s "$repo_dir/tests" -p 'test_*.py'
node "$repo_dir/tests/model.test.mjs"
runtime_dir=$(mktemp -d)
trap 'rm -rf "$runtime_dir"' EXIT
chmod 700 "$runtime_dir"
mkdir -p "$runtime_dir/velunori.control-center" "$runtime_dir/velunori.core" "$runtime_dir/imports/qs"
cp "$repo_dir/"*.qml "$repo_dir/"*.js "$repo_dir/qmldir" "$runtime_dir/velunori.control-center/"
cp "$repo_dir/backend.py" "$runtime_dir/velunori.control-center/"
cp -r "$repo_dir/components" "$runtime_dir/velunori.control-center/"
cp -r "$core_dir/kit" "$core_dir/components" "$core_dir/design" "$core_dir/assets" "$runtime_dir/velunori.core/"
if [[ "$layout" == symlink ]]; then
  mkdir "$runtime_dir/checkouts"
  mv "$runtime_dir/velunori.control-center" "$runtime_dir/checkouts/control-center"
  mv "$runtime_dir/velunori.core" "$runtime_dir/checkouts/core"
  ln -s core "$runtime_dir/checkouts/velunori.core"
  ln -s "$runtime_dir/checkouts/control-center" "$runtime_dir/velunori.control-center"
  ln -s "$runtime_dir/checkouts/core" "$runtime_dir/velunori.core"
fi
shell_dir="${OMARCHY_PATH:-/usr/share/omarchy}/shell"
for module in Commons Ui; do
  ln -s "$shell_dir/$module" "$runtime_dir/imports/qs/$module"
  ln -s "$shell_dir/$module" "$runtime_dir/$module"
done
/usr/lib/qt6/bin/qmllint -I "$runtime_dir/imports" --unqualified info --missing-property warning --incompatible-type info \
  "$runtime_dir/velunori.control-center/"*.qml "$runtime_dir/velunori.control-center/components/"*.qml \
  > "$runtime_dir/lint.log" 2>&1 || { cat "$runtime_dir/lint.log"; exit 1; }
probe_dir="$runtime_dir/imports/Velunori/TestInput"
mkdir -p "$probe_dir"
/usr/lib/qt6/moc $(pkg-config --cflags Qt6Qml) "$repo_dir/tests/wheel-input.cpp" -o "$runtime_dir/wheel-input.moc"
c++ -std=c++17 -fPIC -shared "$repo_dir/tests/wheel-input.cpp" -I"$runtime_dir" \
  $(pkg-config --cflags --libs Qt6Quick Qt6Qml Qt6Gui) -o "$probe_dir/libwheelprobe.so"
cat > "$probe_dir/qmldir" <<'EOF'
module Velunori.TestInput
plugin wheelprobe
EOF
cp "$repo_dir/tests/ui.qml" "$runtime_dir/shell.qml"
mkdir -p "$runtime_dir/bin"
cat > "$runtime_dir/bin/hyprctl" <<'EOF'
#!/bin/bash
echo '[{"name":"DP-1","width":1920,"height":1080,"refreshRate":60,"scale":1,"x":0,"y":0}]'
EOF
cat > "$runtime_dir/bin/omarchy-brightness-display" <<'EOF'
#!/bin/bash
echo 65
EOF
chmod +x "$runtime_dir/bin/"*
env -u WAYLAND_DISPLAY -u DISPLAY PATH="$runtime_dir/bin:$PATH" XDG_CONFIG_HOME="$runtime_dir/config" XDG_STATE_HOME="$runtime_dir/state" XDG_RUNTIME_DIR="$runtime_dir" \
  QML_IMPORT_PATH="$runtime_dir/imports" QT_QPA_PLATFORM=offscreen QT_QPA_PLATFORMTHEME=generic QT_QUICK_CONTROLS_STYLE=Basic QT_QUICK_BACKEND=software \
  timeout 15s quickshell -p "$runtime_dir/shell.qml" --no-color > "$runtime_dir/ui.log" 2>&1 || { cat "$runtime_dir/ui.log"; exit 1; }
cat "$runtime_dir/ui.log"
rg -q 'CONTROL_CENTER_TEST_PASSED' "$runtime_dir/ui.log"
if rg -q 'CONTROL_CENTER_TEST_FAILED|Failed to load|TypeError|ReferenceError|Binding loop|Unable to assign|Ignoring unresolvable import.*velunori' "$runtime_dir/ui.log"; then exit 1; fi
