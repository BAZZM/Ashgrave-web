# Making the 3D world match the Midjourney art (7 Dec 2026)

Owner chose: (1) image-to-3D models from the turnarounds, through the cel/ink shader,
on the shared KayKit skeleton; (2) place paintings as skies, backdrops and textures,
plus a stronger shader. Also: plan for an eventual Steam (desktop) release.

## 1. Image-to-3D tools (prices checked 7 Dec 2026)

| Tool | Cost | Licence | Rigging | Notes |
|---|---|---|---|---|
| **Meshy** (recommended) | Free 100 credits/mo; **Pro $20/mo, 1,000 credits** (20% off yearly) | Free: CC BY 4.0 (credit Meshy). Paid: private, you own it | Free on all plans (humanoid auto-rig, 500+ clips on paid) | Image-to-3D 20-25 credits; multi-view (front/side/back) on paid only; remesh to low poly free on paid; GLB/FBX export. Free plan: 10 "Lite" downloads/mo |
| Tripo | Pro $20/mo billed yearly ($240 up front), 3,000 credits | Free: public + non-commercial. Paid: commercial | Biped rig, Mixamo/Unity/VRM bone names | Good rigging, but yearly lock-in |
| 3D AI Studio | $19-29/mo | not stated clearly | yes | Reseller of Meshy/Hunyuan/Rodin models, ~$0.25-0.41/model |
| Rodin (Hyper3D) | $30/mo, 30 credits | paid | - | High quality, expensive per model |
| Hunyuan3D (open weights) | free to run | **licence excludes the UK, EU and South Korea** | - | Not usable from the UK |

Recommendation: **Meshy Pro, one month ($20)**. ~1,000 credits is ~40 characters with
texture, enough for the proof plus the main cast. Cancel after if not needed. The free
plan can do a rough proof first (single image, Lite quality, CC BY attribution).

Sources: docs.meshy.ai/webapp/pricing, meshy.ai/pricing, developers.tripo3d.com/en/models/rig,
3daistudio.com price comparison (1 Nov 2026), huggingface.co/tencent/Hunyuan3D-2 LICENSE.

## 2. How the models fit the game (keeps one skeleton)

1. Input: the turnaround's front/side/back views (multi-view). Better results come from a
   clean A-pose turnaround **without the weapon** (one extra Midjourney prompt per character);
   weapons become separate models fixed to the hand bone, as now.
2. Generate in Meshy, remesh to a budget, export GLB (unrigged, or rigged for preview only).
3. Here: bind the mesh to the **KayKit skeleton** (match the rest pose, automatic weights,
   headless Blender via the `bpy` wheel), so all 32 actions, kits and future skins keep working.
   Meshy's own Mixamo rig is not used in game.
4. Textures: the painted texture is flattened to the palette (2-3 tones) so the cel shader
   and ink outline read like the paintings.

## 3. Web build and Steam build from one source

- **Two quality tiers** of every model: `web` (about 4-6k triangles, 512 px texture, ~150-250 KB)
  and `hi` (20-40k triangles, 2K texture). Same skeleton, same names.
- Web: models stream from outside the pack (like `art/` in PR 11), so the 5 MB pack limit holds;
  loaded per region.
- Desktop: a Godot export preset includes the `hi` folder; the game picks `hi` when it is present
  (`OS.has_feature("web")` false). Nothing changes for the web build.
- Steam needs: Steam Direct fee ($100 per game), Godot desktop export (Windows first),
  GodotSteam (GDExtension, supports Godot 4.4+) for achievements/overlay, saves moved from
  localStorage to a file (`user://`, `run.gd` keeps the same format), and Steam's AI
  disclosure form (Midjourney/Meshy art is player-facing AI content, so it must be declared;
  allowed with disclosure). Midjourney paid plan and Meshy paid plan both allow commercial use.
- Online play (MQTT over WebSocket) works the same on desktop.

## 4. Option 2 (no tool needed)

Place paintings as sky domes/distant backdrop cards per region, ground/rock textures sampled
from the paintings' palettes, and a shader push (stronger ink lines, 2-tone ramps, ink hatching
in shadow, paper grain, red/ember rim light). Built on PR 11's `?look=cel`.

## 5. Status of the option 2 proof (7 Dec 2026, branch claude/project-thread-b4ckei, on top of PR 11)

- `?look=cel` only. Painted skies: `Look.SKY_ART` maps each region to a strip cut from a place painting
  (`art/sky_meadow.webp` from place_meadows, `art/sky_ashlands.webp` from place_ashlands; site root, streamed, ~50 KB
  together). `SKY_CEL` wraps it round the horizon, mirrored (`pano_*` uniforms). Other regions reuse the meadow sky until
  each has its own wide sky painting (Midjourney prompt idea: "panoramic night sky and distant horizon silhouette, ink,
  --ar 4:1", no tower: the game draws its own).
- Ink pass: `Mats.POST_CEL`, one full-frame quad on the land camera (`Look._post`): depth-jump ink lines, 45-degree
  hatching in shadow tones, falling ash. On the web it needs a 3D scale of 1 (else the engine logs "Could not create 3D
  back buffers" and the frame can't be read): `Quality.apply` takes a cel-look scale >= 0.85 up to 1, and below that the
  pass falls back to `POST_SNOW` (ash only). Desktop builds always get the full pass.
- Not yet: tower and duel cameras, terrain/prop textures from the paintings, ember cracks in the Ashlands ground.
