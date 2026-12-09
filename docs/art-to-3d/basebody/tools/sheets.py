from PIL import Image, ImageDraw
import glob, os
Q = "out/basebody/qc"
ALL = "Idle,Idle_Combat,Walking_A,Running_A,1H_Melee_Attack_Slice_Horizontal,1H_Melee_Attack_Chop,1H_Melee_Attack_Stab,Blocking,Block_Hit,Hit_A,Hit_B,PickUp,Death_A,Dodge_Left,Dodge_Right,Dodge_Forward,Dodge_Backward,Taunt,Cheer,Jump_Start,Jump_Idle,Jump_Land,1H_Melee_Attack_Jump_Chop,2H_Ranged_Aiming,2H_Ranged_Shoot,Throw,Spellcast_Shoot,Spellcast_Raise".split(",")
SIX = ALL[2:6] + ["Blocking", "Dodge_Left"]
LAB = {"slim6": "anims_slim (library clips fitted to this body)", "mj6": "anims_mj (library clips fitted to KayKit)", "kk6": "KayKit's own clips"}
def strip(p, label, f=2):
    im = Image.open(p).convert("RGB"); ImageDraw.Draw(im).text((8, 8), label, fill=(255, 255, 255))
    return im.resize((im.width // f, im.height // f))
def stack(rows, out):
    o = Image.new("RGB", (max(r.width for r in rows), sum(r.height for r in rows))); y = 0
    for r in rows: o.paste(r, (0, y)); y += r.height
    o.save(out, quality=85)
stack([strip(f"{Q}/slim_all/{c}_strip.png", c) for c in ALL[:14]], f"{Q}/all28_sheet_1.jpg")
stack([strip(f"{Q}/slim_all/{c}_strip.png", c) for c in ALL[14:]], f"{Q}/all28_sheet_2.jpg")
stack([strip(f"{Q}/{d}/{c}_strip.png", f"{c}  {LAB[d]}") for c in SIX for d in ("slim6", "mj6", "kk6")], f"{Q}/six_clips_three_sets.jpg")
t = [Image.open(f"{Q}/turn_{y}/Idle_strip.png").convert("RGB") for y in range(0, 360, 45)]
o = Image.new("RGB", (sum(i.width for i in t), t[0].height)); x = 0
for i in t: o.paste(i, (x, 0)); x += i.width
o.resize((o.width // 2, o.height // 2)).save(f"{Q}/turntable.jpg", quality=88)
fr = []
for c in ("Walking_A", "Running_A", "1H_Melee_Attack_Slice_Horizontal", "1H_Melee_Attack_Chop", "Blocking", "Dodge_Left"):
    seqs = [sorted(glob.glob(f"{Q}/{d}/{c}/f*.png")) for d in ("kk6", "slim6")]
    n = min(len(s) for s in seqs)
    for r in range(2):
        for i in range(n):
            ims = [Image.open(s[i]).convert("RGB") for s in seqs]
            f = Image.new("RGB", (ims[0].width * 2, ims[0].height))
            for k, im in enumerate(ims): f.paste(im, (k * im.width, 0))
            d = ImageDraw.Draw(f); d.text((8, 8), "KayKit clip  " + c, fill=(255, 255, 255)); d.text((ims[0].width + 8, 8), "NEW anims_slim  " + c, fill=(255, 255, 255))
            fr.append(f.resize((f.width * 2 // 5, f.height * 2 // 5)).quantize(64))
fr[0].save(f"{Q}/base_slim_kaykit_vs_new.gif", save_all=True, append_images=fr[1:], duration=33, loop=0, optimize=True)
print(len(fr), os.path.getsize(f"{Q}/base_slim_kaykit_vs_new.gif") // 1024, "KB")
