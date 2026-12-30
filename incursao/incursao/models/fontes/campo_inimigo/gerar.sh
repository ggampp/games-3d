#!/usr/bin/env bash
# Das fichas (.sculta) aos modelos de models/campo/. Uso: ./gerar.sh [nome...]; sem nomes, faz todos.
# Sculta modela (precisa do Node), e o Blender dá o acabamento (BLENDER aponta para outra instalação).
cd "$(dirname "$0")" || exit 1
SCULTA=${SCULTA:-npx -y sculta-3d@0.5.0}
BLENDER=${BLENDER:-C:/Program Files/Blender Foundation/Blender 5.3/blender.exe}
FOLHA=$PWD; T=$(mktemp -d); SAI=../../campo; mkdir -p $SAI
[ -f $SAI/atlas.webp ] || python atlas.py $SAI
[ $# -eq 0 ] && set -- $(ls *.sculta | sed 's/\.sculta$//' | grep -v '^comum$')
export SCULTA FOLHA T
ficha() { mkdir "$T/$1"; cat "$FOLHA/comum.sculta" "$FOLHA/$1.sculta" > "$T/$1/$1.sculta"; cd "$T/$1" || exit; o=$($SCULTA eval --scene --out "$1.glb" "$1.sculta" 2>&1); [ -f "$1.glb" ] && mv "$1.glb" "$T/" || echo "FALHA em $1: $(echo "$o" | grep ERR)"; }
export -f ficha
printf '%s\n' "$@" | xargs -P 6 -I{} bash -c 'ficha {}'
W=$(cygpath -m "$T" 2>/dev/null || echo "$T")
ls "$T"/*.glb | xargs -n1 basename | sed 's/\.glb$//' | xargs -P 6 -n 2 "$BLENDER" -b --factory-startup --python acabar.py -- "$W" "$SAI" 2>&1 | grep -E "triângulos|Error|rror:|usa o material|line [0-9]"
python - "$SAI" <<'P'
import sys, json, glob, os
d = sys.argv[1]; alvo = d + '/objetos.json'; tudo = json.load(open(alvo, encoding='utf8')) if os.path.exists(alvo) else {}
for f in glob.glob(d + '/*.parte'): tudo.update(json.load(open(f, encoding='utf8'))); os.remove(f)
tudo = {k: tudo[k] for k in sorted(tudo) if os.path.exists(f'{d}/{k}.glb')}
open(alvo, 'w', encoding='utf8', newline='\n').write('{\n' + ',\n'.join(f'"{k}": {json.dumps(v)}' for k, v in tudo.items()) + '\n}\n')
P
rm -rf "$T"
