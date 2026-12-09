#!/bin/bash
# old rig + KayKit clips vs new rig + anims_mj, every frame, for 7 clips, both figures
B=blender/blender-5.2.5-windows-x64/blender.exe
SKW=kaykit_skel/addons/kaykit_character_pack_skeletons/Characters/gltf/Skeleton_Warrior.glb
CL=Walking_A,Running_A,1H_Melee_Attack_Slice_Horizontal,1H_Melee_Attack_Chop,Blocking,Dodge_Left,Hit_A
Q=out/pilot2/qc
$B -b --factory-startup -P render_clips.py -- out/batch3/rig/char_heir.glb $SKW $Q/heir_old $CL --frames 6 --all --outline 0.01 > $Q/heir_old.log 2>&1 &
$B -b --factory-startup -P render_clips.py -- out/pilot2/rig/char_heir_apose_s1_rig_unirig.glb out/pilot2/anims_mj.glb $Q/heir_new $CL --frames 6 --all --outline 0.01 > $Q/heir_new.log 2>&1 &
wait
$B -b --factory-startup -P render_clips.py -- out/batch4/rig/foe_bandit_apose_s1_rig.glb $SKW $Q/bandit_old $CL --frames 6 --all --outline 0.01 > $Q/bandit_old.log 2>&1 &
$B -b --factory-startup -P render_clips.py -- out/pilot2/rig/foe_bandit_apose_s1_rig_unirig.glb out/pilot2/anims_mj.glb $Q/bandit_new $CL --frames 6 --all --outline 0.01 > $Q/bandit_new.log 2>&1 &
wait
grep -h "render_clips\]\|Error\|Trace" $Q/*.log
