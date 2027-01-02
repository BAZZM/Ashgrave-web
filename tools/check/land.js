'use strict';

module.exports = function register({ errorNotes, scenario, waitUntil }) {
  scenario('delf', 'the Delf: every ledge is reached by its own jump, the walkway holds, the cache opens once, a drop from a ledge opens a fight with the foe off balance', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^DELF done/;
    await c.start(ctx.base, ['--autoplay=gather', '--delf-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^DELF done/), 120);
    const notes = errorNotes([c]);
    if (r !== 'ok') { notes.push(`no DELF done within 120s (${r})`); return { ok: false, notes }; }
    const rows = c.lines.filter((l) => /^DELF \w+ ok=/.test(l));
    notes.push(...rows);
    return { ok: rows.length === 12 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  // The cities' two notice boards (board_bot.gd, docs/CITIES.md), on the Act 2 test save.
  scenario('board', 'the notice boards of Toffley and Saltcote: each is walked to and read, every city quest on offer is on it with its giver and town, a tap or the keyboard sends the ember trail to the one picked, and the story takes it back', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^BOARD done/;
    await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--board-test', '--start=act2'], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), 240);
    const notes = errorNotes([c]);
    notes.push(...c.lines.filter((l) => /^BOARD /.test(l)));
    if (r !== 'ok') notes.push(`no BOARD done within 240s (${r})`);
    return { ok: !!c.find(/^BOARD done: 19 ok, 0 FAIL$/) && c.errors.length === 0, notes };
  });

  // The high places after the Delf: [check, what it is, its moves, where the camera is asked from (view_bot.gd: x0,z0,x1,z1,step,top)].
  for (const [id, what, moves, at] of [
    ['canopy', 'the lookout in Gibbet Wood', 12, '-172,-80,-114,-34,2,18'],
    ['crown', "the King's keep in Kingsrubble", 11, '156,-242,206,-192,2,21'],
    ['mire', 'the drowned hamlet in Mirefen', 13, '-208,118,-152,160,2,18'],
    ['cinder', 'the Cinder Stair in the Ashlands', 13, '20,-228,76,-176,2,18'],
    ['prove', 'the Proving Ground in the Pale Acres', 13, '2,-84,50,-40,1,15'],
    ['brim', 'the rock towers of Brimstone Rocks (the Crow Road, the rope bridge, the Needle, roads and places)', 49, '500,-44,584,36,3,20'],
    ['cove', "Malhollow (Gordle Scar's ledges, the cliff that cannot be walked up, the stair, roads and places)", 26, '420,-186,480,-126,1.5,26'],
  ]) {
    scenario(id, `${what}: every ledge is reached by its own jump, the ways across hold, the cache opens once, a drop opens a fight, and the camera sees the hero up there`, async (ctx) => {
      const word = id.toUpperCase();
      const relay = await ctx.newRelay();
      const c = await ctx.client('bot');
      c.stopRe = new RegExp(`^${word} done`);
      await c.start(ctx.base, ['--autoplay=gather', '--delf-test', `--${id}`], [relay.url]);
      const r = await waitUntil([c], () => c.find(c.stopRe), 120);
      const notes = errorNotes([c]);
      const rows = c.lines.filter((l) => new RegExp(`^${word} \\w+ ok=`).test(l));
      notes.push(...(r === 'ok' ? rows : [`no ${word} done within 120s (${r})`]));
      const v = await ctx.client('view');
      v.stopRe = /^VIEW done/;
      await v.start(ctx.base, ['--autoplay=gather', '--quality=full', `--view-test=${at}`], [relay.url]);
      const s = await waitUntil([v], () => v.find(/^VIEW done/), 120);
      const m = /views=(\d+) hid=(\d+) lens=(\d+)/.exec(v.find(/^VIEW done/) || '');
      notes.push(...errorNotes([v]), m ? m[0] : `no VIEW done (${s})`);
      const seen = !!m && +m[1] > 500 && +m[2] <= m[1] * 0.02 && +m[3] === 0;
      return { ok: rows.length === moves && rows.every((l) => / ok=true/.test(l)) && seen && c.errors.length + v.errors.length === 0, notes };
    });
  }

  // Who lives at the top of each climb (overworld_high.gd, high_bot.gd): six to find, seven quests, two feats.
  scenario('high', 'the nine who live at the top of the climbs (six in the old land; a cow, a goat and a snail in the east) are drawn and in reach up there, and their eleven quests play: a fall from the nest counts only to the grass, three jumps turn the weathercock, each takes what it asked for, and the tea party needs all six; townsfolk tell a rumour of each once, and it is listed for the scroll until the creature is met', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^HIGH done/;
    await c.start(ctx.base, ['--autoplay=gather', '--quality=full', '--delf-test', '--high'], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), 260);
    const rows = c.lines.filter((l) => /^HIGH \w+ ok=/.test(l));
    const notes = [...errorNotes([c]), ...(r === 'ok' ? rows : [`no HIGH done within 260s (${r})`, ...rows])];
    return { ok: rows.length === 25 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  // Howarth Edge has no climb: its test is the lanterns, the mist and the ghost's walk home (edge_bot.gd, docs/HOWARTH.md).
  scenario('edge', 'Howarth Edge: every lantern lights and stays lit, the lit way is unbroken and the mist lies off it, Cath waits, follows, is lost in the dark, found again and seen to the window, and the roads and places are reached', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^EDGE done/;
    await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--edge-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), 240);
    const notes = errorNotes([c]);
    const rows = c.lines.filter((l) => /^EDGE \w+ ok=/.test(l));
    notes.push(...(r === 'ok' ? rows : [`no EDGE done within 240s (${r})`]));
    return { ok: r === 'ok' && rows.length === 36 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  // The lamp trees of the country roads (elflamp_bot.gd, docs/ELFLAMPS.md).
  scenario('elflamps', 'the elflamps: every tree by the twelve roads can be stood at with its road clear, a sign is drawn with keys, swipes and the stick, a wrong stroke begins it again, a lit one is saved, pays Sorcery and keeps foes off, a whole road pays once and all of them pay for the lot', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^ELF done/;
    await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--elf-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), 240);
    const notes = errorNotes([c]);
    const rows = c.lines.filter((l) => /^ELF \w+ ok=/.test(l));
    notes.push(...(r === 'ok' ? rows : [`no ELF done within 240s (${r})`]));
    return { ok: r === 'ok' && rows.length === 14 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  // Height in a clan's camp (walk_bot.gd): stone walls first, then iron-bound ones, which stand higher and have a third stair.
  scenario('walk', "a clan camp's height: the stairs, the fighting step behind timber, stone and iron-bound walls, the wall's top and the watchtower's steps are climbed, the step is walked under, a sword does not reach up it, and it falls with its wall", async (ctx) => {
    const relay = await ctx.newRelay();
    const notes = [];
    let ok = true;
    for (const [wall, moves] of [['palisade', 12], ['rampart', 13], ['bastion', 14]]) {
      const c = await ctx.client(wall);
      c.stopRe = /^WALK (done|fail)/;
      await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--walk', `--walk-wall=${wall}`], [relay.url]);
      const r = await waitUntil([c], () => c.find(c.stopRe), 120);
      const rows = c.lines.filter((l) => /^WALK \w+ ok=/.test(l));
      notes.push(...errorNotes([c]), ...(r === 'ok' ? rows.map((l) => `${wall}: ${l}`) : [`${wall}: no WALK done within 120s (${r})`]), ...c.lines.filter((l) => /^WALK fail/.test(l)));
      ok = ok && r === 'ok' && rows.length === moves && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0;
    }
    return { ok, notes };
  });

  // The Three Nabs have no climb either: the test is the fell race (nab_bot.gd, docs/NABS.md).
  scenario('nab', 'the Three Nabs: every hill is walked up, a bog slows a runner, a cairn out of turn and a stopped clock count for nothing, the round is run mark by mark and won against Dot with the best time kept and Agility paid, the Long Round is started at its post, stopped by an early clock and run by the road with its seven marks in any order, and the road and places are reached', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^NAB done/;
    await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--nab-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), 480);
    const notes = errorNotes([c]);
    const rows = c.lines.filter((l) => /^NAB \w+ ok=/.test(l));
    notes.push(...(r === 'ok' ? rows : [`no NAB done within 480s (${r})`]));
    return { ok: r === 'ok' && rows.length === 34 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  const SEA_ROWS = { a: 17, b: 14, c: 23, d: 15, e: 9, f: 14 };  // the rows each part must say
  async function seaParts(ctx, parts) {  // two robots at once, each playing its part (sea_bot.gd, docs/NINJA_CRUISER.md)
    const notes = [];
    let ok = true;
    await Promise.all(parts.map(async (part) => {
      const relay = await ctx.newRelay();
      const c = await ctx.client(part);
      c.stopRe = /^SEAT done/;
      await c.start(ctx.base, ['--autoplay=gather', '--delf-test', `--sea-test=${part}`], [relay.url]);
      const r = await waitUntil([c], () => c.find(c.stopRe), 240);
      const rows = c.lines.filter((l) => /^SEAT \w+ ok=/.test(l));
      notes.push(...errorNotes([c]), ...rows.map((l) => `${part}: ${l}`), ...(r === 'ok' ? [] : [`${part}: no SEAT done within 240s (${r})`]));
      ok = ok && r === 'ok' && rows.length === SEA_ROWS[part] && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0;
    }));
    return { ok, notes };
  }
  // One More Hour.
  scenario('sea', 'the ninja cruiser Midnight: Peg\'s boat waits for her word and rows both ways, the stair and deck are walked, a fall overboard ends back aboard, two notes blow away and the third is read, no griffin moves before the Captain\'s order, all seven go over the side inside the hour and fly back when it runs out, the kite is missed and then caught, the hat takes its garlic, the family goes ashore, and the ship is let go of far away and stands again', (ctx) => seaParts(ctx, ['a', 'b']));
  // Something for Derek and The Long Way Down; In Broad Daylight.
  scenario('sea-wings', 'the griffins forgive and the rival comes: a line pulled too soon or too late catches nothing, seven herring feed seven griffins with Derek last, he is ridden through the nine hoops, the castle, the water and the edge of his air turn him, he lands on the deck and on the quay and comes to a whistle; the Illumination\'s rockets send him home at the third hit, herring silences all four racks, her deck is ground to land and fight on, her captain is beaten, the lamps go out when asked, and Little Alan comes home', (ctx) => seaParts(ctx, ['c', 'd']));
  // The King of Nowt; Eight Sleeves; the hoops' board.
  scenario('sea-wool', 'the king who tells the sea to stop and the kraken who is knitting: no wave comes before he asks, pressing at air or too soon does nothing, three wet feet begin it again, seven waves sent back leave the ball of wool and its thread over the water; a stranger\'s hoop time comes over the relay onto the ship\'s board in its place and one no griffin could fly is left off; Derek lands on the wool barge, a wrong colour only begins the row again, eight sleeves are knitted, the jumper gets its badge, the ship\'s dragon its hat, and Derek flies home', (ctx) => seaParts(ctx, ['e', 'f']));

  // The fell races' times board between players who never meet: one leaves times with the relay (a retained message) and
  // closes the game; the next opens it afterwards and must find them chalked up from the relay alone.
  scenario('nab-board', 'the fell races\' times board: one player leaves their best times with the relay and goes, a second arrives later and finds them on the board in the right places beside their own and the inn\'s runners, a time no one could run is left off, the heard times are kept in the save, and the board\'s other page lists this week\'s times alone', async (ctx) => {
    const relay = await ctx.newRelay();
    const notes = [];
    const rows = [];
    for (const who of ['a', 'b']) {
      const c = await ctx.client(who);
      c.stopRe = /^NAB done/;
      await c.start(ctx.base, ['--autoplay=gather', '--delf-test', `--nab-board=${who}`], [relay.url]);
      const r = await waitUntil([c], () => c.find(c.stopRe), 150);
      notes.push(...errorNotes([c]));
      const got = c.lines.filter((l) => /^NAB \w+ ok=/.test(l));
      rows.push(...got);
      notes.push(...(r === 'ok' ? got : [`${who}: no NAB done within 150s (${r})`]));
      if (c.errors.length) rows.push('error');
      await c.close();
    }
    return { ok: rows.length === 10 && rows.every((l) => / ok=true/.test(l)), notes };
  });

  // The wayside oddities of the four far areas (docs/WAYSIDE.md), desktop tier.
  scenario('way', 'the wayside oddities: each of the twelve sites stands on reachable ground and is offered at E, every run of talk goes to its end and pays, the kettle boils only once the hero has walked off, the letter is carried from the postman to the letterbox and back, the cheese is let go and caught, the ninth stone falls for a fidget and stands for stillness, the hopscotch sends a wrong square back to one, the crow takes only the right stone, and the tally of eleven pays once', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('full');
    c.quality = 'full';
    c.stopRe = /^WAY done/;
    await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--way-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), 200);
    const notes = errorNotes([c]);
    const rows = c.lines.filter((l) => /^WAY \w+ ok=/.test(l));
    notes.push(...(r === 'ok' ? rows : [`no WAY done within 320s (${r})`]));
    return { ok: r === 'ok' && rows.length === 33 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  scenario('way-by', 'the byways (the older east\'s oddities): each site stands on reachable ground, the hat is lost to a sprint and carried home at a run, the ducks take a casting vote only from a side, the bush is found three times in three places, the queue is lost by stepping out and won by waiting, the well pays back and shuts, the fingerpost is stopped wrong and then right, and the sums paid are right; then the old land\'s six: a snail bet lost and won, the badger behind the hero three times, the frogs\' hymn trodden wrong and right, the candle lost to the wind and kept, the door walked through shut and open, the cloud herded into its fold', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('full');
    c.quality = 'full';
    c.stopRe = /^BY done/;
    await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--way-by-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), 330);
    const notes = errorNotes([c]);
    const rows = c.lines.filter((l) => /^BY \w+ ok=/.test(l));
    notes.push(...(r === 'ok' ? rows : [`no BY done within 330s (${r})`]));
    return { ok: r === 'ok' && rows.length === 45 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  scenario('way-folk', 'the people at the regions\' own buildings: all eighteen stand on reachable ground, the ten talkers talk, and each of the eight odd jobs is played wrong and then right (crows crept up on and run at, pots pulled raw, late and ripe, the eel followed, the pose fidgeted and held, the wedges found, tea to the wrong guest and the right ones, the sword\'s edge gone cold and whetted, the lantern miscounted and answered), and the sums paid are right; and one leaves when a home takes the ground', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('full');
    c.quality = 'full';
    c.stopRe = /^FOLK done/;
    await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--way-folk-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), 330);
    const notes = errorNotes([c]);
    const rows = c.lines.filter((l) => /^FOLK \w+ ok=/.test(l));
    notes.push(...(r === 'ok' ? rows : [...rows.slice(-6), `no FOLK done within 330s (${r})`]));
    return { ok: r === 'ok' && rows.length === 63 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  // The land's playthings (game/land/play.gd, docs/PLAYTHINGS.md): each has a robot game/scripts/play_<name>_bot.gd that prints
  // "PLAY <check> ok=true|false ..." for each check, "PLAY done: N" at the end (N: how many checks it made).
  for (const [name, what, robot = name, part = ''] of [  // (robot, part: one robot's work in two checks)
    ['feet', 'the feel of the feet: a jump just off an edge and one pressed just before landing are made, a tapped Space makes the whole jump and the whole second jump, a ledge just out of reach is pulled up onto and one too high is not, a heavy landing at a run rolls, and the second jump is learnt from its scroll'],
    ['loose', 'things that move when touched: kicked, rolled, bounced off walls, floated, broken by a dash and put back'],
    ['ropes', 'the ropes down from the high places: taken hold of, slid down to the end, let go of half way, and none can be ridden up'],
    ['drums', 'the bouncing drums: thrown up by a landing, higher on the beat, and their course is run'],
    ['stones', 'the Slippy Stones: stones that sink and slip underfoot, crossed by keeping moving, a dunking for standing still'],
    ['hours', 'the land keeps hours: the light at the game\'s first hour is exactly what it was and no hour is black, every one of the townsfolk with a job is where the clock says and never in a wall, six figures at most and all given back far off, lamps, stalls and cat by the hour, a word with one of them, and the bench passes the time to dawn or dusk and gives nothing else'],
    ['weather', 'each region\'s own weather: the clock gives every region its own and everybody the same, each of the twelve comes with a tell, fills and goes, and leaves what it leaves; the wedding is scared off, the mist hides the hero, fish bite in the rain, and a page hides it all'],
    ['doings', 'the nine happenings: each is announced once, ends if left alone and comes again, is done wrong and then right, twice over, and what it leaves stands there, is of use and is there after the save is read again'],
    ['hidden', 'the Quiet Lot: twelve hideouts, each gone at wrongly and then rightly, walked into, its page read and paid for once, kept by the save, and the clan sat down to tea when all are read'],
    ['travel', 'the six people on the roads: each is where the clock says on a road that is clear all the way, and gone at the wrong hour; is helped wrongly and then rightly with the real movement; pays once and knows the hero after'],
    ['calls', 'what is heard from where it is: every kind of place calls to a hero in earshot, from its own spot and not again at once, and not to one out of it; an axe is quiet at night and a hideout once it is found; and the birds: let a quiet hero come near, all go up at a near one, and are never in a town'],
    ['gates', 'each hall\'s own entrance: every door is built, walked to from the nearest road, asks for what is lacked, shows its seals and goes when far', 'gates', 'halls'],
    ['rings', 'the ground of the great fights: every ring is clear inside, walked into, leaves the duel\'s camera a view, and changes when its boss is beaten; and beside every quest foe of the open land E fights it, whatever there is to read there', 'gates', 'rings'],
    ['roads', 'the roads\' own things: every threshold stands on its road with the way clear, every arm of every fingerpost points along its road and says how far it is, the milestones count down to Ballusbag, and a tall mark is in sight of each'],
  ]) scenario(`play-${name}`, what, async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('full');
    c.quality = 'full';
    c.stopRe = /^PLAY done/;
    await c.start(ctx.base, ['--autoplay=gather', '--delf-test', `--play=${robot}`, `--live=${robot}`, ...(part ? [`--play-part=${part}`] : [])], [relay.url]);
    const wait = name === 'doings' ? 480 : 240;
    const r = await waitUntil([c], () => c.find(c.stopRe), wait);
    const notes = errorNotes([c]);
    const rows = c.lines.filter((l) => /^PLAY \w+ ok=/.test(l));
    const m = /^PLAY done: (\d+)/.exec(c.find(c.stopRe) || '');
    notes.push(...rows, ...(r === 'ok' ? [] : [`no PLAY done within ${wait}s (${r})`]));
    return { ok: r === 'ok' && !!m && rows.length > 0 && rows.length === Number(m[1]) && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  // Places where the camera once stood in a wall, a stall, a gate post or a crag. A single rock may still pass before the hero.
};
