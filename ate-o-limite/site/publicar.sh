#!/usr/bin/env bash
# Compila e põe o jogo no ar na VPS:  site/publicar.sh
# Precisa de site/local.env (fora do Git), com VPS=usuário@servidor e ENDERECO=nome.do.site
# Usuários e a chave das sessões ficam só no servidor, em acesso/; publicar não mexe nos usuários. Ver acesso.sh.
set -euo pipefail
cd "$(dirname "$0")"
. ./local.env
BASE=/data/projects/ate-o-limite
bash monta.sh
V=$(date +%Y%m%d%H%M%S)
ssh "$VPS" "mkdir -p $BASE/site/$V $BASE/acesso && rm -rf $BASE/novo && mkdir $BASE/novo && cd $BASE/acesso && touch usuarios && { [ -s chave ] || head -c 32 /dev/urandom > chave; } && chown -R 10001:10001 . && chmod 700 . && chmod 600 usuarios chave"
tar -cz docker-compose.yml conf servidor/porteiro.py -C teste sala | ssh "$VPS" "tar -xz --no-same-owner -C $BASE/novo && echo 'ENDERECO=$ENDERECO' > $BASE/novo/.env && chmod -R a+rX $BASE/novo"
# a configuração nova é testada à parte, antes de mexer na que está no ar
ssh "$VPS" "cd $BASE/novo && docker compose config -q \
  && docker run --rm --network none -v $BASE/novo/conf:/etc/nginx/conf.d:ro nginxinc/nginx-unprivileged:1.27-alpine nginx -t \
  && docker run --rm --network none -v $BASE/novo/servidor:/app:ro python:3.13-alpine python -c 'import ast; ast.parse(open(\"/app/porteiro.py\").read())' \
  && docker run --rm --network none -v $BASE/novo/sala:/app:ro node:22-alpine node -e 'import(\"/app/sala.mjs\").then((m) => process.exit(typeof m.abre === \"function\" ? 0 : 1))'" \
  || { echo "A configuração nova não passou no teste. O site no ar não mudou."; exit 1; }
tar -cz -C teste/site/atual . | ssh "$VPS" "tar -xz --no-same-owner -C $BASE/site/$V && chmod -R a+rX $BASE/site"
soma='find . -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum | sed "s/ \*/  /" | sha256sum | cut -d" " -f1'
[ "$(cd teste/site/atual && eval "$soma")" = "$(ssh "$VPS" "cd $BASE/site/$V && $soma")" ] || { echo "Os arquivos chegaram diferentes. O site no ar não mudou."; exit 1; }
# troca o atalho de uma vez e guarda as duas versões mais novas
# A sala só reinicia se o programa dela mudou: reiniciar derruba quem está jogando, e cada um volta sozinho.
ssh "$VPS" "cd $BASE && { diff -rq novo/sala sala > /dev/null 2>&1 || touch sala_mudou; } && rm -rf sala && cp -a novo/. ./ && rm -rf novo && cd site && ln -sfn $V novo && mv -T novo atual && ls -1d [0-9]*/ | sort | head -n -2 | xargs -r rm -rf -- \
  && cd $BASE && docker compose up -d && docker compose restart porteiro && { [ ! -e sala_mudou ] || { docker compose up -d --force-recreate sala && rm sala_mudou; }; } && sleep 3 && docker exec ate-o-limite nginx -t && docker exec ate-o-limite nginx -s reload && docker exec ate-o-limite wget -qO- http://ate-o-limite-porteiro:8000/saude http://ate-o-limite-sala:8001/saude"
echo "No ar: https://$ENDERECO ($V)"
