#!/usr/bin/env bash
# Monta o ZIP do jogo para Windows, no Git Bash:  versao/montar.sh <pasta de saída> [pasta dos modelos de exportação]
# A versão sai de config/version, em project.godot. Os modelos são os de Godot_v4.7-stable_export_templates.tpz; a pasta
# dada tem de conter Godot/export_templates/4.7.stable. Sem ela, vale a instalação normal do Godot (%APPDATA%).
set -euo pipefail
cd "$(dirname "$0")/.."
[ $# -ge 1 ] || { echo "uso: versao/montar.sh <pasta de saída> [pasta dos modelos]"; exit 2; }
mkdir -p "$1"
OUT=$(cygpath -m "$(cd "$1" && pwd)")
[ $# -ge 2 ] && export APPDATA=$(cygpath -w "$(cd "$2" && pwd)")
G=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_*/Godot_v4*_console.exe | tail -1)}
V=$(sed -n 's/^config\/version="\(.*\)".*/\1/p' project.godot)
D="$OUT/$V/Incursao"
mkdir -p "$D"
rm -f "$D/Incursao.exe"
HERE=$(cygpath -m "$PWD")
"$G" --headless --audio-driver Dummy --path "$HERE" --export-release Windows "$D/Incursao.exe" > "$OUT/$V/exportar.log" 2>&1
if ! grep -aqF "dados/cmu.json" "$D/Incursao.exe"; then echo "a exportação falhou: veja $OUT/$V/exportar.log"; exit 1; fi
if grep -aqF "dados/fuzil.json" "$D/Incursao.exe"; then echo "o arquivo da Rokoko entrou no programa; parei"; exit 1; fi
"$G" --headless --audio-driver Dummy --path "$HERE" --script res://versao/creditos.gd -- "$D/CREDITOS.txt" > /dev/null 2>&1
{ printf '\xef\xbb\xbf'; sed "s/VERSAO/$V/; s/\r*$/\r/" versao/LEIA-ME.txt; } > "$D/LEIA-ME.txt"
python - "$OUT/$V" "Incursao-$V-windows.zip" <<'P'
import pathlib, sys, zipfile
base = pathlib.Path(sys.argv[1])
with zipfile.ZipFile(base / sys.argv[2], "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
    for f in sorted((base / "Incursao").iterdir()):
        z.write(f, f"Incursao/{f.name}")
print(f"{base / sys.argv[2]}: {(base / sys.argv[2]).stat().st_size / 1e6:.0f} MB")
P
