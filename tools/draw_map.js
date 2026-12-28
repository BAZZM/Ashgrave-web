#!/usr/bin/env node
// The mapmaker's doodles for the land's map (game/scripts/map_notes.gd): ink line and watercolour, drawn in code as SVG,
// rendered by Chromium into one sheet of 5 by 5 squares, art/map_doodles.webp, which the page streams when the map is
// first opened. Our own work: no licence to track. The order here is map_notes.gd's CELLS.
//   node tools/draw_map.js             writes art/map_doodles.webp
//   node tools/draw_map.js --out=FILE  writes it there instead (.png for a look), on paper with --paper
'use strict';
const fs = require('fs');
const path = require('path');

const K = '#0d0f1a', R = '#c8392a', B = '#c99236', V = '#5d6f9c', P = '#4f7a5c', S = '#7a869c', W = '#fbf6e8', J = '#35b892', O = '#e08a3c', PK = '#d98f8a', L = '#a58bb8', Y = '#e6c65a', BR = '#8a6238';
// w: a wash of colour, laid a little off the line; l: ink line; k: solid ink; p: paper white under it all.
const w = (d, c, a = 0.85) => ['w', `<path d="${d}" fill="${c}" opacity="${a}"/>`];
const l = (d, n = 2.1, c = K) => ['l', `<path d="${d}" fill="none" stroke="${c}" stroke-width="${n}" stroke-linecap="round" stroke-linejoin="round"/>`];
const k = (d, c = K) => ['l', `<path d="${d}" fill="${c}"/>`];
const p = (d) => ['p', `<path d="${d}" fill="${W}" opacity="0.92"/>`];
const c = (x, y, r) => `M${x - r} ${y} a${r} ${r} 0 1 0 ${2 * r} 0 a${r} ${r} 0 1 0 ${-2 * r} 0 Z`;
const dot = (x, y, r = 1.7) => k(c(x, y, r));
/** A shape: paper, wash and line of the same path. */
const s = (d, col, n = 2.2, a = 0.85) => [p(d), w(d, col, a), l(d, n)];
const zed = (x, y, q) => l(`M${x} ${y} l${q} 0 l${-q} ${q * 1.1} l${q} 0`, q > 6 ? 2.4 : 1.8);
const move = (x, y, q, list) => list.map(([t, body]) => [t, `<g transform="translate(${x} ${y}) scale(${q})">${body}</g>`]);

const pudding = (x, y, q) => move(x, y, q, [
  ...s('M-20 12 Q-22 -16 0 -18 Q22 -16 20 12 Q0 20 -20 12 Z', BR), ...s('M-19 -4 Q-15 -19 0 -20 Q15 -19 19 -4 Q15 2 12 -3 Q8 7 3 -1 Q-2 6 -7 -2 Q-12 5 -19 -4 Z', W, 2.2, 1),
  k(c(0, -23, 3.4), R), l('M1 -26 Q4 -32 9 -32', 1.8), dot(-9, 6, 1.6), dot(4, 9, 1.6), dot(11, 4, 1.6)]);
const man = (x, hgt, tilt) => [...s(`M${x - 6} 84 L${x - 5} ${84 - hgt} L${x - 15} ${82 - hgt} L${x - 15 + tilt} ${74 - hgt} L${x - 5} ${75 - hgt} L${x - 4} ${64 - hgt} Q${x} ${60 - hgt} ${x + 4} ${64 - hgt} L${x + 5} ${75 - hgt} L${x + 15 - tilt} ${74 - hgt} L${x + 15} ${82 - hgt} L${x + 5} ${84 - hgt} L${x + 6} 84 Z`, S),
  dot(x - 2, 69 - hgt, 1.1), dot(x + 2, 69 - hgt, 1.1), l(`M${x - 2} ${73 - hgt} l4 0`, 1.2)];

