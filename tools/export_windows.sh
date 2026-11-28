#!/usr/bin/env bash
# Builds the Windows .exe and packs it as dist/OfficeMeltdown-windows.zip (what players download).
# Needs: Godot 4.4.1 on PATH as `godot` (or set GODOT=/path/to/godot) and the 4.4.1 export templates installed.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
mkdir -p build/windows dist
rm -f build/windows/*
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --export-release "Windows Desktop"
python3 - <<'PY'
import zipfile
with zipfile.ZipFile("dist/OfficeMeltdown-windows.zip", "w", zipfile.ZIP_DEFLATED) as z:
    z.write("build/windows/OfficeMeltdown.exe", "OfficeMeltdown.exe")
print("dist/OfficeMeltdown-windows.zip written")
PY
