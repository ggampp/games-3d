#!/usr/bin/env bash
# Monta o ZIP do jogo para Windows, no Git Bash:  versao/montar.sh [--demo] <pasta de saída> [pasta dos modelos de exportação]
# Com --demo, só a Base Harpia e as fases dela (Themes.DEMO).
# A versão sai de config/version, em project.godot. Os modelos são os de Godot_v4.7-stable_export_templates.tpz; a pasta
# dada tem de conter Godot/export_templates/4.7.stable. Sem ela, vale a instalação normal do Godot (%APPDATA%).
set -euo pipefail
cd "$(dirname "$0")/.."
PRESET=Windows; NAME=Incursao; DEMO=
[ "${1:-}" = --demo ] && { PRESET=Demo; NAME=Incursao-demo; DEMO=1; shift; }
[ $# -ge 1 ] || { echo "uso: versao/montar.sh [--demo] <pasta de saída> [pasta dos modelos]"; exit 2; }
mkdir -p "$1"
OUT=$(cygpath -m "$(cd "$1" && pwd)")
[ $# -ge 2 ] && export APPDATA=$(cygpath -w "$(cd "$2" && pwd)")
G=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_*/Godot_v4*_console.exe | tail -1)}
V=$(sed -n 's/^config\/version="\(.*\)".*/\1/p' project.godot)
D="$OUT/$V/$NAME"
mkdir -p "$D"
rm -f "$D/Incursao.exe"
HERE=$(cygpath -m "$PWD")
if [ -n "$DEMO" ]; then # a demonstração pede o código e troca mensagens com a página de download (scripts/contato.gd)
  [ -f versao/site/local.env ] || { echo "falta versao/site/local.env, com ENDERECO=nome.do.site"; exit 1; }
  trap 'rm -f dados/servidor.json' EXIT
  echo "{\"url\": \"https://$(sed -n 's/^ENDERECO=//p' versao/site/local.env | tr -d '\r')\"}" > dados/servidor.json
fi
"$G" --headless --audio-driver Dummy --path "$HERE" --export-release $PRESET "$D/Incursao.exe" > "$OUT/$V/exportar-$NAME.log" 2>&1
if ! grep -aqF "dados/cmu.json" "$D/Incursao.exe"; then echo "a exportação falhou: veja $OUT/$V/exportar-$NAME.log"; exit 1; fi
if grep -aqF "dados/fuzil.json" "$D/Incursao.exe"; then echo "o arquivo da Rokoko entrou no programa; parei"; exit 1; fi
if [ -n "$DEMO" ]; then # fase nova de outra base tem de entrar em exclude_filter do preset Demo
  for f in $(grep -L '"base": "harpia"' temas/amazonia/fases/*.gd); do
    if grep -aqF "${f%.gd}." "$D/Incursao.exe"; then echo "$f entrou na demonstração; acrescente em export_presets.cfg"; exit 1; fi
  done
  grep -aqF "dados/servidor.json" "$D/Incursao.exe" || { echo "a demonstração ficou sem dados/servidor.json"; exit 1; }
  V="$V, demonstração"
fi
"$G" --headless --audio-driver Dummy --path "$HERE" --script res://versao/creditos.gd -- "$D/CREDITOS.txt" > /dev/null 2>&1
{ printf '\xef\xbb\xbf'; sed "s/VERSAO/$V/; s/^SOBRE$/${DEMO:+Esta demonstração tem a Base Harpia, no Amazonas, com 7 missões. Cada missão cumprida libera as seguintes.}/; s/\r*$/\r/" versao/LEIA-ME.txt; } > "$D/LEIA-ME.txt"
V=${V%%,*}
python - "$OUT/$V" "$NAME-$V-windows.zip" "$NAME" <<'P'
import pathlib, sys, zipfile
base = pathlib.Path(sys.argv[1])
with zipfile.ZipFile(base / sys.argv[2], "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
    for f in sorted((base / sys.argv[3]).iterdir()):
        z.write(f, f"{sys.argv[3]}/{f.name}")
print(f"{base / sys.argv[2]}: {(base / sys.argv[2]).stat().st_size / 1e6:.0f} MB")
P
