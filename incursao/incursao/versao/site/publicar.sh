#!/usr/bin/env bash
# Põe um ZIP do jogo na página de download da VPS:  versao/site/publicar.sh <arquivo.zip>
# Com --previa antes do arquivo, só monta a página em versao/site/previa, sem enviar nada.
# Precisa de versao/site/local.env (fora do Git), com VPS=usuário@servidor e ENDERECO=nome.do.site
# A senha fica só no servidor, em acesso/; sem ela, o site não é ligado.
set -euo pipefail
PREVIA=; [ "${1:-}" = --previa ] && { PREVIA=1; shift; }
ZIP=$(realpath "${1:?uso: publicar.sh [--previa] <arquivo.zip>}")
cd "$(dirname "$0")"
BASE=/data/projects/incursao
NOME=$(basename "$ZIP")
VERSAO=$(sed -E 's/.*-([0-9]+\.[0-9]+\.[0-9]+)-windows\.zip/\1/' <<< "$NOME")
SHA=$(sha256sum "$ZIP" | cut -d' ' -f1)
MB=$(( ($(stat -c %s "$ZIP") + 500000) / 1000000 ))
rm -rf previa; cp -r pagina previa
sed -i "s/@ARQUIVO@/$NOME/; s/@VERSAO@/$VERSAO/; s/@TAMANHO@/$MB/; s/@SHA@/$SHA/" previa/index.html
[ -n "$PREVIA" ] && { echo "página em $PWD/previa"; exit 0; }

. ./local.env
V="$VERSAO-$(date +%Y%m%d%H%M%S)"
ssh "$VPS" "test -s $BASE/acesso/porta.conf" || { echo "Falta $BASE/acesso/porta.conf no servidor. Nada foi enviado, para o site não abrir sem senha."; exit 1; }
tar -cz docker-compose.yml conf | ssh "$VPS" "mkdir -p $BASE/site/$V && tar -xz --no-same-owner -C $BASE && echo 'ENDERECO=$ENDERECO' > $BASE/.env"
tar -c -C previa . | ssh "$VPS" "tar -x --no-same-owner -C $BASE/site/$V"
ssh "$VPS" "cat > $BASE/site/$V/$NOME" < "$ZIP"
[ "$(ssh "$VPS" "sha256sum $BASE/site/$V/$NOME" | cut -d' ' -f1)" = "$SHA" ] || { echo "O arquivo chegou diferente. A versão no ar não mudou."; exit 1; }
# troca o atalho de uma vez e guarda as duas versões mais novas
ssh "$VPS" "chmod -R a+rX $BASE/site $BASE/conf && cd $BASE/site && ln -sfn $V novo && mv -T novo atual && ls -1d [0-9]*/ | sort -V | head -n -2 | xargs -r rm -rf --
  cd $BASE && docker compose up -d && sleep 2 && docker exec incursao nginx -t && docker exec incursao nginx -s reload"
echo "No ar: https://$ENDERECO ($V)"
