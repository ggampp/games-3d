#!/usr/bin/env bash
# Põe um ZIP do jogo na página de download da VPS:  versao/site/publicar.sh <windows.zip> [mac.zip]
# Com --previa antes do arquivo, só monta a página em versao/site/previa, sem enviar nada.
# Precisa de versao/site/local.env (fora do Git), com VPS=usuário@servidor e ENDERECO=nome.do.site
# As senhas ficam só no servidor, em acesso/ (usuarios: os amigos; painel: o dono); sem elas, nada é enviado.
# Cadastros, partidas e mensagens ficam em dados/, no servidor, com cópia diária em dados/copias; publicar não mexe neles.
set -euo pipefail
PREVIA=; [ "${1:-}" = --previa ] && { PREVIA=1; shift; }
ZIP=$(realpath "${1:?uso: publicar.sh [--previa] <windows.zip> [mac.zip]}")
MAC=; [ -n "${2:-}" ] && MAC=$(realpath "$2")
cd "$(dirname "$0")"
BASE=/data/projects/incursao
NOME=$(basename "$ZIP")
VERSAO=$(sed -E 's/.*-([0-9]+\.[0-9]+\.[0-9]+)-windows\.zip/\1/' <<< "$NOME")
SHA=$(sha256sum "$ZIP" | cut -d' ' -f1)
MB=$(( ($(stat -c %s "$ZIP") + 500000) / 1000000 ))
rm -rf previa; cp -r pagina previa
sed -i "s/@ARQUIVO@/$NOME/; s/@VERSAO@/$VERSAO/; s/@TAMANHO@/$MB/; s/@SHA@/$SHA/" previa/index.html
if [ -n "$MAC" ]; then
  NOME_MAC=$(basename "$MAC"); SHA_MAC=$(sha256sum "$MAC" | cut -d' ' -f1); MB_MAC=$(( ($(stat -c %s "$MAC") + 500000) / 1000000 ))
  VERSAO_MAC=$(sed -E 's/.*-([0-9]+\.[0-9]+\.[0-9]+)-mac\.zip/\1/' <<< "$NOME_MAC")
  sed -i "s/@ARQUIVO_MAC@/$NOME_MAC/; s/@VERSAO_MAC@/$VERSAO_MAC/; s/@TAMANHO_MAC@/$MB_MAC/; s/@SHA_MAC@/$SHA_MAC/; s/<!--\/*MAC-->//g" previa/index.html
else # sem versão de Mac, a página não fala dela
  python -c "import re,sys; p='previa/index.html'; s=open(p,encoding='utf8').read(); open(p,'w',encoding='utf8',newline='\n').write(re.sub(r'<!--MAC-->.*?<!--/MAC-->', '', s, flags=re.S))"
fi
[ -n "$PREVIA" ] && { echo "página em $PWD/previa"; exit 0; }

. ./local.env
V="$VERSAO-$(date +%Y%m%d%H%M%S)"
ssh "$VPS" "test -s $BASE/acesso/porta.conf && test -s $BASE/acesso/usuarios && test -s $BASE/acesso/painel" || { echo "Falta senha em $BASE/acesso no servidor (porta.conf, usuarios, painel). Nada foi enviado, para o site não abrir sem senha."; exit 1; }
ssh "$VPS" "mkdir -p $BASE/site/$V && install -d -o 10001 -g 10001 -m 700 $BASE/dados && rm -rf $BASE/novo && mkdir $BASE/novo"
tar -cz docker-compose.yml conf servidor/app.py | ssh "$VPS" "tar -xz --no-same-owner -C $BASE/novo && echo 'ENDERECO=$ENDERECO' > $BASE/novo/.env && chmod -R a+rX $BASE/novo"
# a configuração nova é testada à parte, antes de mexer na que está no ar
ssh "$VPS" "cd $BASE/novo && docker compose config -q \
  && docker run --rm --network none -v $BASE/novo/conf:/etc/nginx/conf.d:ro -v $BASE/acesso:/etc/nginx/acesso:ro nginxinc/nginx-unprivileged:1.27-alpine nginx -t \
  && docker run --rm --network none -v $BASE/novo/servidor:/app:ro python:3.13-alpine python -c 'import ast; ast.parse(open(\"/app/app.py\").read())'" \
  || { echo "A configuração nova não passou no teste. O site no ar não mudou."; exit 1; }
tar -c -C previa . | ssh "$VPS" "tar -x --no-same-owner -C $BASE/site/$V"
ssh "$VPS" "cat > $BASE/site/$V/$NOME" < "$ZIP"
[ "$(ssh "$VPS" "sha256sum $BASE/site/$V/$NOME" | cut -d' ' -f1)" = "$SHA" ] || { echo "O arquivo chegou diferente. A versão no ar não mudou."; exit 1; }
if [ -n "$MAC" ]; then
  ssh "$VPS" "cat > $BASE/site/$V/$NOME_MAC" < "$MAC"
  [ "$(ssh "$VPS" "sha256sum $BASE/site/$V/$NOME_MAC" | cut -d' ' -f1)" = "$SHA_MAC" ] || { echo "O arquivo de Mac chegou diferente. A versão no ar não mudou."; exit 1; }
fi
# troca o atalho de uma vez e guarda as duas versões mais novas
ssh "$VPS" "chmod -R a+rX $BASE/site && cd $BASE && rm -rf antes && mkdir antes && cp -a docker-compose.yml conf .env antes/ 2>/dev/null; [ -d servidor ] && cp -a servidor antes/; cp -a novo/. ./ && rm -rf novo && cd $BASE/site && ln -sfn $V novo && mv -T novo atual && ls -1d [0-9]*/ | sort -V | head -n -2 | xargs -r rm -rf --
  cd $BASE && docker compose up -d && docker compose restart registro && sleep 3 && docker exec incursao-registro wget -qO- http://127.0.0.1:8000/saude && docker exec incursao nginx -t && docker exec incursao nginx -s reload"
echo "No ar: https://$ENDERECO ($V)"
