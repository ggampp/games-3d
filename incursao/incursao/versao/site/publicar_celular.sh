#!/usr/bin/env bash
# Põe o APK do jogo inteiro em https://ENDERECO/celular/, com a senha do dono (a do painel):  versao/site/publicar_celular.sh <Incursao-0.0.0.apk>
# Não mexe na página dos amigos. Precisa de versao/site/local.env, como o publicar.sh.
set -euo pipefail
APK=$(realpath "${1:?uso: publicar_celular.sh <Incursao-0.0.0.apk>}")
cd "$(dirname "$0")"; . ./local.env
BASE=/data/projects/incursao; NOME=$(basename "$APK"); SHA=$(sha256sum "$APK" | cut -d' ' -f1)
VERSAO=$(sed -E 's/^Incursao-([0-9.]+)\.apk$/\1/' <<< "$NOME")
[ "$VERSAO" != "$NOME" ] || { echo "o arquivo tem de se chamar Incursao-0.0.0.apk (o de teste não vai para o ar)"; exit 1; }
MB=$(( ($(stat -c %s "$APK") + 500000) / 1000000 ))
rm -rf previa-celular; mkdir previa-celular; cp pagina/capa.webp pagina/emblema.svg previa-celular/
sed "s/@ARQUIVO@/$NOME/; s/@VERSAO@/$VERSAO/; s/@TAMANHO@/$MB/; s/@SHA@/$SHA/; s#@DATA@#$(date -r "$APK" '+%d/%m/%Y, %Hh%M')#" celular/index.html > previa-celular/index.html
ssh "$VPS" "test -s $BASE/acesso/porta.conf && test -s $BASE/acesso/painel && rm -rf $BASE/novo-celular && mkdir -p $BASE/novo-celular/conf" || { echo "Falta a senha do painel no servidor. Nada foi enviado."; exit 1; }
tar -c -C previa-celular . | ssh "$VPS" "tar -x --no-same-owner -C $BASE/novo-celular"
ssh "$VPS" "cat > $BASE/novo-celular/$NOME" < "$APK"
[ "$(ssh "$VPS" "sha256sum $BASE/novo-celular/$NOME" | cut -d' ' -f1)" = "$SHA" ] || { echo "O arquivo chegou diferente. Nada mudou no ar."; exit 1; }
# primeiro a configuração, que põe a senha; só depois o arquivo aparece
tr -d '\r' < conf/default.conf | ssh "$VPS" "cat > $BASE/novo-celular/conf/default.conf"
ssh "$VPS" "set -e; cd $BASE; docker run --rm --network none -v $BASE/novo-celular/conf:/etc/nginx/conf.d:ro -v $BASE/acesso:/etc/nginx/acesso:ro nginxinc/nginx-unprivileged:1.27-alpine nginx -t
  if ! cmp -s novo-celular/conf/default.conf conf/default.conf; then mkdir -p antes; cp -a conf/default.conf antes/default.conf.celular; cat novo-celular/conf/default.conf > conf/default.conf
    docker exec incursao nginx -t && docker exec incursao nginx -s reload || { cat antes/default.conf.celular > conf/default.conf; exit 1; }; fi
  rm -rf novo-celular/conf; chmod -R a+rX novo-celular; rm -rf site/celular-antigo; [ -d site/celular ] && mv site/celular site/celular-antigo; mv novo-celular site/celular; rm -rf site/celular-antigo" || { echo "A configuração nova não passou. A página dos amigos não mudou."; exit 1; }
echo "No ar: https://$ENDERECO/celular/ ($VERSAO, $MB MB)"