const CELLS = {
  teeth: [...s('M12 40 Q50 14 88 40 Q92 66 50 80 Q8 66 12 40 Z', R), ...['M22 40 L34 34 L35 52 L24 54 Z', 'M37 33 L49 31 L49 53 L38 54 Z', 'M52 31 L64 34 L62 52 L52 53 Z', 'M67 35 L78 41 L74 53 L65 52 Z', 'M30 64 L41 60 L43 72 L36 70 Z', 'M45 60 L57 60 L56 74 L46 74 Z', 'M60 60 L70 62 L65 71 L59 72 Z'].flatMap((d) => s(d, '#ece3c8', 1.8, 1)),
    l('M10 34 Q4 40 8 48 M90 34 Q96 40 92 48', 2)],
  lighthouse: [...s('M40 84 L44 36 L58 36 L63 84 Z', W, 2.2, 1), w('M42 66 L61 66 L62 77 L41 77 Z', R), w('M44 46 L59 46 L60 56 L43 56 Z', R), ...s('M42 36 L42 24 L60 24 L60 36 Z', Y), ...s('M38 24 L51 12 L64 24 Z', R), w('M38 27 L6 14 L6 40 L38 33 Z', Y, 0.5), w('M64 27 L96 14 L96 40 L64 33 Z', Y, 0.5), l('M38 27 L8 16 M38 33 L8 39 M64 27 L94 16 M64 33 L94 39', 1.2),
    ...s('M10 88 L20 62 L30 88 Z', P), ...s('M70 90 L81 60 L92 90 Z', P), l('M46 84 Q51 72 56 84', 2)],
  soup: [...s('M12 48 Q16 82 50 84 Q84 82 88 48 Z', V), ...s('M12 48 Q50 34 88 48 Q50 62 12 48 Z', P), w('M26 47 Q50 40 74 48 Q50 54 26 47 Z', Y, 0.45), dot(38, 48, 2.2), dot(58, 50, 2.6), dot(50, 45, 1.6), l('M66 46 Q84 26 92 12', 4.6), l('M66 46 Q84 26 92 12', 2, B), l('M30 34 Q24 26 31 19 Q37 12 31 5 M46 32 Q40 24 47 17 Q53 10 47 3', 2.1), l('M22 60 Q50 72 78 60', 1.4)],
  dragon: [...s('M18 70 Q4 58 16 42 Q34 22 60 28 Q88 34 90 58 Q88 80 58 80 L30 80 Q22 78 18 70 Z', R), ...s('M10 74 Q8 60 24 58 Q40 58 42 70 Q42 80 28 82 Q12 82 10 74 Z', R), w('M34 40 Q56 30 76 44 Q62 40 50 48 Q40 44 34 40 Z', O, 0.8), l('M18 69 Q21 72 25 69 M12 77 Q18 79 24 78', 1.8), dot(13, 73, 1.2), ...s('M26 58 L24 46 L33 56 Z', B, 1.8), ...s('M36 60 L40 48 L43 62 Z', B, 1.8),
    ...s('M50 28 L54 16 L60 28 L67 18 L70 31 L79 24 L80 38 L89 34 L88 48', B, 2), ...s('M46 58 Q60 38 82 52 Q72 54 72 62 Q64 58 62 66 Q54 58 46 58 Z', '#a02a22', 2), l('M58 80 Q80 84 92 74 Q98 66 92 62', 2.4), zed(12, 34, 9), zed(24, 20, 7), zed(33, 9, 5)],
  bungalow: [...s('M20 84 L20 52 L80 52 L80 84 Z', W, 2.2, 1), ...s('M12 54 L28 32 L72 32 L88 54 Z', V), l('M22 44 L80 44 M30 33 L24 52 M44 33 L42 52 M58 33 L60 52 M70 33 L77 52', 1.2), ...s('M44 84 L44 62 Q50 56 56 62 L56 84 Z', R), dot(53, 74, 1.4), ...s('M26 60 L38 60 L38 72 L26 72 Z', Y, 1.8), l('M32 60 L32 72 M26 66 L38 66', 1.3), ...s('M62 60 L74 60 L74 72 L62 72 Z', Y, 1.8), l('M68 60 L68 72 M62 66 L74 66', 1.3), ...s('M34 31 L31 12 L41 22 L50 8 L59 22 L69 12 L66 31 Z', Y), k(c(50, 25, 2.6), R), k(c(40, 26, 1.7), R), k(c(60, 26, 1.7), R), l('M8 85 Q50 81 93 86', 2)],
  greenhouse: [...s('M16 82 L16 46 L50 20 L84 46 L84 82 Z', '#9fd0c4', 2.4, 0.6), l('M50 20 L50 82 M33 33 L33 82 M67 33 L67 82 M16 46 L84 46 M16 64 L84 64', 1.5), ...[[26, 72], [42, 56], [58, 72], [74, 56]].flatMap(([x, y]) => [...s(c(x, y, 5.6), R, 1.8), l(`M${x - 3} ${y - 5} L${x} ${y - 8} L${x + 3} ${y - 5}`, 1.8, P)]), l('M8 84 Q50 80 94 84', 2), l('M22 78 Q30 66 26 60 M58 80 Q64 66 74 62', 1.4, P)],
  garlic: [...s('M50 22 Q54 36 70 44 Q86 56 76 74 Q64 86 50 84 Q36 86 24 74 Q14 56 30 44 Q46 36 50 22 Z', W, 2.4, 1), w('M52 40 Q74 50 72 70 Q64 82 52 82 Q64 62 52 40 Z', L, 0.5), l('M50 38 Q34 54 40 82 M50 38 Q66 54 60 82', 1.6), l('M50 24 Q48 12 54 6', 3), ...s('M50 34 Q34 20 22 30 Q26 42 48 36 Z', R, 2), ...s('M52 34 Q68 20 80 30 Q74 42 53 36 Z', R, 2), ...s('M46 31 L55 31 L55 39 L46 39 Z', R, 1.8), l('M42 86 L40 92 M50 86 L50 93 M58 86 L61 92', 1.5)],
  three: [...man(20, 36, 0), ...man(50, 46, 2), ...man(80, 32, -1), l('M6 86 Q50 82 95 87', 2), ...s('M84 20 a9 9 0 1 0 0.1 0 Z', W, 1.8, 1), l('M84 29 L84 23 M84 29 L88 31', 1.6)],
  cow: [...s('M18 44 Q16 30 32 32 L74 30 Q88 30 88 46 L87 60 L84 84 L77 84 L75 64 L42 66 L40 84 L33 84 L31 64 Q20 62 18 44 Z', W, 2.4, 1), k('M44 32 Q58 30 60 40 Q56 52 46 48 Q40 40 44 32 Z'), k('M72 40 Q84 38 86 52 Q78 58 70 52 Z'), ...s('M6 40 Q4 26 16 24 Q30 24 28 40 Q26 54 16 54 Q6 54 6 40 Z', W, 2.4, 1), w('M8 46 Q16 40 26 46 Q24 54 16 54 Q9 54 8 46 Z', PK), dot(12, 36, 1.8), dot(21, 36, 1.8), dot(13, 48, 1.2), dot(20, 48, 1.2), l('M8 26 Q2 22 4 15 M24 25 Q30 21 28 14', 2.4), l('M88 40 Q97 48 92 64', 2), k('M90 63 L95 64 L92 71 Z'), w('M54 64 Q62 74 70 64 Z', PK), l('M54 65 Q62 76 70 64', 1.6),
    ...move(52, 82, 0.8, [...s('M-5 6 L-5 -8 L-1 -8 L-1 6 Z', P, 1.4), ...s(c(-3, -11, 3), W, 1.4, 1)]), l('M60 90 L95 90', 1.4)],
  puddle: [...s('M10 66 Q14 52 40 54 Q66 48 86 58 Q98 70 78 80 Q44 90 20 82 Q6 76 10 66 Z', V), w('M24 66 Q44 58 70 64 Q50 70 24 66 Z', W, 0.6), ...['M26 60 L30 68 L34 60 Z', 'M36 59 L40 68 L45 59 Z', 'M47 58 L52 68 L57 58 Z', 'M59 58 L64 67 L69 59 Z', 'M70 60 L74 68 L79 61 Z', 'M30 80 L34 73 L39 81 Z', 'M43 82 L48 74 L53 82 Z', 'M57 82 L62 73 L67 81 Z'].flatMap((d) => s(d, W, 1.5, 1)), ...s('M52 8 L66 8 L64 32 Q74 36 78 42 L52 42 Z', BR), w('M52 8 L66 8 L65 16 L52 16 Z', R), l('M52 16 L65 16 M50 45 L79 45', 2), l('M44 20 Q38 26 42 32 M88 30 Q93 36 88 42', 1.5)],
  neighbour: [...s('M26 44 Q24 12 50 12 Q76 12 74 44 Z', '#dba985'), k('M26 34 Q26 8 50 8 Q75 8 74 32 Q66 20 50 21 Q34 20 26 34 Z'), dot(41, 34, 2.4), dot(60, 34, 2.4), l('M35 28 Q41 24 46 28 M55 28 Q60 24 66 28', 2), ...s('M46 36 Q51 50 56 36', '#c98f6c', 1.8), ...s('M4 46 L96 46 L96 88 L4 88 Z', '#cfd2cc'), l('M4 60 L96 60 M4 74 L96 74 M22 46 L22 60 M46 46 L46 60 M72 46 L72 60 M12 60 L12 74 M34 60 L34 74 M60 60 L60 74 M84 60 L84 74 M24 74 L24 88 M50 74 L50 88 M76 74 L76 88', 1.5), ...[14, 20, 26, 71, 77, 83].flatMap((x) => s(`M${x - 3} 54 Q${x - 4} 42 ${x} 42 Q${x + 4} 42 ${x + 3} 54 Z`, '#dba985', 1.6))],
  mushrooms: [...s('M34 86 Q38 66 36 50 L52 50 Q52 68 56 86 Z', W, 2.2, 1), ...s('M12 52 Q14 20 44 20 Q74 20 76 52 Q44 60 12 52 Z', R), ...[[28, 38, 5], [46, 30, 6], [62, 42, 5]].flatMap(([x, y, r]) => s(c(x, y, r), W, 1.6, 1)), ...s('M70 88 Q73 76 71 66 L82 66 Q82 78 85 88 Z', W, 2, 1), ...s('M58 68 Q60 50 76 50 Q93 50 95 68 Q76 74 58 68 Z', O), ...s(c(72, 60, 3), W, 1.4, 1), ...s(c(84, 62, 3), W, 1.4, 1), ...s('M14 88 Q16 80 15 74 L22 74 L24 88 Z', W, 1.8, 1), ...s('M7 75 Q9 64 18 64 Q28 64 29 75 Q18 79 7 75 Z', B), l('M4 89 Q50 85 97 90', 2), l('M38 62 Q44 65 50 62', 1.3)],
  fog: [w('M4 46 Q10 26 30 30 Q40 14 58 24 Q78 16 84 34 Q98 42 92 58 Q92 76 70 74 Q54 86 38 76 Q14 82 10 64 Q2 58 4 46 Z', S, 0.6), l('M8 44 Q14 28 30 31 Q40 15 58 25 Q78 17 84 35 M92 42 Q97 60 82 70 M66 76 Q50 84 38 76 Q20 80 12 68', 2), l('M22 48 Q30 44 38 48 M62 60 Q72 56 82 60 M24 64 Q32 60 42 64', 1.6), ...s('M36 50 Q42 42 49 50 Q42 57 36 50 Z', Y, 1.8), ...s('M55 50 Q62 42 68 50 Q62 57 55 50 Z', Y, 1.8), k('M42.5 45.5 L44 50 L42.5 54.5 L41 50 Z'), k('M61.5 45.5 L63 50 L61.5 54.5 L60 50 Z')],
  puddings: [...pudding(26, 66, 1.0), ...pudding(76, 64, 0.95), ...pudding(51, 46, 1.15), l('M3 86 Q50 92 97 85', 2.2)],
  edge: [...s('M2 48 L52 46 Q60 46 60 54 L58 96 L40 90 L30 96 L2 90 Z', V), l('M8 56 Q14 53 20 56 M28 55 Q34 52 40 55 M46 62 L46 84 M53 58 L52 88 M36 70 L36 86 M12 68 Q18 65 24 68', 1.6), ...move(58, 36, 1, [...['M-24 0 L16 0 L8 12 L-16 12 Z'].flatMap((d) => s(d, BR, 2)), l('M-6 0 L-6 -28', 2.2), ...s('M-4 -26 Q14 -20 12 -5 L-4 -4 Z', W, 2, 1), w('M-4 -20 L10 -17 L12 -10 L-4 -11 Z', R), k('M-6 -28 L-16 -25 L-6 -21 Z', R)]).map(([t, b]) => [t, `<g transform="rotate(24 58 40)">${b}</g>`]), l('M74 60 Q82 58 86 66 M70 72 Q80 72 82 82', 1.7), ...s('M84 76 L88 88 M88 72 L93 82', K, 2)],
  serpent: [...s('M12 70 Q8 40 24 30 Q24 18 38 18 Q52 20 50 32 Q46 40 36 38 Q30 48 32 70 Z', P), ...s('M40 70 Q42 46 54 46 Q66 46 68 70 L60 70 Q58 56 54 56 Q50 56 49 70 Z', P), ...s('M72 70 Q74 54 82 54 Q90 54 91 70 L85 70 Q84 63 82 63 Q79 63 79 70 Z', P), w('M20 66 Q18 46 28 36 Q26 50 27 68 Z', Y, 0.6), dot(38, 26, 2.2), l('M48 32 Q44 34 40 33 M50 30 Q58 32 60 28', 1.8), ...s('M24 30 L16 24 L24 22 L20 12 L32 19 Z', R, 1.8), ...s('M28 14 L46 12 L46 17 L28 19 Z', K, 1.4, 1), ...s('M31 13 L32 3 L43 2 L44 12 Z', K, 1.4, 1), w('M31.5 9 L43.5 8 L44 12 L31 13 Z', R, 1), l('M4 72 Q12 66 20 72 Q28 78 36 72 Q44 66 52 72 Q60 78 68 72 Q76 66 84 72 Q90 76 96 72 M14 82 Q22 77 30 82 M56 83 Q64 78 72 83', 2)],
  herring: [...s('M8 50 Q28 26 60 40 L70 48 L88 34 L84 50 L90 66 L70 54 Q34 76 8 50 Z', '#aebfd6'), w('M14 48 Q30 34 58 43 Q36 44 14 48 Z', V, 0.8), ...s('M36 36 Q46 24 54 36 Z', V, 1.8), ...s(c(22, 47, 5), W, 1.8, 1), dot(23, 47, 2), l('M22 52 Q20 62 14 66', 1.4), l('M34 40 Q39 50 34 60 M42 44 Q45 50 42 56 M50 45 Q53 50 50 55', 1.4), l('M9 51 Q14 55 18 54', 1.6), ...s('M12 34 L26 28 L29 33 L15 39 Z', K, 1.4, 1), ...s('M14 32 L11 20 L20 16 L25 28 Z', K, 1.4, 1)],
  compass: [w(c(50, 50, 40), Y, 0.35), l(c(50, 50, 40), 2.4), l(c(50, 50, 35), 1.2), ...[45, 135, 225, 315].map((a) => ['l', `<g transform="rotate(${a} 50 50)"><path d="M50 22 L55 45 L50 50 L45 45 Z" fill="${S}" stroke="${K}" stroke-width="1.6"/></g>`]), ...[0, 90, 180, 270].flatMap((a) => [['l', `<g transform="rotate(${a} 50 50)"><path d="M50 8 L57 43 L50 50 Z" fill="${a ? K : R}" stroke="${K}" stroke-width="1.8"/><path d="M50 8 L43 43 L50 50 Z" fill="${W}" stroke="${K}" stroke-width="1.8"/></g>`]]), ...s(c(50, 50, 6), Y, 2), dot(48, 49, 1), dot(52, 49, 1), l('M47.5 52 Q50 54.4 52.5 52', 1.2)],
  wind: [...s('M44 70 Q22 78 14 62 Q2 52 14 40 Q16 24 34 28 Q48 14 62 28 Q78 30 74 46 Q78 60 66 66 Q56 76 44 70 Z', '#c4cddf', 2.2, 0.8), ...s('M66 44 Q80 40 80 50 Q80 58 66 56 Z', PK, 1.8), l('M83 48 Q92 44 98 47 M84 52 Q92 54 98 52 M82 56 Q88 62 95 62', 1.8), dot(56, 42, 2.2), l('M50 35 Q56 31 62 35', 2), w(c(56, 54, 6), PK, 0.8), l('M24 40 Q32 36 34 44 Q32 50 27 47 M38 30 Q44 34 42 40', 1.7), l('M56 48 Q60 48 60 44', 1.4)],
  midnight: [...s('M50 4 Q63 18 65 40 L65 82 Q64 94 58 96 L42 96 Q36 94 35 82 L35 40 Q37 18 50 4 Z', '#39425f', 2.4, 1), w('M50 12 Q59 22 60 42 L60 84 L40 84 L40 42 Q41 22 50 12 Z', '#8c6a45', 0.95), l('M44 26 L44 84 M50 14 L50 30 M56 26 L56 84', 1), ...s('M41 50 L59 50 L59 68 L41 68 Z', V, 1.8, 1), l('M41 59 L59 59 M45 50 L45 68 M55 50 L55 68', 1.1), ...s(c(50, 36, 6.5), W, 1.8, 1), k(c(50, 36, 3), R), ...s('M40 80 L30 86 L26 78 Z', W, 1.4, 1), l('M18 24 Q24 20 28 26 Q32 20 38 24 M70 14 Q76 10 80 16 Q84 10 90 14 M74 66 Q79 62 82 67 Q86 62 91 66', 1.8)],
  cross: [l('M20 22 Q48 46 80 80', 8, R), l('M80 20 Q54 48 22 82', 8, R), l('M22 20 Q44 38 60 56', 2, '#8a1f18')],
  lump: [...s('M6 74 Q4 58 22 56 Q34 34 62 38 Q86 44 90 68 L98 62 L99 76 L90 80 Q46 86 14 82 Q7 80 6 74 Z', S), w('M24 60 Q44 48 74 60 Q50 60 24 60 Z', W, 0.5), l('M14 66 Q17 69 21 66', 1.8), k('M7 68 Q10 65 12 69 Z'), l('M8 74 Q14 77 20 75 M4 78 L-2 80 M4 80 L0 84', 1.4), ...s('M40 74 Q36 86 48 86 Q52 80 50 72', S, 1.8), zed(24, 38, 10), zed(38, 22, 8), zed(49, 9, 6)],
};

