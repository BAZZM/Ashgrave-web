#!/usr/bin/env node
// Item pictures drawn in code, for things that have no Midjourney pick: ink outline, black and bone, one accent colour,
// to sit beside the picks in game/art/. Each is an SVG in a 100 x 100 square; Chromium renders it with a rough brush edge
// and it is saved as the 96 px WebP the game reads (game/scripts/art.gd). Our own work: no licence to track.
//   node tools/draw_icons.js [id ...]          writes game/art/icon_<id>.webp (all of them without ids)
//   node tools/draw_icons.js --out=DIR [id..]  writes them there instead, for a look first
'use strict';
const fs = require('fs');
const path = require('path');

const K = '#0d0f1a', W = '#efe9dc', G = '#8d8b8c', D = '#2b2b32', R = '#d23a2a', O = '#ff7a1f', Y = '#ffd45e', B = '#c8923a', BD = '#7a5220', C = '#b8653a', CD = '#6e3520';
// s: a shape with its ink line; f: colour laid in with no line; l: a line of ink or colour; o: a round.
const s = (d, fill, w = 3.2) => `<path d="${d}" fill="${fill}" stroke="${K}" stroke-width="${w}" stroke-linejoin="round" stroke-linecap="round"/>`;
const f = (d, fill, a = 1) => `<path d="${d}" fill="${fill}" opacity="${a}"/>`;
const l = (d, w = 2, c = K) => `<path d="${d}" fill="none" stroke="${c}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round"/>`;
const o = (x, y, r, fill, w = 2.6) => `<circle cx="${x}" cy="${y}" r="${r}" fill="${fill}" stroke="${K}" stroke-width="${w}"/>`;
const turn = (a, body, x = 50, y = 50) => `<g transform="rotate(${a} ${x} ${y})">${body}</g>`;
const at = (x, y, k, body) => `<g transform="translate(${x} ${y}) scale(${k})">${body}</g>`;
const glow = (body) => `<g filter="url(#glow)">${body}</g>${body}`;

const beads = [];
for (let i = 0; i < 17; i++) {
  const a = (i / 17) * Math.PI * 2 + Math.PI / 2 + 0.18;
  if (i !== 16) beads.push([50 + Math.cos(a) * 29, 38 + Math.sin(a) * 27]);
}
const nail = (c, d) => s('M-4 -20 L4 -20 L2.4 18 L0 26 L-2.4 18 Z', c) + f('M0 -18 L3 -18 L1.6 18 L0 24 Z', d) + s('M-10 -25 Q0 -30 10 -25 L9 -19 Q0 -16 -9 -19 Z', c) + l('M-6 -24 Q0 -26 4 -25', 1.8, W);
const rivet = s('M-8 0 L8 0 L8 21 Q0 25 -8 21 Z', G) + f('M1 2 L7 2 L7 20 Q4 22 1 22 Z', D) + l('M-4 4 L-4 18', 2, W) + s('M-15 1 Q-14 -10 0 -11 Q14 -10 15 1 Q0 8 -15 1 Z', '#5b5b63') + f('M-10 -1 Q-8 -8 3 -8 Q-3 -4 -4 2 Z', W);
const stud = s('M-15 2 L0 -16 L15 2 L0 14 Z', K) + f('M-11 1 L-1 -11 L-1 9 Z', O) + f('M1 -11 L11 1 L1 9 Z', '#8c2412') + l('M-9 1 L-2 -7', 2, Y);

const haft = s('M46 14 L54 14 L55 94 L45 94 Z', BD) + l('M48 24 L48 58', 1.8, '#c79a5c') + l('M45 70 L55 66 M45 77 L55 73 M45 84 L55 80', 2.4, R);
const axe = (c, d) => at(5, 8, 1, turn(32, haft + s('M58 18 L42 18 L42 44 L58 44 Z', K) + s('M44 20 Q28 20 14 6 Q4 32 14 58 Q28 42 44 42 Z', c) + f('M16 11 Q9 32 16 53 L20 48 Q15 32 20 16 Z', W) + f('M42 32 L20 32 Q19 40 21 47 Q32 40 42 40 Z', d)));
const pick = (c, d) => at(-6, 1, 1, turn(32, haft + s('M58 14 L42 14 L40 32 L60 32 Z', K) + s('M42 14 Q18 14 2 40 Q22 28 42 30 Z', c) + s('M58 14 Q82 14 98 40 Q78 28 58 30 Z', c) + f('M40 24 Q22 24 8 35 Q24 28 40 28 Z', d) + f('M60 24 Q78 24 92 35 Q76 28 60 28 Z', d) + l('M38 17 Q22 19 13 28', 2, W) + l('M62 17 Q74 19 80 23', 2, W)));

// A bow, strung, its belly to the upper left: `limb` the curve from tip to tip, two woods, the arrow (a colour for its vanes) and what is its own.
const limbs = (d, c, dark, w = 7) => l(d, w + 4.5) + l(d, w, c) + l(d, w * 0.36, dark);
const dart = (vane, head = W) => l('M84 84 L22 22', 5.4) + l('M84 84 L22 22', 2.2, W) + s('M10 10 L28 16 L22 22 L16 28 Z', head, 2.6) + s('M92 80 L80 68 L72 72 L84 84 Z', vane, 2.2) + s('M80 92 L68 80 L72 72 L84 84 Z', vane, 2.2);
const grip = l('M27 37 L37 27', 12) + l('M27 37 L37 27', 7.5, R) + l('M30 38 L26 34 M34 34 L30 30 M38 30 L34 26', 1.6);
const ARC = 'M9 87 Q3 74 14 58 Q22 44 32 32 Q44 22 58 14 Q74 3 87 9';
const bow = (c, dark, body, arc = ARC, ends = 'M9 87 L87 9') => l(ends, 3.4) + l(ends, 1.5, W) + limbs(arc, c, dark) + body;

