#!/usr/bin/env bash
# Monta em site/teste/site/atual o que vai para o ar: o jogo compilado, com cópias comprimidas, e a tela de login.
set -euo pipefail
cd "$(dirname "$0")/.."
npm run build > /dev/null
D=site/teste/site/atual; rm -rf "$D"; mkdir -p "$D"
cp -r dist "$D/jogo"; cp -r site/entrada "$D/entrada"
find "$D" -type f \( -name '*.js' -o -name '*.css' -o -name '*.html' -o -name '*.json' \) -size +1k -exec gzip -9 -n -k {} \;
du -sh "$D" | cut -f1
