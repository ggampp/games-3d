#!/usr/bin/env bash
# Quem pode jogar no site.   acesso.sh lista   |   acesso.sh poe NOME   |   acesso.sh tira NOME
# "poe" cria a pessoa ou troca a senha dela. A senha é digitada aqui, não aparece e só o resumo dela vai para o servidor.
set -euo pipefail
cd "$(dirname "$0")"
. ./local.env
A=/data/projects/ate-o-limite/acesso/usuarios
N=$(tr 'A-Z' 'a-z' <<< "${2:-}")
[ "${1:-}" = lista ] || [[ "$N" =~ ^[a-z0-9][a-z0-9._-]{1,39}$ ]] || { sed -n 2,3p "$0"; echo "nome: de 2 a 40 letras sem acento, números, ponto ou traço"; exit 1; }
troca() { ssh "$VPS" "umask 077; { grep -v '^$N:' $A || true; cat; } > $A.novo && chown 10001:10001 $A.novo && mv $A.novo $A"; }
case "${1:-}" in
  lista) ssh "$VPS" "cut -d: -f1 $A" ;;
  poe)
    read -rsp "Senha para $N (8 ou mais): " S; echo; read -rsp "De novo: " S2; echo
    [ "$S" = "$S2" ] || { echo "As duas senhas são diferentes."; exit 1; }
    L=$(printf %s "$S" | python servidor/porteiro.py linha "$N"); printf '%s\n' "$L" | tr -d '\r' | troca; echo "$N já pode entrar em https://$ENDERECO" ;;
  tira) troca < /dev/null; echo "$N não entra mais" ;;
esac
