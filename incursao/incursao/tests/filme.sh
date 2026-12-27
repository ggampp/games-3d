#!/bin/bash
# Grava as cenas do marco (Amazônia) de um commit, em 1080p a 60 quadros, com o som do jogo.
# uso: bash tests/filme.sh <commit> <pasta de saída> [quantas ao mesmo tempo, padrão 3]
# Trabalha em uma cópia, sem tocar nos arquivos do projeto. Leva cerca de meia hora na UHD 770.
# Depois, escolha os trechos em cortes.py e rode: python tests/filme_monta.py <pasta> <cortes.py> <video.mp4>
set -e
rev=${1:?commit}; out=$(realpath -m "${2:?pasta}"); many=${3:-3}
here=$(cd "$(dirname "$0")/.." && pwd); top=$(git -C "$here" rev-parse --show-toplevel)
sub=$(git -C "$here" rev-parse --show-prefix); sub=${sub%/}
G=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_*/Godot_v4*_console.exe | head -1)}
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
mkdir -p "$out"
git -C "$top" archive "$rev" "$sub" | tar -x -C "$tmp"
game="$tmp/$sub"
[ -d "$here/.godot" ] && cp -r "$here/.godot" "$game/" # poupa a importação
cp "$here"/tests/filme.{gd,tscn} "$game/tests/" # commits antigos não a têm
sed -i 's/^window\/size\/viewport_height=900/&\nwindow\/size\/window_width_override=1920\nwindow\/size\/window_height_override=1080/' "$game/project.godot"
# o filme é gravado mais devagar que o relógio de parede: balanços e céu passam a contar quadros
sed -i 's/Time\.get_ticks_msec()/int(Engine.get_process_frames() * 1000.0 \/ 60.0)/g' "$game"/scripts/{bicho,enemy,guard,heli,hud,operative,stage,world}.gd
"$G" --headless --path "$game" --import > "$out/importa.log" 2>&1 || true
take() {
	n=$1; shift
	"$G" --audio-driver Dummy --write-movie "$(cygpath -m "$out")/$n.avi" --fixed-fps 60 --path "$game" res://tests/filme.tscn -- "$@" > "$out/$n.log" 2>&1
	echo "$n pronta em $((SECONDS / 60)) min"
}
export -f take; export G out game
xargs -P"$many" -L1 bash -c 'take "$@"' _ <<'CENAS'
f1 missao fase=1 ar mapa secs=240 semente=1
f7 missao fase=7 de=3 secs=62 quem=pesado
f3 missao fase=3 de=2 secs=52 quem=batedora
f4 missao fase=4 de=2 secs=48
f8 missao fase=8 de=3 secs=45
f2 missao fase=2 dirige secs=26
f9 missao fase=9 dirige secs=24
f5 missao fase=5 de=2 secs=30 quem=pesado
f6 missao fase=6 secs=42 quem=batedora
base base
CENAS
