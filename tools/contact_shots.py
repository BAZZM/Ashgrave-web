#!/usr/bin/env python3
"""Pictures of each cut at the duel's own camera, stopped just before contact, at it, and twice after, one sheet a family.

    python3 tools/contact_shots.py --out=DIR [--only=greatsword] [--blows=stand,L,R,U,D,fL,fR,fO,fT] [--args="--skills=90"] [--wild=thrall] [--tag=before]

Headless Chromium; nothing of it is in the game (tools/play_probe/contact_shots.gd goes into a scratch pack).
Needs the packs of the current index.html beside it (python3 tools/build.py) for everything but the core pack.
"""
import re
import shlex
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import build  # noqa: E402
from contact_probe import FAMILIES  # noqa: E402

PAGE = r"""
const http = require('http'), fs = require('fs'), path = require('path');
const [root, pack, out, ...args] = process.argv.slice(1);
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png' };
const server = http.createServer((q, r) => {
  let rel = decodeURIComponent(new URL(q.url, 'http://x').pathname);
  let file = path.join(root, path.normalize(rel === '/' ? '/index.html' : rel));
  if (/^game_/.test(path.basename(file))) file = pack;
  if (!fs.existsSync(file) || fs.statSync(file).isDirectory()) { r.writeHead(404).end(); return; }
  if (path.basename(file) === 'index.html') { r.writeHead(200, { 'Content-Type': 'text/html' }).end(fs.readFileSync(file, 'utf8').replace('"args":[]', `"args":${JSON.stringify(['--fixed-fps', '120', '--', ...args])}`)); return; }
  r.writeHead(200, { 'Content-Type': TYPES[path.extname(file)] || 'application/octet-stream' }); fs.createReadStream(file).pipe(r);
});
server.listen(0, '127.0.0.1', async () => {
  const { chromium } = require('playwright');
  const b = await chromium.launch({ args: ['--mute-audio', '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const page = await (await b.newContext({ viewport: { width: 960, height: 540 } })).newPage();
  let end; const done = new Promise((r) => { end = r; });
  page.on('console', async (m) => {
    const t = m.text(), s = /^SHOT (\S+)/.exec(t);
    if (s) { await page.waitForTimeout(250); await page.screenshot({ path: path.join(out, s[1] + '.png') }).catch(() => {}); }
    if (/SCRIPT ERROR|Parse Error/.test(t)) console.log(t);
    if (t.startsWith('SHOTSDONE')) end();
  });
  await page.goto(`http://127.0.0.1:${server.address().port}/index.html?relay=ws://127.0.0.1:9`);
  await Promise.race([done, new Promise((r) => setTimeout(() => { console.log('TIMED OUT'); r(); }, 500000))]);
  await b.close(); server.close(); process.exit(0);
});
"""


def windups(hand: str, tell="0.66") -> str:
    """The hand with one change: a foe's first picture is its windup, `--tell=` seconds into it (0.66: held), and not the moment before contact."""
    for old, new in (("acts: Array, name_: String) -> void:", "acts: Array, name_: String, first := 0) -> void:"), ("\tvar n := 0\n", "\tvar n := first\n"),
                     ('\t\tawait film(d.enemy, [&"strike"], "foe" + "LROT"[dir])\n',
                      '\t\twhile d.e_state != Duel.EState.WINDUP or d.enemy.get(&"_action") != &"windup" or float(d.enemy.get(&"_since")) < ' + tell + ':\n'
                      '\t\t\tawait get_tree().process_frame\n\t\tawait hold("foe%s-0" % "LROT"[dir])\n\t\tawait film(d.enemy, [&"strike"], "foe" + "LROT"[dir], 1)\n')):
        assert hand.count(old) == 1, old
        hand = hand.replace(old, new)
    return hand


def main() -> int:
    opt = {m.group(1): m.group(2) for m in (re.match(r"--(\w+)=(.*)$", a, re.S) for a in sys.argv[1:]) if m}
    out = Path(opt["out"])
    out.mkdir(parents=True, exist_ok=True)
    whole = build.pack_files

    def with_hand(files: list, embedded: bool = False) -> bytes:
        files = dict(files)
        files["contact_shots.gd"] = windups((HERE / "play_probe" / "contact_shots.gd").read_text(), opt.get("tell", "0.66")).encode()
        files["project.godot"] = files["project.godot"].replace(b"[autoload]\n", b'[autoload]\n\nHand="*res://contact_shots.gd"\n', 1)
        return whole(sorted(files.items()), embedded)

    build.pack_files = with_hand
    with tempfile.TemporaryDirectory() as tmp:
        pack = Path(tmp) / "core.pck"
        pack.write_bytes(build.build_pack())
        for fam in [f for f in FAMILIES if f in opt.get("only", ",".join(FAMILIES)).split(",")]:
            shots = Path(tmp) / fam
            shots.mkdir()
            args = ["--offline", "--autoplay=idle", "--wild=" + opt.get("wild", "thrall"), "--skills=20", "--equip=" + FAMILIES[fam]]
            subprocess.run(["node", "-e", PAGE, "--", str(build.ROOT), str(pack), str(shots), *args, "--only-blows=" + opt.get("blows", ""), *shlex.split(opt.get("args", ""))], cwd=HERE, check=True)
            rows: dict = {}
            for p in sorted(shots.glob("*.png")):
                rows.setdefault(p.stem.rsplit("-", 1)[0], []).append(p)
            if not rows:
                print(fam, "no pictures")
                continue
            w, h = 480, 270
            sheet = Image.new("RGB", (w * 4, h * len(rows)))
            for y, (name, ps) in enumerate(rows.items()):
                for p in ps:
                    x = int(p.stem.rsplit("-", 1)[1])
                    im = Image.open(p).convert("RGB")
                    sheet.paste(im.resize((w, h), Image.LANCZOS), (x * w, y * h))
                    ImageDraw.Draw(sheet).text((x * w + 6, y * h + 252), "%s %s %s" % (fam, name, ["windup" if name.startswith("foe") else "before", "CONTACT", "+0.1 s", "+0.3 s"][x]), fill="white")
                    if x == 1:
                        im.save(out / ("%s%s-%s.png" % (opt.get("tag", "") and opt["tag"] + "-", fam, name)))
            sheet.save(out / ("%s%s.png" % (opt.get("tag", "") and opt["tag"] + "-", fam)))
            print(fam, len(rows), "blows")
    return 0


if __name__ == "__main__":
    sys.exit(main())
