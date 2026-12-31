#!/usr/bin/env bash
# Sobe o site inteiro no Docker desta máquina, em http://localhost:5195, com uma pessoa de teste. testa.sh desce  desliga tudo.
set -euo pipefail
cd "$(dirname "$0")"
export MSYS_NO_PATHCONV=1
C="docker compose -p limite-teste -f docker-compose.yml -f teste/ajuste.yml"
if [ "${1:-}" = desce ]; then ENDERECO=localhost $C down; docker network rm limite-teste-edge > /dev/null 2>&1 || true; exit 0; fi
[ -d teste/site/atual ] && [ -d teste/sala ] || bash monta.sh
mkdir -p teste/acesso
printf 'teste-local-1234' | python servidor/porteiro.py linha teste > teste/acesso/usuarios
[ -s teste/acesso/chave ] || python -c "import secrets,pathlib; pathlib.Path('teste/acesso/chave').write_bytes(secrets.token_bytes(32))"
cat > teste/ajuste.yml <<'Y'
services:
  ate-o-limite:
    ports: ["127.0.0.1:5195:8080"]
    volumes: ["./teste/site:/srv/site:ro"]
  porteiro:
    volumes: ["./teste/acesso:/acesso:ro"]
  sala:
    volumes: ["./teste/sala:/app:ro"]
networks:
  edge:
    name: limite-teste-edge
    external: true
Y
docker network create limite-teste-edge > /dev/null 2>&1 || true
ENDERECO=localhost SEM_HTTPS=1 $C up -d --force-recreate
