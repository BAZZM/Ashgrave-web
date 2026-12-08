#!/bin/bash
# Post-processing for an A-pose figure batch: cel clean -> rig (KayKit, A-pose arm search, calm cloth) -> pose sheets at a
# 40 deg arm correction -> web vs cel render. Resumable (skips finished outputs); logs failures and goes on.
#   bash post.sh out/batchN
cd "$(dirname "$0")"
B=blender/blender-5.2.5-windows-x64/blender.exe
O=$1
mkdir -p $O/cel $O/rig $O/render
for meta in $O/meta/*.json; do
  id=$(basename $meta .json)
  [ -f $O/hi/$id.glb ] || { echo "SKIP $id: no hi glb"; continue; }
  t0=$(date +%s)
  if [ ! -f $O/cel/${id}_cel.glb ]; then
    "$B" -b --factory-startup -P cel_clean.py -- $O/hi/$id.glb $O/cel/${id}_clean.glb $O/cel/${id}_cel.glb --tris 8000 --smooth --figure > $O/cel/$id.log 2>&1 || echo "FAIL cel $id"
    # drop a ground-shadow sheet if TRELLIS built one (no change otherwise)
    cp $O/cel/${id}_cel.glb $O/cel/${id}_cel_untrimmed.glb
    "$B" -b --factory-startup -P trim_mesh.py -- $O/cel/${id}_cel_untrimmed.glb $O/cel/${id}_cel.glb --ground >> $O/cel/$id.log 2>&1 || echo "FAIL trim $id"
  fi
  if [ -f $O/cel/${id}_cel.glb ] && [ ! -f $O/rig/${id}_rig.glb ]; then
    "$B" -b --factory-startup -P rig_fit.py -- $O/cel/${id}_cel.glb $O/rig/${id}_rig.glb --no-weapon --arm-centreline --calm-cloth > $O/rig/$id.fit.log 2>&1 || echo "FAIL rig $id"
  fi
  if [ -f $O/rig/${id}_rig.glb ] && [ ! -f $O/rig/${id}_poses_arm40.png ]; then
    ARM_DEG=40 POSE_SET=v3 "$B" -b --factory-startup -P rig_poses.py -- $O/rig/${id}_rig.glb $O/rig/${id}_poses_arm40.png > $O/rig/$id.poses.log 2>&1 || echo "FAIL poses $id"
  fi
  if [ -f $O/cel/${id}_cel.glb ] && [ ! -f $O/render/${id}.png ]; then
    "$B" -b --factory-startup -P render_glb.py -- $O/render/${id}.png $O/web/$id.glb $O/cel/${id}_cel.glb > /dev/null 2>&1 || echo "FAIL render $id"
  fi
  echo "$id post $(( $(date +%s) - t0 ))s"
done
