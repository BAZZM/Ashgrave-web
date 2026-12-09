#!/bin/bash
B=blender/blender-5.2.5-windows-x64/blender.exe
SKW=kaykit_skel/addons/kaykit_character_pack_skeletons/Characters/gltf/Skeleton_Warrior.glb
R=out/basebody/base_slim.glb; Q=out/basebody/qc
ALL=Idle,Idle_Combat,Walking_A,Running_A,1H_Melee_Attack_Slice_Horizontal,1H_Melee_Attack_Chop,1H_Melee_Attack_Stab,Blocking,Block_Hit,Hit_A,Hit_B,PickUp,Death_A,Dodge_Left,Dodge_Right,Dodge_Forward,Dodge_Backward,Taunt,Cheer,Jump_Start,Jump_Idle,Jump_Land,1H_Melee_Attack_Jump_Chop,2H_Ranged_Aiming,2H_Ranged_Shoot,Throw,Spellcast_Shoot,Spellcast_Raise
SIX=Walking_A,Running_A,1H_Melee_Attack_Slice_Horizontal,1H_Melee_Attack_Chop,Blocking,Dodge_Left
$B -b --factory-startup -P render_clips.py -- $R out/basebody/anims_slim.glb $Q/slim_all $ALL --frames 5 --clay --anim-units --outline 0.006 > $Q/slim_all.log 2>&1 &
$B -b --factory-startup -P render_clips.py -- $R out/basebody/anims_slim.glb $Q/slim6 $SIX --frames 6 --all --clay --anim-units --outline 0.006 > $Q/slim6.log 2>&1 &
$B -b --factory-startup -P render_clips.py -- $R out/pilot2/anims_mj.glb $Q/mj6 $SIX --frames 6 --all --clay --outline 0.006 > $Q/mj6.log 2>&1 &
$B -b --factory-startup -P render_clips.py -- $R $SKW $Q/kk6 $SIX --frames 6 --all --clay --outline 0.006 > $Q/kk6.log 2>&1 &
wait
for y in 0 45 90 135 180 225 270 315; do $B -b --factory-startup -P render_clips.py -- $R out/basebody/anims_slim.glb $Q/turn_$y Idle --frames 1 --yaw $y --clay --anim-units --outline 0.006 > /dev/null 2>&1 & done; wait
grep -h "render_clips\]\|Trace\|Error" $Q/*.log | grep -v "frames" ; grep -c "render_clips\]" $Q/*.log
