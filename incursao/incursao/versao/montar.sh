#!/usr/bin/env bash
# Monta o ZIP do jogo para Windows, no Git Bash:  versao/montar.sh [--demo] <pasta de saída> [pasta dos modelos de exportação]
# Com --demo, só a Base Harpia e as fases dela (Themes.DEMO). Com --mac, a mesma demonstração para macOS (Intel e Apple),
# assinada só localmente (sem conta da Apple): quem baixa precisa liberar o programa nos Ajustes, como diz LEIA-ME-MAC.txt.
# A versão sai de config/version, em project.godot. Os modelos são os de Godot_v4.7-stable_export_templates.tpz; a pasta
# dada tem de conter Godot/export_templates/4.7.stable. Sem ela, vale a instalação normal do Godot (%APPDATA%).
# Com --android, o jogo inteiro em um APK para celular e tablet, assinado com a chave de teste desta máquina: serve para instalar
# à mão, não para a loja. --android-teste leva o código do emulador e, ao abrir, roda tests/toque. O iPhone só se monta em um Mac:
# .github/workflows/incursao-ios.yml.
set -euo pipefail
cd "$(dirname "$0")/.."
PRESET=Windows; NAME=Incursao; DEMO=
MAC=
ANDROID=
[ "${1:-}" = --demo ] && { PRESET=Demo; NAME=Incursao-demo; DEMO=1; shift; }
[ "${1:-}" = --mac ] && { MAC=1; shift; }
[ "${1:-}" = --android ] && { ANDROID=1; shift; }
[ "${1:-}" = --android-teste ] && { ANDROID=teste; shift; }
[ $# -ge 1 ] || { echo "uso: versao/montar.sh [--demo] <pasta de saída> [pasta dos modelos]"; exit 2; }
mkdir -p "$1"
OUT=$(cygpath -m "$(cd "$1" && pwd)")
[ $# -ge 2 ] && export APPDATA=$(cygpath -w "$(cd "$2" && pwd)")
G=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_*/Godot_v4*_console.exe | tail -1)}
V=$(sed -n 's/^config\/version="\(.*\)".*/\1/p' project.godot)
if [ -n "$ANDROID" ]; then # em uma cópia, como no Mac: as texturas mudam de formato e de tamanho
  C="$OUT/android-projeto"; mkdir -p "$C" "$OUT/$V"; A="$OUT/$V/Incursao-$V.apk"
  find "$C" -mindepth 1 -maxdepth 1 ! -name .godot -exec rm -rf {} +
  { git ls-files -z .; git ls-files -z -o --exclude-standard .; } | grep -zvE '^(shots|models/fontes)/' | tar --null -T - -c | tar -x -C "$C"
  python versao/para_celular.py "$C" android $([ "$ANDROID" = teste ] && echo teste)
  COMO=--export-release
  N=$(echo "$V" | awk -F. '{ print $1 * 10000 + $2 * 100 + $3 }') # 0.2.4 vira 204: o Android só troca um jogo instalado por um de número maior
  sed -i "/^name=\"Android\"/,/^\[preset.4\]/s#^version/code=.*#version/code=$N#" "$C/export_presets.cfg"
  if [ "$ANDROID" = teste ]; then
    COMO=--export-debug; A="$OUT/$V/Incursao-$V-teste.apk"
    sed -i '/^name="Android"/,/^\[preset.4\]/{s#architectures/x86_64=false#architectures/x86_64=true#;s#tests/\*, ##}' "$C/export_presets.cfg"
  fi
  "$G" --headless --audio-driver Dummy --path "$C" --import > "$OUT/$V/importar-android.log" 2>&1
  export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=${CHAVE:-$(cygpath -m "$APPDATA/Godot/keystores/debug.keystore")} GODOT_ANDROID_KEYSTORE_RELEASE_USER=${CHAVE_NOME:-androiddebugkey} GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=${CHAVE_SENHA:-android}
  rm -f "$A"
  # sem --headless: só com a placa de vídeo o Godot deixa os shaders prontos, senão o aparelho leva minutos na primeira vez
  "$G" --audio-driver Dummy --path "$C" $COMO Android "$A" > "$OUT/$V/exportar-android.log" 2>&1
  [ -f "$A" ] || { echo "a exportação falhou: veja $OUT/$V/exportar-android.log"; exit 1; }
  python - "$A" <<'P'
import sys, zipfile
n = zipfile.ZipFile(sys.argv[1]).namelist()
if not any("dados/cmu.json" in x for x in n) or any("fuzil.json" in x for x in n):
    sys.exit("o APK não confere: falta dados/cmu.json, ou entrou o arquivo da Rokoko")
print(f"{sys.argv[1]}: {__import__('os').path.getsize(sys.argv[1]) / 1e6:.0f} MB, {len(n)} arquivos")
P
  exit
fi
if [ -n "$MAC" ]; then
  # o Godot só exporta para chip da Apple com as texturas também importadas em ETC2 e ASTC: isso é feito em uma cópia, para não pesar o projeto de todo dia
  [ -f versao/site/local.env ] || { echo "falta versao/site/local.env, com ENDERECO=nome.do.site"; exit 1; }
  C="$OUT/mac-projeto"; Z="$OUT/$V/Incursao-demo-$V-mac.zip"; mkdir -p "$C" "$OUT/$V"
  find "$C" -mindepth 1 -maxdepth 1 ! -name .godot -exec rm -rf {} +
  { git ls-files -z .; git ls-files -z -o --exclude-standard .; } | grep -zvE '^(shots|models/fontes|tests)/' | tar --null -T - -c | tar -x -C "$C"
  [ -d "$C/.godot" ] || cp -r .godot "$C/"
  python versao/para_mac.py "$C"
  echo "{\"url\": \"https://$(sed -n 's/^ENDERECO=//p' versao/site/local.env | tr -d '\r')\"}" > "$C/dados/servidor.json"
  "$G" --headless --audio-driver Dummy --path "$C" --import > "$OUT/$V/importar-mac.log" 2>&1
  rm -f "$Z"
  "$G" --headless --audio-driver Dummy --path "$C" --export-release Mac "$Z" > "$OUT/$V/exportar-mac.log" 2>&1
  "$G" --headless --audio-driver Dummy --path "$C" --script res://versao/creditos.gd -- "$OUT/$V/CREDITOS.txt" > /dev/null 2>&1
  python versao/conferir_mac.py "$Z" "$V" "$OUT/$V/CREDITOS.txt"
  exit
fi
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
    r="temas/amazonia/regioes/$(sed -n 's/.*"id": "\([a-z_]*\)".*/\1/p' "$f" | head -1).webp"
    if grep -aqF "$r" "$D/Incursao.exe"; then echo "$r entrou na demonstração; acrescente em export_presets.cfg"; exit 1; fi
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
