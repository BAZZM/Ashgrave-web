#!/bin/bash
# oni/build.sh WHO OUTDIR : build one character's parts (oni/WHO.py) into modular/oni/*.glb as plain meshes, and a posed
# copy for pictures into OUTDIR/qc. BLENDER: path to blender 5.x.
D=$(cd "$(dirname "$0")/.." && pwd -W 2>/dev/null || pwd); A=$D/../..
: "${BLENDER:=$A/../../../blender/blender-5.2.5-windows-x64/blender.exe}"
mkdir -p "$2"; O=$(cd "$2" && pwd -W 2>/dev/null || pwd)
SG_PLAIN=$D/../oni MOD_SETS=civ,face_hair,guardian5 MOD_EXTRA=oni/kit.py,oni/$1.py "$BLENDER" -b --factory-startup -P $D/make_modular.py -- \
  $A/basebody/base_slim.glb $A/heirclothes/tools/make_heir_clothes.py $O/out $O/qc > $O/build_$1.log 2>&1
grep -E "Error|File .*line|\] plain|done" $O/build_$1.log | tail -30