// A paper charm on its red cord, with what it is for painted on it; and a meal's bowl.
const charm = (body, paper = W) => turn(-7, l('M50 18 Q30 2 24 14 Q22 24 50 20 Q78 24 76 14 Q70 2 50 18', 6) + l('M50 18 Q30 2 24 14 Q22 24 50 20 Q78 24 76 14 Q70 2 50 18', 3, R)
  + s('M28 20 L72 20 L73 88 L64 92 L56 88 L48 93 L38 88 L27 91 Z', paper) + f('M63 22 L70 22 L71 86 L64 89 Z', G, 0.45) + l('M33 26 L62 26', 2.4, R) + body);
const bowl = (c, inside, top) => s('M12 50 Q50 40 88 50 Q86 78 66 86 L34 86 Q14 78 12 50 Z', c) + f('M60 62 Q80 60 85 54 Q82 76 64 83 L54 83 Q62 74 60 62 Z', K, 0.45) + s('M12 50 Q50 34 88 50 Q50 64 12 50 Z', inside, 2.8) + top;
const steam = l('M36 34 Q30 26 37 19 Q42 13 37 6 M54 32 Q48 24 55 17 Q60 11 55 5', 5) + l('M36 34 Q30 26 37 19 Q42 13 37 6 M54 32 Q48 24 55 17 Q60 11 55 5', 2.4, W);

// A ring seen from a little above, in two tones of its metal, what it is for standing on top.
const hoop = (c, dark, top) => s('M50 34 A31 29 0 1 0 50.1 34 Z M50 45 A20 18 0 1 1 49.9 45 Z', c, 3.4) + f('M78 52 Q84 72 66 86 Q50 94 34 88 Q58 88 68 74 Q74 64 72 50 Z', dark) + l('M26 56 Q22 68 29 78', 3, W) + top;

