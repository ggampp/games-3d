#!/bin/sh
# sh roda.sh id [id...]            monta e confere     |     sh roda.sh foto pasta vista [vista...]     fotografa
D="$(cd "$(dirname "$0")" && (pwd -W 2>/dev/null || pwd))"; B="${BLENDER_EXE:-C:/Program Files/Blender Foundation/Blender 5.3/blender.exe}"
if [ "$1" = foto ]; then shift; S=foto; else S=constroi; fi
"$B" -b --factory-startup -P "$D/$S.py" -- "$@" 2>&1 | grep "@@\|Error\|File \"\|^    " | grep -v "addons_core\|bpy/ops"
