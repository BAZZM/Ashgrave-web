from PIL import Image, ImageDraw
import os, glob
Q = "out/pilot2/qc"
CL = ["Walking_A", "Running_A", "1H_Melee_Attack_Slice_Horizontal", "1H_Melee_Attack_Chop", "Blocking", "Dodge_Left", "Hit_A"]
GIF = ["Walking_A", "Running_A", "1H_Melee_Attack_Slice_Horizontal"]
for fig in ("heir", "bandit"):
    rows = []
    for c in CL:
        for v in ("old", "new"):
            im = Image.open(f"{Q}/{fig}_{v}/{c}_strip.png").convert("RGB")
            ImageDraw.Draw(im).text((8, 8), f"{c}  {'OLD: KayKit clip on the old rig' if v == 'old' else 'NEW: anims_mj on the new rig'}", fill=(255, 255, 255))
            rows.append(im.resize((im.width // 2, im.height // 2)))
    o = Image.new("RGB", (rows[0].width, sum(r.height for r in rows))); y = 0
    for r in rows: o.paste(r, (0, y)); y += r.height
    o.save(f"{Q}/{fig}_contact_sheet.jpg", quality=85)
    for name, clips in (("walk_run_slice", GIF), ("all7", CL)):
        frames = []
        for c in clips:
            fo = sorted(glob.glob(f"{Q}/{fig}_old/{c}/f*.png")); fn = sorted(glob.glob(f"{Q}/{fig}_new/{c}/f*.png"))
            n = min(len(fo), len(fn))
            for rep in range(3 if name == "walk_run_slice" else 2):
                for i in range(n):
                    a, b = Image.open(fo[i]).convert("RGB"), Image.open(fn[i]).convert("RGB")
                    fr = Image.new("RGB", (a.width * 2, a.height)); fr.paste(a, (0, 0)); fr.paste(b, (a.width, 0))
                    d = ImageDraw.Draw(fr); d.text((8, 8), "OLD  " + c, fill=(255, 255, 255)); d.text((a.width + 8, 8), "NEW  " + c, fill=(255, 255, 255))
                    frames.append(fr.resize((fr.width * 2 // 5, fr.height * 2 // 5)).quantize(64))
        p = f"{Q}/{fig}_old_vs_new_{name}.gif"
        frames[0].save(p, save_all=True, append_images=frames[1:], duration=33, loop=0, optimize=True)
        print(p, len(frames), os.path.getsize(p) // 1024, "KB")
for f in glob.glob(f"{Q}/*_old_vs_new.gif"): os.remove(f)
