#!/usr/bin/env bash
# Linux x86_64 build host. Keep templates and editor outside the web root.
set -euo pipefail
cd "$(dirname "$0")/../.."
root=$PWD
export XDG_DATA_HOME="$root/build/cache/data"
templates="$XDG_DATA_HOME/godot/export_templates/4.6.2.stable"
mkdir -p "$templates"
cd build/cache
base=https://github.com/godotengine/godot/releases/download/4.6.2-stable
editor=Godot_v4.6.2-stable_linux.x86_64
archive=Godot_v4.6.2-stable_export_templates.tpz
fetch() {
    if ! echo "$2  $1" | sha512sum --check --status 2>/dev/null; then
        curl -fsSL --retry 3 "$base/$1" -o "$1"
        echo "$2  $1" | sha512sum -c -
    fi
}
fetch "$editor.zip" b6e4d5a716085e9649905be2afe77f723f97853544fb33392ce3d32594c730a95d9eb4d1042ed51508904c9e1d996bd36b7c7a2bf4f93f5b1885e98d81b792e7
fetch "$archive" ce6a91e8d86df3183452c5e40d75fa0faf94268257b1d3dc1e4538caa277ca7c0fd3d113f8104a5515c3af84d49c5cefc77d7d1e7847ba422413d5466feb49fd
python3 -m zipfile -e "$editor.zip" .
chmod +x "$editor"
python3 - "$archive" "$templates" <<'PY'
from pathlib import Path
import sys, zipfile
name = "web_nothreads_release.zip"
with zipfile.ZipFile(sys.argv[1]) as z:
    (Path(sys.argv[2]) / name).write_bytes(z.read("templates/" + name))
PY
GODOT_BIN="$PWD/$editor" bash "$root/tools/web/build.sh"
