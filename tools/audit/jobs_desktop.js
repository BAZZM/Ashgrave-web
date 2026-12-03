// Desktop group: run with --set=desktop --vp=1920x1080 --scale=1 --prefix=desktop-1920- (and 817x645, desktop-817-).
const AT = (x, z) => `--shot=/tmp/none.png --shot-when=pvp --at=${x},${z}`;
exports.JOBS = [
  ['01-village-play', AT(0, 36), 'chunks', 1500],
  ['02-greywood-play', AT(-110, 30), 'chunks', 1500],
  ['03-duel-stance', '--autoplay=idle --wild=bandit', 'ms:16000', 0],
  ['04-duel-strike', '--autoplay=idle --wild=bandit', 'ms:19000', 0],
  ['05-result-victory', '--shot=/tmp/none.png --shot-when=result --wild=thrall', 'ms:75000', 500],
  ['06-map', AT(0, 36), 'chunks', 1500, '', 'KeyM'],
  ['07-bag', AT(0, 36), 'chunks', 1500, '', 'KeyI'],
];