/** The title's banner fills three squares, 300 by 100: a cloth-backed scroll with room for lines the game writes. */
const BANNER = [...s('M4 30 L34 22 L34 78 L4 88 L14 58 Z', R), ...s('M296 30 L266 22 L266 78 L296 88 L286 58 Z', R), ...s('M22 14 Q150 4 278 14 L280 82 Q150 94 20 82 Z', '#f6edd2', 2.6, 1), l('M30 20 Q150 11 270 20 M29 77 Q150 88 271 77', 1.2, R), ...s(c(24, 48, 5), B, 1.8, 1), ...s(c(276, 48, 5), B, 1.8, 1)];

async function main() {
  const args = process.argv.slice(2);
  const out = (args.find((a) => a.startsWith('--out=')) || `--out=${path.join(__dirname, '..', 'art', 'map_doodles.webp')}`).slice(6);
  const px = 1000;
  const cell = (list, x, y) => `<g transform="translate(${x + 5} ${y + 5}) scale(0.9)">${['p', 'w', 'l'].map((t) => `<g filter="url(#${t})">${list.filter((q) => q[0] === t).map((q) => q[1]).join('')}</g>`).join('')}</g>`;
  // Shapes that lie over others keep their order: each run of paper, wash and line is a group of its own.
  const stack = (list, x, y) => {
    const runs = [];
    let rank = 9;
    for (const q of list) {
      const n = 'pwl'.indexOf(q[0]);
      if (n < rank) runs.push([]);
      rank = n;
      runs[runs.length - 1].push(q);
    }
    return runs.map((r) => cell(r, x, y)).join('');
  };
  const names = Object.keys(CELLS);
  const body = names.map((n, i) => stack(CELLS[n], (i % 5) * 100, Math.floor(i / 5) * 100)).join('') + stack(BANNER, 200, 400);
  if (names.length !== 22) throw new Error(`${names.length} doodles: the banner stands in squares 22 to 24`);
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${px * 2}" height="${px * 2}" viewBox="0 0 500 500"><defs>
    <filter id="l" filterUnits="userSpaceOnUse" x="-10" y="-10" width="320" height="120"><feTurbulence type="fractalNoise" baseFrequency="0.09" numOctaves="3" seed="4"/><feDisplacementMap in="SourceGraphic" scale="2.4" xChannelSelector="R" yChannelSelector="G"/></filter>
    <filter id="p" filterUnits="userSpaceOnUse" x="-10" y="-10" width="320" height="120"><feTurbulence type="fractalNoise" baseFrequency="0.09" numOctaves="3" seed="4"/><feDisplacementMap in="SourceGraphic" scale="2.4" xChannelSelector="R" yChannelSelector="G"/></filter>
    <filter id="w" filterUnits="userSpaceOnUse" x="-10" y="-10" width="320" height="120"><feTurbulence type="fractalNoise" baseFrequency="0.05" numOctaves="4" seed="9" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="4.5" xChannelSelector="R" yChannelSelector="B" result="d"/>
      <feColorMatrix in="n" type="matrix" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 -2.1 0 0 1.95" result="m"/><feComposite in="d" in2="m" operator="in"/></filter></defs>${args.includes('--paper') ? '<rect width="500" height="500" fill="#BCC68C"/>' : ''}${body}</svg>`;
  const { chromium } = require('playwright');
  const browser = await chromium.launch();
  const page = await browser.newPage();
  const b64 = await page.evaluate(async ([src, n, type]) => {
    const img = new Image();
    img.src = 'data:image/svg+xml;base64,' + btoa(src);
    await img.decode();
    const cv = document.createElement('canvas');
    cv.width = cv.height = n;
    const g = cv.getContext('2d');
    g.imageSmoothingQuality = 'high';
    g.drawImage(img, 0, 0, n, n);
    return cv.toDataURL(type, 0.6).split(',')[1];
  }, [svg, px, out.endsWith('.png') ? 'image/png' : 'image/webp']);
  fs.writeFileSync(out, Buffer.from(b64, 'base64'));
  console.log(`${out}  ${fs.statSync(out).size} bytes\n${names.join(' ')}`);
  await browser.close();
}

main().catch((e) => { console.error(e); process.exit(1); });
