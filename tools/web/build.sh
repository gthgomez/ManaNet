#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
root=$PWD
engine=$(realpath "$(command -v "${GODOT_BIN:-godot}")")
[[ $("$engine" --version) == 4.6.2.* ]] || { echo "Requires Godot 4.6.2"; exit 1; }
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir -p build/web
mkdir -p "$stage/art/references/authoritative/nov-2026"
cp art/references/authoritative/nov-2026/reference_{a_main_menu,b_map_select,c_gameplay}.png "$stage/art/references/authoritative/nov-2026/"
cp -R assets autoloads data feedback input rendering scenes simulation ui project.godot "$stage/"
# The all-resources export also bundles unreferenced, imported textures.
# Omit archival key art and platform launcher layers only in this temporary
# copy. The game uses assets/arcana, sprites/production and the new boot mark.
rm -f "$stage/assets"/{splash,icon_bg,icon_fg,icon_mono,icon_premium}.png{,.import} \
      "$stage/assets/sprites"/{enemies,maps,towers}/*.jpg{,.import} \
      "$stage/assets/sprites/ui"/title_logo.png{,.import}
rm -f "$stage/scenes/AutomatedTest.tscn" "$stage/scenes/SimTest.tscn"
cp tools/web/observer.gd.txt "$stage/WebObserver.gd"
cp tools/web/preset.cfg "$stage/export_presets.cfg"
cd "$stage"
sed -i '/^\[autoload\]/a WebObserver="*res://WebObserver.gd"' project.godot
"$engine" --headless --import > "$root/build/import.log" 2>&1 || { tail -50 "$root/build/import.log"; exit 1; }
"$engine" --headless --script "$root/tools/web/prepare_launch.gd" -- "$root/tools/web/launch.html" "$root/build/web"
"$engine" --headless --export-release Web "$root/build/web/index.html" > "$root/build/export.log" 2>&1 || { tail -50 "$root/build/export.log"; exit 1; }
if grep -E 'SCRIPT ERROR|^ERROR:' "$root"/build/{import,export}.log; then exit 1; fi
for ext in html wasm pck js; do test -s "$root/build/web/index.$ext"; done
test -s "$root/build/web/district.webp"
grep -q 'manaFirstFrame' "$root/build/web/index.html"
# Review-only files are outside the Godot resource pack and loaded on demand.
cp "$root/tools/web/compare.html" "$root/build/web/"
cp "$root/docs/arcana-review/"plaza-{combat,inspect}.png "$root/build/web/"
cp "$root/art/references/authoritative/nov-2026/reference_c_gameplay.png" "$root/build/web/vision.png"
du -sh "$root/build/web"