const ICONS = {
  // Rings (game/scripts/procs.gd WORN).
  clog_ring: hoop(C, CD, s('M20 32 Q20 12 40 12 Q46 24 62 24 Q80 24 82 36 L82 42 L20 42 Z', BD) + f('M24 30 Q26 17 38 16 Q36 26 46 30 Z', B) + s('M18 40 L84 40 L84 47 L66 47 L62 43 L44 43 L40 47 L18 47 Z', K, 2) + o(68, 31, 3, Y, 1.8)),
  tight_ring: hoop('#4f9a68', '#25523a', s('M50 6 Q56 16 68 20 Q76 36 60 42 L40 42 Q24 36 32 20 Q44 16 50 6 Z', W) + f('M52 12 Q58 20 66 22 Q72 34 60 40 L52 40 Q62 30 52 12 Z', G) + l('M50 14 Q42 26 46 40 M50 14 Q58 26 54 40', 1.8) + l('M30 31 L70 31', 5.4) + l('M30 31 L70 31', 2.6, R)),
  teetotal_ring: hoop('#aebccb', '#5f6e80', s('M30 14 L64 14 L61 42 L33 42 Z', '#7fc4e8') + f('M52 16 L62 16 L59 40 L50 40 Z', '#3f86b0') + s('M64 20 Q78 20 75 30 Q72 37 62 35', 'none', 3.4) + l('M35 19 L36 32', 2.6, W) + l('M24 42 L72 8', 7) + l('M24 42 L72 8', 3.4, R)),
  eel_ring: hoop('#2f7f78', '#153f46', s('M20 50 Q14 22 42 18 Q58 16 64 24 Q74 20 86 26 Q80 38 66 36 Q54 30 42 34 Q32 38 34 50 Z', '#3c9a8c') + f('M28 46 Q24 28 46 24 Q34 30 34 44 Z', '#8fe0c4') + o(72, 27, 2.6, W, 1.8) + l('M76 33 L84 29', 1.8) + l('M40 18 Q46 8 56 16', 3)),
  lark_ring: hoop(B, BD, glow(s('M22 42 Q24 16 50 14 Q76 16 78 42 Z', O, 2.6)) + f('M30 42 Q34 24 50 22 Q66 24 70 42 Z', Y) + l('M50 10 L50 2 M26 18 L20 11 M74 18 L80 11', 4.6) + l('M50 10 L50 2 M26 18 L20 11 M74 18 L80 11', 2.2, Y) + s('M34 36 Q42 26 54 30 L66 24 L60 34 Q56 44 42 42 Z', K, 1.6) + o(56, 32, 1.4, W, 0.2)),
  // Meals, the whetstone's makings and the paper charms (game/scripts/making.gd).
  meal_broth: steam + bowl('#2c3557', '#d9b26a', f('M22 50 Q50 40 74 47 Q50 52 26 52 Z', '#f1d596') + s('M30 48 Q24 40 32 40 Q36 36 38 42 L60 48 Q68 44 68 50 Q70 56 62 54 L36 48 Q32 52 30 48 Z', W, 2.4)),
  meal_pie: steam + s('M8 56 Q12 38 50 34 Q88 38 92 56 L82 84 Q50 92 18 84 Z', BD) + s('M6 56 Q10 34 50 32 Q90 34 94 56 Q88 64 82 58 Q76 66 68 60 Q60 68 50 61 Q40 68 32 60 Q24 66 18 58 Q12 64 6 56 Z', '#e0a94e') + f('M16 50 Q24 40 46 38 Q30 44 24 54 Z', '#f7d48a') + s('M50 38 Q60 42 50 52 Q40 42 50 38 Z', '#9a5f22', 2.4) + l('M66 44 L72 50 M34 44 L28 50', 2.6),
  meal_parkin: s('M10 46 L48 32 L90 44 L90 70 L52 86 L10 70 Z', '#7a4320') + f('M52 60 L88 47 L88 69 L52 83 Z', '#4c2610') + s('M10 46 L48 32 L90 44 L52 59 Z', '#b06a2c') + f('M20 45 L48 35 L62 39 L32 50 Z', '#d99448') + s('M28 32 L58 20 L86 30 L56 42 Z', '#c47c36') + s('M28 32 L56 42 L56 56 L28 46 Z', '#7a4320') + s('M86 30 L86 44 L56 56 L56 42 Z', '#4c2610') + f('M38 31 L58 23 L68 27 L48 35 Z', '#eab068') + o(20, 60, 1.8, Y, 1.4) + o(36, 70, 1.8, Y, 1.4),
  meal_sunday: s('M4 66 Q50 40 96 66 Q92 84 50 88 Q8 84 4 66 Z', W) + f('M56 84 Q86 80 92 68 Q80 74 56 76 Z', G) + s('M10 58 Q8 40 28 38 Q50 36 48 58 Q38 68 24 66 Q12 66 10 58 Z', '#d99a3e') + s('M16 54 Q18 44 29 44 Q41 44 42 54 Q30 62 16 54 Z', '#5a2c12', 2.6) + s('M46 56 Q46 34 66 32 Q88 34 86 54 Q80 66 62 66 Q48 66 46 56 Z', '#8e3f2a') + f('M52 52 Q54 40 66 38 Q60 46 60 60 Z', '#d58a6a') + l('M70 38 Q74 50 70 62', 2.6, W) + s('M34 70 L38 60 L46 72 Z', O, 2.4) + s('M48 74 L54 63 L60 74 Z', O, 2.4) + [[66, 72], [73, 70], [70, 76], [27, 73]].map((p) => o(p[0], p[1], 3.4, '#5fae4a', 2)).join('') + l('M38 28 Q32 20 39 12 M58 26 Q52 18 59 10', 4.6) + l('M38 28 Q32 20 39 12 M58 26 Q52 18 59 10', 2.2, W),
  gritstone: s('M10 72 L18 42 L42 22 L70 26 L90 52 L86 80 L48 90 Z', '#a08a68') + f('M42 24 L69 28 L60 50 L30 54 L20 44 Z', '#c9b48e') + f('M60 50 L88 53 L85 79 L50 88 Z', '#5f5038') + l('M42 22 L30 54 L12 70 M30 54 L60 50 L50 88 M60 50 L70 27', 2.2) + [[38, 40], [48, 34], [56, 42], [28, 66], [42, 70], [70, 64], [76, 72], [62, 76]].map((p) => o(p[0], p[1], 1.7, K, 0.4)).join(''),
  whetstone: turn(-24, s('M8 46 L78 40 L92 50 L92 66 L22 74 L8 62 Z', '#7d8a9a') + s('M8 46 L78 40 L92 50 L22 57 Z', '#b9c4cf') + f('M22 59 L91 52 L91 65 L22 72 Z', '#4c5766') + l('M28 50 L66 46 M36 53 L80 48', 2, W)) + l('M14 82 L22 74 M24 90 L34 78 M8 92 L14 86', 4.4) + l('M14 82 L22 74 M24 90 L34 78 M8 92 L14 86', 2, Y) + l('M84 14 L84 26 M78 20 L90 20', 4.4) + l('M84 14 L84 26 M78 20 L90 20', 2, Y),
  charm_magpie: charm(s('M34 62 Q32 44 46 40 Q52 34 58 40 L66 42 L59 46 Q62 60 48 68 L34 84 L32 78 Z', K, 2) + f('M42 50 Q52 48 54 56 Q48 64 42 62 Z', W) + o(53, 42, 1.6, W, 0.2) + o(64, 38, 4.4, Y, 2)),
  charm_purse: charm(s('M42 44 L58 44 L55 50 Q68 58 66 72 Q62 82 50 82 Q38 82 34 72 Q32 58 45 50 Z', B) + f('M54 52 Q66 60 64 72 Q60 80 52 80 Q60 68 54 52 Z', BD) + l('M43 50 L57 50', 3, R) + s('M41 36 L46 42 L50 34 L54 42 L59 36 L58 45 L42 45 Z', B, 2.4) + l('M50 58 L50 74 M45 63 L55 63', 2.6)),
  charm_wolf: charm(s('M36 36 Q50 30 64 36 Q64 60 48 84 Q48 66 36 36 Z', W) + f('M57 36 L63 37 Q62 58 50 79 Q58 58 57 36 Z', G) + s('M34 32 Q50 26 66 32 L64 42 Q50 36 36 42 Z', K, 2) + l('M38 37 L62 37', 1.8, R)),
  charm_rosary: charm([...Array(10)].map((_, i) => { const a = i / 10 * Math.PI * 2 + 0.3; return o((49 + Math.cos(a) * 14).toFixed(1), (50 + Math.sin(a) * 14).toFixed(1), 4.2, i % 3 ? D : '#2f7f78', 1.8); }).join('') + l('M49 65 L49 84 M43 74 L55 74', 5) + l('M49 65 L49 84 M43 74 L55 74', 2, W)),
  charm_fork: charm(l('M42 36 L42 54 Q42 62 49 62 Q56 62 56 54 L56 36 M49 62 L49 82', 8) + l('M42 36 L42 54 Q42 62 49 62 Q56 62 56 54 L56 36 M49 62 L49 82', 3.6, G) + l('M35 38 Q31 46 35 54 M63 38 Q67 46 63 54', 2.6, R)),
  charm_bellows: charm(s('M36 38 L62 38 L58 70 L52 78 L46 78 L40 70 Z', '#8e2f33') + l('M37 46 L61 46 M38 54 L60 54 M39 62 L59 62', 2.6) + s('M46 78 L52 78 L51 87 L47 87 Z', B, 2.2) + glow(s('M56 82 Q66 76 62 66 Q72 72 68 82 Q64 90 56 82 Z', O, 2))),
  charm_cat: charm(s('M34 56 L36 38 L44 44 L55 44 L62 38 L64 56 Q66 80 49 80 Q32 80 34 56 Z', W) + l('M40 57 Q43 53 46 57 M52 57 Q55 53 58 57', 2.6) + s('M47 62 L51 62 L49 65 Z', R, 1.4) + l('M36 63 L44 64 M36 68 L44 67 M62 63 L54 64 M62 68 L54 67', 1.6) + l('M39 75 Q49 81 59 75', 4, R) + o(49, 80, 4.6, Y, 2.2), '#f6dfa0'),
  charm_daruma: charm(s('M49 34 Q70 36 69 60 Q68 82 49 82 Q30 82 29 60 Q28 36 49 34 Z', R) + s('M36 54 Q36 46 49 47 Q62 46 62 54 Q62 66 49 66 Q36 66 36 54 Z', W, 2.4) + o(43, 55, 4, W, 2) + o(43, 55, 1.6, K, 0.4) + o(56, 55, 4, W, 2) + l('M38 47 Q42 43 47 47 M52 47 Q57 43 61 47', 3) + l('M45 62 Q49 64 54 62', 2.2) + l('M40 74 Q49 70 58 74 M49 69 L49 79', 2.4, Y)),
  charm_kiln: charm(glow(s('M49 32 Q58 46 64 54 Q70 72 58 80 Q49 86 40 80 Q28 72 35 56 Q38 60 41 58 Q40 44 49 32 Z', O)) + f('M49 50 Q56 60 58 68 Q58 78 49 78 Q40 78 40 69 Q41 62 45 62 Q46 56 49 50 Z', Y) + o(45, 69, 1.8, K, 0.4) + o(53, 69, 1.8, K, 0.4) + l('M46 74 Q49 76 52 74', 1.8)),
  reed_bow: bow('#a9b36a', '#5d6a38', grip + dart('#a9b36a') + l('M12 62 L20 66 M60 12 L66 19', 3, W)),
  three_crow_bow: bow('#23283a', '#5a6a9c', turn(-17, dart('#23283a'), 84, 84) + turn(17, dart('#23283a'), 84, 84) + dart(R) + grip),
  bell_bow: bow('#9a7238', '#5a3c18', grip + dart(B, B) + s('M10 78 Q18 76 20 84 L24 95 L-2 95 L2 84 Q4 77 10 78 Z', B) + o(11, 98, 3.4, D, 2) + l('M4 90 L21 90', 2, BD)),
  lantern_bow: bow('#8e1f22', '#3a0e12', grip + dart(R, O) + glow(s('M8 4 Q18 10 14 20 Q22 14 24 6 Q34 18 24 28 Q12 34 6 24 Q0 14 8 4 Z', O)) + f('M14 14 Q20 18 18 26 Q10 26 10 20 Z', Y) + s('M4 82 L18 82 L20 98 L2 98 Z', O) + l('M4 82 L18 82 M2 98 L20 98 M11 82 L11 98', 3)),
  changeling_bow: bow('#4a3a6e', '#e8e0cf', grip + dart('#7fd6b8') + l('M44 66 Q34 82 52 92 M48 93 L54 92 L51 86', 6) + l('M44 66 Q34 82 52 92 M48 93 L54 92 L51 86', 3, '#7fd6b8') + l('M66 44 Q82 34 92 52 M93 48 L92 54 L86 51', 6) + l('M66 44 Q82 34 92 52 M93 48 L92 54 L86 51', 3, '#7fd6b8')),
  heron_bow: bow('#d8d2c2', '#3b4252', turn(0, dart('#3b4252')) + l('M22 50 L32 40', 12) + l('M22 50 L32 40', 7.5, R), 'M4 74 Q4 62 16 54 Q26 46 34 34 Q48 14 68 8 Q84 2 97 4', 'M4 74 L97 4'),
  // Harry's odd things (game/scripts/harry.gd).
  long_weight: s('M34 30 L66 30 L78 88 Q50 97 22 88 Z', '#5b5b63') + f('M52 32 L64 32 L75 86 Q64 91 52 91 Z', D) + f('M36 34 L41 34 L33 84 L27 83 Z', W) + s('M40 30 Q38 8 50 8 Q62 8 60 30 L53 30 Q55 16 50 16 Q45 16 47 30 Z', B) + o(50, 63, 13, W, 2.6) + l('M50 54 L50 63 L57 67', 3, R),
  elbow_grease: s('M18 44 Q50 54 82 44 L82 80 Q50 94 18 80 Z', '#2f7a5b') + f('M56 50 Q72 49 80 47 L80 79 Q70 85 56 87 Z', '#1b4a38') + s('M18 44 Q18 34 50 33 Q82 34 82 44 Q82 54 50 54 Q18 54 18 44 Z', B) + f('M26 43 Q28 38 50 38 Q72 38 74 43 Q70 49 50 49 Q30 49 26 43 Z', Y) + s('M40 45 Q30 22 48 8 Q58 2 66 10 L58 18 Q52 24 58 30 L70 26 L74 36 Q60 46 52 45 Z', W, 2.8) + l('M46 38 Q42 24 52 14', 1.8, G) + l('M26 62 L26 76', 3, W) + l('M40 66 L62 66 M40 74 L62 74', 3, W),
  steam_bucket: s('M22 50 L78 50 L70 92 Q50 98 30 92 Z', G) + f('M54 52 L75 52 L68 90 Q60 93 54 93 Z', '#4a4a55') + l('M27 64 L73 64 M29 80 L71 80', 3) + s('M20 46 Q50 38 80 46 L80 54 Q50 62 20 54 Z', '#5b5b63', 2.8) + s('M28 47 Q14 40 22 28 Q14 14 32 14 Q38 2 52 8 Q68 2 72 16 Q88 20 78 34 Q84 46 68 48 Q50 54 28 47 Z', W) + l('M36 38 Q30 30 38 24 M54 40 Q62 32 54 22 M66 38 Q74 32 68 26', 2.4, G),
  skyhook: l('M50 2 L50 34', 7) + l('M50 2 L50 34', 3, W) + s('M10 16 Q8 8 18 8 Q24 0 34 6 Q46 4 44 14 Q42 20 32 19 L18 20 Q11 21 10 16 Z', W, 2.6) + s('M60 14 Q60 8 68 8 Q76 2 84 9 Q94 10 91 17 Q88 22 78 20 L68 21 Q60 20 60 14 Z', W, 2.6) + s('M42 32 L58 32 L58 42 L42 42 Z', R, 2.8) + s('M45 42 L55 42 L55 58 Q72 62 72 76 Q70 94 50 95 Q30 94 28 76 L24 78 L30 60 L42 72 L37 74 Q38 85 50 86 Q62 85 62 75 Q60 66 45 65 Z', B) + f('M57 60 Q70 64 69 76 Q67 90 51 92 Q64 88 65 75 Q63 66 57 63 Z', BD),
  tartan_paint: s('M22 34 L78 34 L78 86 Q50 96 22 86 Z', R) + f('M34 36 L42 36 L42 90 L34 89 Z M58 36 L66 36 L66 89 L58 90 Z M24 48 L76 48 L76 56 L24 56 Z M24 70 L76 70 L76 78 L24 78 Z', '#1c2b52', 0.85) + l('M50 36 L50 91 M28 36 L28 88 M72 36 L72 88 M24 63 L76 63 M24 42 L76 42 M24 84 L76 84', 1.6, Y) + l('M22 34 L78 34 L78 86 Q50 96 22 86 Z', 3.2) + s('M20 34 Q20 26 50 26 Q80 26 80 34 Q80 41 50 41 Q20 41 20 34 Z', G) + f('M28 34 Q30 30 50 30 Q70 30 72 34 Q68 38 50 38 Q32 38 28 34 Z', '#1c2b52') + l('M22 36 Q22 6 50 6 Q78 6 78 36', 5.4) + l('M22 36 Q22 6 50 6 Q78 6 78 36', 2.2, W),
  glass_hammer: turn(38, s('M45 40 L55 40 L56 95 L44 95 Z', '#bfe8ee') + f('M51 42 L54 42 L55 93 L51 93 Z', '#6fb2c4') + s('M22 12 L70 10 L84 24 L78 38 L24 40 Z', '#d9f5f7') + f('M26 28 L78 27 L77 36 L26 38 Z', '#7fc0cf') + l('M30 17 L56 16', 3.4, '#ffffff') + l('M62 12 L56 22 L66 28 L60 38', 2) + l('M47 56 L47 80', 1.8, '#ffffff')) + s('M12 74 L20 68 L22 80 Z', '#d9f5f7', 2.2) + s('M24 88 L32 84 L32 94 Z', '#bfe8ee', 2.2),
  box_of_nowt: s('M18 44 L50 56 L82 44 L82 78 L50 94 L18 78 Z', '#c89a63') + f('M51 58 L80 47 L80 77 L51 91 Z', '#8f6636') + s('M18 44 L50 32 L82 44 L50 56 Z', K) + s('M18 44 L50 56 L40 68 L6 55 Z', '#e0b982') + s('M82 44 L50 56 L60 68 L94 55 Z', '#b98549') + s('M18 44 L50 32 L44 20 L10 33 Z', '#b98549', 2.8) + s('M82 44 L50 32 L56 20 L90 33 Z', '#e0b982', 2.8) + l('M50 6 L50 14 M34 9 L37 16 M66 9 L63 16', 2.6, G) + l('M27 70 L27 77 L33 80 M38 75 L38 82', 2, K),
  left_screwdriver: turn(-40, s('M46 44 L54 44 L54 82 L58 92 L42 92 L46 82 Z', G) + f('M50 46 L53 46 L53 82 L56 90 L50 90 Z', '#4a4a55') + s('M42 36 L58 36 L56 46 L44 46 Z', B, 2.8) + s('M38 10 Q38 3 50 3 Q62 3 62 10 L64 30 Q60 38 50 38 Q40 38 36 30 Z', '#2f7a5b') + f('M52 6 L59 8 L61 30 Q58 35 52 35 Z', '#1b4a38') + l('M44 9 L42 31', 3, '#8fd0ae') + l('M50 8 L50 33', 1.8), 50, 48) + l('M84 34 Q80 12 58 14', 7) + l('M84 34 Q80 12 58 14', 3.6, R) + s('M62 4 L46 15 L63 25 Z', R, 2.6),
  axe1: axe(C, CD), axe2: axe(G, '#4a4a55'), pick1: pick(C, CD), pick2: pick(G, '#4a4a55'),
  grave_dust: s('M8 80 Q22 70 30 57 Q40 38 52 34 Q63 40 71 57 Q79 71 93 80 Q50 92 8 80 Z', W)
    + f('M53 36 Q63 42 70 58 Q79 72 91 80 Q70 87 50 86 Q66 74 60 60 Q57 48 53 36 Z', K) + f('M33 60 Q40 48 47 44 Q42 58 30 72 Q24 74 20 75 Z', G, 0.55)
    + l('M62 64 L68 72 M66 58 L75 71', 1.6, G) + [[20, 60, 1.8], [30, 44, 1.5], [74, 48, 1.7], [82, 62, 1.4], [44, 27, 1.5], [60, 26, 1.8], [38, 34, 1.2]].map((p) => o(p[0], p[1], p[2], W, 1.4)).join('')
    + s('M34 74 Q36 66 43 66 Q50 66 51 74 L48 78 L46 82 L39 82 L37 78 Z', W, 2.4) + f('M37 73 a2.6 2.8 0 1 0 5 0 a2.6 2.8 0 1 0 -5 0 M44 73 a2.6 2.8 0 1 0 5 0 a2.6 2.8 0 1 0 -5 0', K),
  tally_page: turn(-9, s('M22 10 L58 8 L63 13 L79 11 L80 48 L76 53 L81 60 L79 90 L52 88 L46 92 L20 89 L23 62 L19 56 Z', W)
    + f('M70 13 L78 12 L79 48 L75 53 L79 60 L77 88 L66 87 Q72 50 70 13 Z', G, 0.55)
    + [[24, 0], [46, 0]].map(([y]) => l(`M31 ${y} L30 ${y + 14} M38 ${y - 1} L37 ${y + 14} M45 ${y} L44 ${y + 13} M52 ${y - 1} L51 ${y + 14} M27 ${y + 11} L57 ${y + 2}`, 3)).join('')
    + l('M31 68 L30 80 M38 67 L37 80', 3)) + o(66, 74, 10, R, 2.6) + l('M61 71 Q66 67 71 71 M62 76 L70 76 M66 70 L66 80', 1.8, W),
  red_thread: turn(18, s('M27 14 Q50 7 73 14 L73 23 Q50 30 27 23 Z', W) + f('M54 11 Q66 11 71 15 L71 22 Q62 26 54 26 Z', G) + s('M31 25 Q50 32 69 25 L69 75 Q50 82 31 75 Z', R)
    + f('M56 30 L68 27 L68 75 L56 79 Z', '#7d1a18') + [34, 42, 50, 58, 66].map((y) => l(`M32 ${y} Q50 ${y + 8} 68 ${y - 1}`, 1.9)).join('') + l('M36 34 L36 70', 2.2, '#ff9a80')
    + s('M27 77 Q50 85 73 77 L73 86 Q50 94 27 86 Z', W) + f('M54 81 Q66 80 72 78 L72 85 Q62 90 54 90 Z', G)) + l('M69 68 Q88 66 84 80 Q80 90 93 92', 5) + l('M69 68 Q88 66 84 80 Q80 90 93 92', 2.4, R),
  warden_bell: s('M42 14 Q43 5 50 5 Q58 5 58 14 L55 18 L45 18 Z', B) + o(50, 88, 7, D) + s('M50 15 Q69 17 71 42 Q72 64 88 78 Q50 92 12 78 Q28 64 29 42 Q31 17 50 15 Z', D)
    + f('M36 26 Q31 38 32 52 Q30 66 22 76 L31 79 Q38 62 37 46 Q37 32 43 21 Z', W) + s('M12 78 Q50 92 88 78 L86 71 Q50 84 14 71 Z', B, 2.6) + f('M60 80 Q78 77 85 73 L86 78 Q74 83 60 85 Z', BD)
    + l('M58 82 L62 68 L54 60 L62 47 L57 38', 5.4) + l('M58 82 L62 68 L54 60 L62 47 L57 38', 2.2, W) + l('M30 34 Q50 40 70 34', 1.8, G),
  wolf_fang: s('M60 9 Q80 10 84 27 Q86 44 69 60 Q48 80 13 92 Q36 68 40 46 Q42 22 60 9 Z', W) + f('M78 16 Q86 34 70 54 Q50 76 22 88 Q56 62 66 40 Q72 26 78 16 Z', G) + f('M83 30 Q82 46 66 60 Q50 74 30 83 Q64 58 74 38 Z', K)
    + s('M58 7 Q78 4 88 22 L84 34 Q76 24 66 28 Q58 22 47 27 Q50 14 58 7 Z', K) + l('M60 12 Q72 10 80 20', 2.2, W) + l('M44 34 Q60 40 78 40', 4) + l('M44 34 Q60 40 78 40', 1.8, R),
  drowned_rosary: l(`M${beads.map((p) => p.map((v) => v.toFixed(1)).join(' ')).join(' L')} Z`, 2) + beads.map((p, i) => o(p[0], p[1], 5.4, i % 4 === 2 ? '#2f7f78' : i % 2 ? W : D, 2.2) + `<circle cx="${p[0] - 1.6}" cy="${p[1] - 1.8}" r="1.3" fill="${W}"/>`).join('')
    + s('M46 66 L54 66 L54 73 L63 73 L63 80 L54 80 L54 96 L46 96 L46 80 L37 80 L37 73 L46 73 Z', W) + f('M51 67 L53 67 L53 74 L62 74 L62 79 L53 79 L53 95 L51 95 Z', G)
    + l('M22 48 Q14 60 20 70 Q24 78 18 88', 5) + l('M22 48 Q14 60 20 70 Q24 78 18 88', 2.4, '#4d8f5f') + l('M77 50 Q86 62 79 74', 5) + l('M77 50 Q86 62 79 74', 2.4, '#4d8f5f'),
  bell_bronze: s('M22 22 L40 12 L52 20 L66 10 Q76 36 76 54 Q78 68 90 80 L70 88 L58 80 L44 90 L14 80 Q24 60 22 22 Z', B) + f('M66 12 Q75 36 75 54 Q77 68 88 79 L70 86 L60 79 Q68 50 58 17 Z', BD)
    + f('M27 27 L38 18 Q34 48 27 74 L19 77 Q28 54 27 27 Z', '#f3cf83') + s('M14 80 L44 90 L58 80 L70 88 L90 80 L86 72 L70 79 L58 71 L44 81 L18 72 Z', BD, 2.4) + l('M44 28 L48 42 L41 52 L47 64', 2.4) + l('M26 40 Q46 47 72 40', 2),
  broken_blade: turn(45, s('M43 58 L43 24 L49 14 L51 26 L56 17 L57 58 Z', W) + f('M50 28 L52 27 L55 20 L56 57 L50 57 Z', G) + l('M50 30 L50 56', 1.6) + s('M28 57 Q50 52 72 57 L70 65 Q50 61 30 65 Z', D) + l('M33 60 Q46 57 58 58', 1.8, W)
    + s('M45 64 L55 64 L55 86 L45 86 Z', R) + l('M45 70 L55 67 M45 76 L55 73 M45 82 L55 79', 2) + o(50, 91, 6.4, B)) + turn(30, s('M70 10 L79 6 L77 22 L71 28 Z', W, 2.6)),
  choir_fork: turn(38, s('M31 8 Q37 4 41 9 L41 42 Q42 50 50 50 Q58 50 59 42 L59 9 Q63 4 69 8 L69 44 Q68 57 56 60 L55 80 Q62 84 59 92 Q54 97 50 92 Q46 97 41 92 Q38 84 45 80 L44 60 Q32 57 31 44 Z', W)
    + f('M63 9 L67 9 L67 44 Q66 55 54 58 L53 88 L50 90 L50 56 Q63 54 63 42 Z', G) + f('M34 14 L36 14 L36 28 L34 26 Z M52 62 L54 62 L54 78 L52 76 Z', K) + l('M37 20 L37 40', 1.6) + l('M44 66 L55 64 M44 71 L55 69', 2.4, R)),
  rook_feather: s('M88 6 Q92 30 74 50 Q58 68 32 76 L26 78 Q22 58 38 38 Q56 14 88 6 Z', K) + f('M84 11 Q60 18 43 40 Q31 56 31 71 Q46 52 56 40 Q70 24 84 11 Z', '#3b4568') + f('M84 11 Q62 18 46 38 Q38 48 35 58 Q50 36 84 11 Z', W)
    + l('M86 9 Q58 34 40 60 Q24 80 9 94', 4.6) + l('M86 9 Q58 34 40 60 Q24 80 9 94', 2, W) + l('M80 38 L64 36 M72 50 L55 48 M58 62 L44 60', 2.6, '#7d2a2c') + l('M80 38 L66 37 M72 50 L57 49 M58 62 L46 61', 1.2, G),
  ember_glass: glow(s('M46 5 L68 24 L76 58 L52 95 L28 70 L24 34 Z', O)) + f('M46 9 L50 36 L30 40 L27 35 Z', Y) + f('M50 36 L66 25 L73 57 L54 62 Z', '#c43a14') + f('M30 42 L50 37 L54 62 L51 90 L31 68 Z', '#f05a18') + f('M54 62 L73 58 L53 91 Z', '#6d1712')
    + l('M46 8 L50 36 L27 36 M50 36 L67 25 M50 36 L54 62 L74 58 M54 62 L52 92 M54 62 L30 70', 1.8) + f('M34 46 L44 43 L46 56 L38 64 Z', '#fff0b8') + s('M80 74 L90 82 L82 92 L74 84 Z', O, 2.4),
  lung_pipe: s('M20 60 Q12 80 30 88 Q52 96 74 88 Q90 80 80 60 Q66 46 50 52 Q34 46 20 60 Z', '#8e2f33') + f('M80 62 Q88 78 72 86 Q54 92 40 90 Q66 84 66 54 Q74 54 80 62 Z', '#4c1420') + l('M50 54 L50 80 M42 60 Q34 66 32 76 M58 60 Q66 66 68 76', 2.2) + f('M25 64 Q30 57 37 57 Q28 64 25 76 Q21 70 25 64 Z', '#e79a8c')
    + [[24, 22, -12], [44, 6, 0], [64, 16, 12]].map(([x, y, a]) => turn(a, s(`M${x} ${y} L${x + 12} ${y} L${x + 11} 56 L${x + 1} 56 Z`, W) + f(`M${x + 7} ${y + 2} L${x + 11} ${y + 2} L${x + 10} 55 L${x + 7} 55 Z`, G) + f(`M${x + 2.5} ${y + 14} h7 v5 h-7 Z`, K) + s(`M${x - 2} ${y - 3} h16 v6 h-16 Z`, B, 2.4), x + 6, 56)).join(''),
  cinder_vial: glow(s('M41 28 L41 40 Q20 50 21 70 Q23 92 50 93 Q77 92 79 70 Q80 50 59 40 L59 28 Z', '#5a2016')) + f('M25 66 Q38 60 50 66 Q62 72 75 65 Q77 88 50 90 Q23 88 25 66 Z', O) + f('M34 76 Q44 70 52 76 Q60 80 66 76 Q62 87 50 87 Q38 87 34 76 Z', Y)
    + f('M50 34 Q56 46 50 54 Q44 60 50 66 Q60 58 60 48 Q58 40 50 34 Z', O, 0.85) + f('M29 60 Q33 48 43 45 Q35 53 34 66 Z', W, 0.95) + l('M72 60 Q75 70 70 79', 2, '#ffd9a0') + s('M37 22 L63 22 L63 31 L37 31 Z', G) + s('M42 8 L58 8 L57 22 L43 22 Z', '#8a5a34') + l('M46 11 L46 18', 1.6, W) + l('M38 36 Q50 41 62 36', 2.6, R),
  wolf_pelt: s('M50 6 L58 12 L64 6 L66 20 L76 26 L94 22 L88 38 L76 42 L77 60 L92 74 L82 82 L68 74 L58 80 L54 96 L48 96 L44 80 L32 74 L18 82 L8 74 L23 60 L24 42 L12 38 L6 22 L24 26 L34 20 L36 6 L42 12 Z', G)
    + f('M52 12 L58 14 L63 9 L64 22 L75 29 L90 26 L85 36 L73 40 L75 61 L88 74 L81 79 L68 71 L56 78 L52 92 Q62 50 52 12 Z', D) + f('M27 32 L36 26 L32 46 L36 60 L28 66 L30 48 Z M12 28 L20 30 L22 36 Z', W)
    + l('M44 34 L42 42 M50 40 L49 50 M43 52 L42 60 M56 34 L57 42 M50 60 L50 70 M36 44 L35 50', 2.2) + f('M41 17 L46 20 L42 22 Z M59 17 L54 20 L58 22 Z', K) + s('M46 24 L54 24 L50 29 Z', K, 1.5),
  crown_shard: turn(-12, s('M10 64 L15 24 L32 48 L44 8 L58 44 L64 50 L56 57 L67 64 L57 71 L62 80 Q36 88 13 81 Z', B) + f('M44 12 L57 45 L62 50 L54 57 L64 64 L55 71 L59 79 Q50 82 42 82 Q54 48 44 12 Z', BD) + f('M18 32 L31 53 L26 61 L14 62 Z M43 22 L45 42 L37 50 Z', '#ffe4a0')
    + l('M12 65 Q34 73 52 67', 2.6) + l('M13 76 Q36 82 56 76', 2) + o(15, 22, 4.8, W, 2.4) + o(44, 7, 5.2, W, 2.4) + s('M30 57 L39 53 L47 59 L40 69 L31 66 Z', R, 2.6) + f('M34 58 L39 56 L40 60 L35 63 Z', '#ffb3a0')) + s('M78 58 L88 62 L84 72 L76 68 Z', B, 2.4),
  ember_glass_blade: turn(45, glow(s('M50 2 L60 18 L58 66 L42 66 L40 18 Z', O)) + f('M50 6 L50 64 L43 64 L42 19 Z', Y) + f('M50 6 L58 19 L57 64 L50 64 Z', '#c43a14') + l('M50 5 L50 64 M41 26 L50 32 L59 24 M42 46 L50 52 L58 44', 1.8) + f('M45 24 L48 26 L48 44 L45 42 Z', '#fff0b8') + s('M40 66 L60 66 L57 73 L43 73 Z', D) + s('M45 73 L55 73 L54 95 L46 95 Z', W) + l('M45 79 L55 76 M45 85 L55 82 M46 91 L54 88', 2.4)),
  ballad_breaker: turn(42, s('M46 38 L54 38 L54 92 L46 92 Z', D) + l('M46 58 L54 54 M46 64 L54 60 M46 70 L54 66 M46 76 L54 72', 2.4, R) + o(50, 94, 5.4, B, 2.6) + s('M20 6 L30 2 L70 2 L80 6 L82 34 L74 42 L26 42 L18 34 Z', K) + f('M24 9 L31 6 L45 6 L42 18 L33 20 L30 36 L23 32 Z', W) + f('M50 6 L68 6 L66 14 L54 13 Z', '#4a4a55')
    + l('M76 8 L78 32 M71 38 L56 38', 2, G) + glow(l('M60 38 L56 28 L64 22 L58 13 M56 28 L46 25', 3, R)) + s('M41 40 L59 40 L57 48 L43 48 Z', B, 2.6)),
  copper_nails: at(30, 52, 1.05, turn(-28, nail(C, CD), 0, 0)) + at(70, 50, 1.05, turn(24, nail(C, CD), 0, 0)) + at(50, 56, 1.2, nail(C, CD)),
  iron_rivets: at(28, 34, 1.05, turn(-24, rivet, 0, 0)) + at(72, 36, 1.05, turn(26, rivet, 0, 0)) + at(50, 62, 1.25, rivet),
  ember_studs: at(30, 34, 1.3, stud) + at(71, 38, 1.3, stud) + at(49, 71, 1.5, stud),
};

