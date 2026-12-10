import bpy, sys, json, numpy as np
a = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=a[0], bone_heuristic="BLENDER"); fps = sc.render.fps / sc.render.fps_base
K = next(o for o in sc.objects if o.type == "ARMATURE"); acts = {x.name.split("|")[-1].split(".")[0]: x for x in bpy.data.actions}
for clip in a[1].split(","):
    act = acts[clip]; K.animation_data.action = act
    if getattr(act, "slots", None): K.animation_data.action_slot = act.slots[0]
    f0, f1 = act.frame_range; L = (f1 - f0) / fps; n = int(round(L * 30))
    B, Hp = [], []
    for i in range(n + 1):
        f = f0 + i / 30 * fps; sc.frame_set(int(f), subframe=f - int(f))
        B.append([list(K.matrix_world @ K.pose.bones[f"toes.{s}"].head) for s in "lr"]); Hp.append(list(K.matrix_world @ K.pose.bones["hips"].head))
    B, Hp = np.array(B), np.array(Hp)
    v, sweep = [], []
    for si in (0, 1):
        z = B[:n, si, 2]; st = (z <= B[:n, :, 2].min(1) + 1e-9) & (z < z.min() + 0.02)
        idx = [i for i in range(n) if st[i] and st[(i + 1) % n]]
        v += [float(np.linalg.norm((B[i + 1, si, :2] - B[i, si, :2]))) * 30 * np.sign(B[i + 1, si, 1] - B[i, si, 1]) for i in idx]
        if idx: sweep.append(float(B[max(idx) + 1, si, 1] - B[min(idx), si, 1]) if max(idx) - min(idx) < n / 2 else None)
    hv = (Hp[n, 1] - Hp[0, 1]) / L; hy = Hp[:, 1].max() - Hp[:, 1].min()
    med = float(np.median(v))
    print("[m2]", json.dumps(dict(clip=clip, cycle_s=round(L, 4), stance_frames=len(v), stance_ball_speed_med=round(med, 2),
          hips_fwd_speed=round(float(-hv), 3), hips_y_wobble=round(float(hy), 3), stride_per_cycle_m=round(med * L, 2),
          stance_sweep_m=[round(x, 2) if x else x for x in sweep])))
