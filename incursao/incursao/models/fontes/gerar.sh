#!/usr/bin/env bash
# Gera models/<nome>.glb a partir de comum.sculta + <nome>.sculta. Uso: ./gerar.sh [nome...]
# Os fuzis das fichas, marcados com "usa comum_fuzis", levam também comum_fuzis.sculta.
# SCULTA pode apontar para outra instalação; o padrão baixa a versão usada no projeto.
cd "$(dirname "$0")" || exit 1
SCULTA=${SCULTA:-npx -y sculta-3d@0.5.0}
[ $# -eq 0 ] && set -- $(ls *.sculta | sed 's/\.sculta$//' | grep -v '^comum')
for n in "$@"; do
	t=$(mktemp -d) # o fuzil não usa comum.sculta, mas a repetição não atrapalha
	extra=; head -1 "$n.sculta" | grep -q "usa comum_fuzis" && extra=comum_fuzis.sculta
	cat comum.sculta $extra "$n.sculta" > "$t/$n.sculta"
	(cd "$t" && $SCULTA eval --scene --out "$n.glb" "$n.sculta" | head -1) && cp "$t/$n.glb" ..
	rm -rf "$t"
done