async function main() {
  const args = process.argv.slice(2);
  const out = (args.find((a) => a.startsWith('--out=')) || `--out=${path.join(__dirname, '..', 'game', 'art')}`).slice(6);
  const ids = args.filter((a) => !a.startsWith('--'));
  fs.mkdirSync(out, { recursive: true });
  const { chromium } = require('playwright');
  const browser = await chromium.launch();
  const page = await browser.newPage();
  for (const id of ids.length ? ids : Object.keys(ICONS)) {
    if (!ICONS[id]) throw new Error(`no drawing for ${id}`);
    const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="768" height="768" viewBox="-7 -7 114 114"><defs>
      <filter id="rough" x="-10%" y="-10%" width="120%" height="120%"><feTurbulence type="fractalNoise" baseFrequency="0.11" numOctaves="3" seed="${id.length}"/><feDisplacementMap in="SourceGraphic" scale="2.6" xChannelSelector="R" yChannelSelector="G"/></filter>
      <filter id="glow" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="3"/></filter></defs><g filter="url(#rough)">${ICONS[id]}</g></svg>`;
    // Halved step by step, so the thin ink lines stay clean at 96 px.
    const b64 = await page.evaluate(async ([src, q]) => {
      const img = new Image();
      img.src = 'data:image/svg+xml;base64,' + btoa(src);
      await img.decode();
      let from = img;
      let cv;
      for (const n of [768, 384, 192, 96]) {
        cv = document.createElement('canvas');
        cv.width = cv.height = n;
        const g = cv.getContext('2d');
        g.imageSmoothingQuality = 'high';
        g.drawImage(from, 0, 0, n, n);
        from = cv;
      }
      return cv.toDataURL('image/webp', q).split(',')[1];
    }, [svg, 0.72]);
    const to = path.join(out, `icon_${id}.webp`);
    fs.writeFileSync(to, Buffer.from(b64, 'base64'));
    // The bows came when the core pack was nearly full: Pillow presses their edges too, which a canvas cannot (half the size).
    if (id.endsWith('_bow')) {
      require('child_process').execFileSync('python3', ['-c', 'import sys; from PIL import Image; f = sys.argv[1]; i = Image.open(f); i.load(); i.save(f, "WEBP", quality=40, alpha_quality=30, method=6)', to]);
    }
    console.log(`${to}  ${fs.statSync(to).size} bytes`);
  }
  await browser.close();
}

main().catch((e) => { console.error(e); process.exit(1); });
