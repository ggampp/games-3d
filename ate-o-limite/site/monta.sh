#!/usr/bin/env bash
# Monta em site/teste/site/atual o que vai para o ar: o jogo compilado, com cópias comprimidas, e a tela de login.
set -euo pipefail
cd "$(dirname "$0")/.."
npm run build > /dev/null
D=site/teste/site/atual; rm -rf "$D"; mkdir -p "$D"
cp -r dist "$D/jogo"; cp -r site/entrada "$D/entrada"
find "$D" -type f \( -name '*.js' -o -name '*.css' -o -name '*.html' -o -name '*.json' \) -size +1k -exec gzip -9 -n -k {} \;
# O programa da sala e o único pacote dele, sem nada além do que roda.
A=site/teste/sala; rm -rf "$A"; mkdir -p "$A/node_modules/ws"; cp site/servidor/sala.mjs "$A/"; cp -r node_modules/ws/{lib,index.js,wrapper.mjs,package.json,LICENSE} "$A/node_modules/ws/"
du -sh "$D" | cut -f1
