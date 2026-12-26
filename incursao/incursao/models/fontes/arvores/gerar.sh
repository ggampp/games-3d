#!/usr/bin/env bash
# Converte as árvores de ../../../../originais/arvores. Uso: GODOT=caminho gerar.sh pasta_de_trabalho [nome ...]
# nome|arquivo|matiz mínima da folha (0 = folha vermelha)|quanto cortar do pé|até onde preencher o tronco
cd "$(dirname "$0")/../../.." || exit 1
T="$1"; shift; mkdir -p "$T" art/arvores
LISTA="antigo|Meshy_AI_Ancient_Oak_20260830_texture|60|0|1.6
pinheiro|Meshy_AI_pine_tree_3d_20260822_image-to-3d-texture|60|0
realista|Meshy_AI_realistic_tree_3d_20260905_image-to-3d-texture|60|0|0.8
canforeira|Meshy_AI_camphor_tree_20261115_image-to-3d-texture|62|0.03
carvalho|Meshy_AI_fellable_oak_tree_3d_20261117_image-to-3d-texture|58|0
vermelha|Meshy_AI_Realistic_Cherry_Maple_Tree_Model_20261121_image-to-3d-texture|0|0
frondosa|Meshy_AI_Realistic_Tree_Model_20261128_image-to-3d-texture|60|0
sentinela|Meshy_AI_Verdant_Sentinel_20261128_texture|62|0"
uma() {
	python models/fontes/arvores/arvore.py volume "../originais/arvores/$2.glb" "$T" "$1" "$3" "$4" "${5:-1.15}" &&
	"$GODOT" --headless --path . -s res://models/fontes/arvores/reduzir_tronco.gd -- "$T/$1.vol" "$T/$1.red" 3600 700 2>&1 | grep -E -- "->|ERROR" &&
	python models/fontes/arvores/arvore.py montar "$T" "$1" models art/arvores
}
while IFS='|' read -r n f h p t; do
	[ $# -eq 0 ] || [[ " $* " == *" $n "* ]] || continue
	uma "$n" "$f" "$h" "$p" "$t" 2>&1 &
	while [ "$(jobs -rp | wc -l)" -ge 4 ]; do sleep 0.3; done
done <<< "$LISTA"
wait
