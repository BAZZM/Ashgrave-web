# Ashgrave Act 3: A Keeper

> **17 Dec 2026, retuned.** Foe levels and quest rewards were reset to the gameplay thread's scale (PR 89): abbess 13, raider 15, precentor 19, gaz 20, king 22, Jamsheed's last duel 20; `a2_bell` pays 250 garlic, blade and guard XP; `a3_raid` 300, `a3_glass` and `a3_ledger` 350, `a3_rite` 400, `a3_court` 600, in blade, guard and vitality XP (no slaying XP); an item already owned pays 200 garlic. Where a block below differs, `game/data/` is right.

This is the text of Act 3 exactly as built: `game/data/quests_act3.json` (eight quests, lore, barks, idle lines)
and `a2_bell` in `game/data/quests_act2.json`. It follows `docs/story/ACT2.md` in layout and
`docs/STORY_BIBLE.md` section 9 in schema, and it is written to `docs/story/ACT3_PLAN.md` (the rulings put to the
owner on 16 Dec 2026) and to sections 0 to 2 of `docs/story/REVIEW_S3.md`. Every JSON block below is copied from
the data file by a script, so the two cannot disagree.

**What the act does.** The premise is who pays for the warmth. The night the letter is settled, the Quiet Choir
take a lit child from Ballusbag (`a3_taken`). Before anybody can follow, the Ashborn raid the square for the
hearth's coal (`a3_raid`), and the man who takes it turns out to be a child the vale itself once walked out past
the stones (`a3_glass`). At Crown's Ruin the Choir's rite is stopped half done and the old king rises, the
brothers' father, still asking for his ore (`a3_rite`). Jamsheed reads who paid for his hunts (`a3_ledger`). Wren
asks, at the hearth and in front of the elder, for the hand her flood needs (`a3_sluice`). The heir faces Ansel
(`a3_court`), and afterwards walks round the vale and hears what the ending cost the people who were kept warm
(`a3_after`). Nothing is asked after the duel: the consequences come from flags already written.

**Voice.** Hobb, Tyler, Kayleigh, Ketch, Gaz, Jamsheed, Dunn and the Unburied King speak broad northern, 160
characters a line, and may swear. Maren, Wren, Brannoc, Oswin, Tam, Nan, Isolde and the villagers keep the dry
voice: no contractions, no dashes. The Drowned Abbess speaks as the brief has her. The Precentor never speaks: his
barks are captions of the Choir's hum, and Tyler talks for him. Captions on reach, kill and win steps are plain; a
caption may quote what is said at that moment, in single quotes.

## 1. Order of play

|#|id|Name|Giver|Opens when|Reads|Writes|
|---|---|---|---|---|---|---|
|0|`a2_bell`|The Drowned Bell|Sister Wren|`a2_flood` done|`side_hexer`|reward flag `sluice_key=1`|
|1|`a3_taken`|The Lit Child|starts itself|`a2_letter` done|`cast_glowy`, `a2_letter`| |
|2|`a3_raid`|Hold the Square|starts itself|`a3_taken` done|`cast_bells`, `cast_beds`| |
|3|`a3_glass`|Cindermouth|Elder Maren|`a3_raid` done|`gaz`|`gaz` (the duel)|
|4|`a3_rite`|The Last Verse|starts itself|`a3_glass` done|`cast_hush`, `gaz`, `a2_ending`| |
|5|`a3_ledger`|Paid in Full|starts itself|`a3_rite` done|`cast_page`, `jam`|`jam` (the duel)|
|6|`a3_sluice`|A Hand on the Sluice|Sister Wren|`a3_rite` and `a2_bell` done|`side_hexer`, `a2_letter`, `a2_rune`, `loop`|`a3_sluice`|
|7|`a3_court`|A Keeper|starts itself|`a3_rite` done|`ending`, `a3_sluice`|`ending` (the duel)|
|8|`a3_after`|Who Pays|starts itself|`a3_court` done and an ending taken|`ending`, `a3_sluice`|reward `cinders`|

`order` runs 300 to 390 (`a2_bell` is 245). The hard order is 1, 2, 3, 4; after `a3_rite` the ledger, the sluice
and the court are open together and may be done in any order, or the sluice not at all. Foes: Drowned Abbess 28,
Ashborn Raider 36, Big Gaz 44, Precentor 42, Unburied King 48 (the boss lane's first guess).

## 2. The quests

### 2.0 `a2_bell`: The Drowned Bell (Act 2)

The full block is in `ACT2.md` section 2.6. It closes Act 2's flood line: the sluice key lies with the Drowned
Abbess, Wren's old teacher, in the sunk chapel in Mirefen; `a2_flood`'s finish now says so and still ends on "I am
not ready". The offer is Wren giving that up ("I am tired of saying it"), in three variants on `side_hexer`. It
pays the flag `sluice_key=1`, which Wren's idle line reads, and `a3_sluice` requires the quest.

### 2.1 `a3_taken`: The Lit Child

```json
{
  "a3_taken": {
    "name": "The Lit Child",
    "act": 3,
    "order": 300,
    "giver": "hobb",
    "auto": true,
    "requires": [
      "quest:a2_letter"
    ],
    "steps": [
      {
        "do": "talk",
        "to": "hobb",
        "text": "Old Hobb is shouting by the barrows in Ballusbag. Go and hear him.",
        "track": "Speak to Old Hobb",
        "say": [
          "Kayleigh's gone. Little gobby lass, coat too big for her. Bed's cold, door's on the latch, and there's red thread tied round the knocker.",
          "Quiet Choir, that. Come in the night and never woke a dog. Her mam's sat on the step wi' the thread in her fist and she'll not let go of it.",
          {
            "if": [
              [
                "flag:cast_glowy=tell",
                "She's lit, that bairn, and the elder knew, 'cause tha told him. Go and ask where his bloody watch were. I'd ask mesen, but I'd swing for him."
              ],
              [
                "flag:cast_glowy=secret",
                "She's lit, pet. Her mam kept it shut and so did I. Elder never knew. Somebody's to tell him now, and I'd sooner it were thee."
              ]
            ],
            "else": "She's lit, pet. Wrists like a lantern since she were four. Her mam kept it shut and so did I. I've just told the elder. He's gone a funny colour."
          }
        ]
      },
      {
        "do": "talk",
        "to": "elder",
        "text": "Go to Elder Maren by the hearth. Kayleigh, a lit child, has been taken.",
        "track": "Speak to Elder Maren",
        "say": [
          {
            "if": [
              [
                "flag:cast_glowy=tell",
                "You told me she was lit. I stood in her mother's door and said nothing, and I set no watch. I did not wish to be seen counting her."
              ],
              [
                "flag:cast_glowy=secret",
                "Lit. And you knew it. No, do not answer. A child of my own vale hid her wrists from me, and you helped her, and she was right to ask."
              ]
            ],
            "else": "Hobb has told me. A lit child, forty paces from my hearth. I have counted heirs for two hundred years, and I did not count her."
          },
          "The Quiet Choir sing to the old king at Kingsrubble. They have wanted blood of our line for an age. They could not carry you. They could carry her.",
          {
            "if": [
              [
                "flag:a2_letter=keep",
                "You came down with paper you would not give me, and now a child is gone. I do not say the two are joined. I count them together."
              ]
            ],
            "else": "I heard 'Send no one after me' at last. The next thing to leave this vale is a child, taken. I am being taught something, and slowly."
          }
        ]
      }
    ],
    "finish": [
      "Listen. That is not one of Ketch's bells. Something is on the north road with fire in its teeth, and it wants what is in this cage. Stand by the hearth."
    ],
    "reward": {
      "gold": 80,
      "xp": {
        "vitality": 120
      }
    },
    "journal": "The Quiet Choir took Kayleigh, a lit child, from Ballusbag in the night. Before you could follow, raiders came."
  }
}
```

Trigger: starts itself when `a2_letter` is done. Hobb's third box and Maren's first are keyed on `cast_glowy`:
`tell`, Maren knew she was lit and set no watch; `secret`, he learns it now, from the player; unset, Hobb has told
him. Maren's third box is keyed on `a2_letter` (`keep` against the rest). The finish is one box, Maren's, and it
hands straight to the raid. Kayleigh is hidden from this quest's start until `a3_rite` is done (engine, `npc_show`).
Pays 80 garlic and vitality XP.

### 2.2 `a3_raid`: Hold the Square

```json
{
  "a3_raid": {
    "name": "Hold the Square",
    "act": 3,
    "order": 310,
    "giver": "hobb",
    "auto": true,
    "requires": [
      "quest:a3_taken"
    ],
    "steps": [
      {
        "do": "kill",
        "foes": [
          "raider"
        ],
        "need": 3,
        "text": "Ashborn raiders are in the square, after the hearth's coal. Put 3 down.",
        "track": "Defeat 3 Ashborn Raiders",
        "say": [
          {
            "if": [
              [
                "flag:cast_bells=light",
                "Ketch's braziers burned along the barrows all through it. The dead stood at the edge of their light and came no nearer."
              ],
              [
                "flag:cast_bells=dark",
                "The braziers are dark. Thralls have come up off the Pale Acres and stand among the fighting, hands out to the hearth."
              ]
            ],
            "else": "The last raider falls across the hearthstone. Out on the Pale Acres a brazier bell is still ringing."
          },
          "The iron cage over the hearth hangs open. One coal is gone, and a very large man is running north with it."
        ]
      },
      {
        "do": "talk",
        "to": "hobb",
        "text": "Speak to Old Hobb by the hearth in Ballusbag.",
        "track": "Speak to Old Hobb",
        "say": [
          "That were Big Gaz Cindermouth. Ashborn. Had a coal out the cage wi' his bare hand, never flinched, and legged it for the Glass Fields.",
          {
            "if": [
              [
                "flag:cast_bells=dark",
                "And the dead come up, pet. Right in the square, hands to the hearth, while we scrapped round 'em. Ketch wanted to know what they're after. Now he knows."
              ],
              [
                "flag:cast_bells=light",
                "Ketch's braziers held, mind. Not one dead un past the barrows. First time in me life I've been glad of that bloody bell."
              ]
            ],
            "else": ""
          },
          {
            "if": [
              [
                "flag:cast_beds=mine",
                "Three Ashborn for the barrows. I've laid 'em in next to thine. Thy name in chalk one side, three nameless bastards t'other. Rough company, pet."
              ],
              [
                "flag:cast_beds=last",
                "Three Ashborn for the barrows. I've laid 'em next to the last un. Thirty heirs and never a body, then three turn up at once and none of 'em ours."
              ]
            ],
            "else": "Three Ashborn for the barrows. All them beds I dug for thy lot, and the first bodies in 'em are raiders. Bloody typical."
          }
        ]
      }
    ],
    "finish": [
      "Elder's stood at that cage countin' coals, like countin' ever fetched owt back. Go on. He'll have a job for thee. He always has."
    ],
    "reward": {
      "gold": 120,
      "xp": {
        "slaying": 200
      }
    },
    "journal": "Big Gaz Cindermouth's raiders took a coal from the hearth and ran north. Hobb buried the first bodies of his life."
  }
}
```

Trigger: starts itself when `a3_taken` is done. Three `raider` by the hearth. The kill caption and Hobb's second
box are keyed on `cast_bells`: `light`, Ketch's braziers held the dead at the barrows; `dark`, the dead came up
into the square with their hands to the hearth, and Hobb says so; unset, a neutral caption and no second box.
Hobb's third box is keyed on `cast_beds`: the raiders are the first bodies he has ever had for the heirs' barrows,
and he lays them next to the player's chalked name (`mine`) or the last heir's (`last`). Finish: Hobb. Pays 120
garlic and slaying XP.

### 2.3 `a3_glass`: Cindermouth

```json
{
  "a3_glass": {
    "name": "Cindermouth",
    "act": 3,
    "order": 320,
    "giver": "elder",
    "requires": [
      "quest:a3_raid"
    ],
    "offer": [
      "One coal is gone from the cage. I carried that fire down the hill in my two hands. Nothing has been taken from it since.",
      "Hobb gives the thief a name. Gaz. I knew a child of that name once, in this vale. I would like it not to be the same one.",
      "He has run for the Glass Fields, north in the Ashlands. Bring the coal home. Bring me word of who carried it."
    ],
    "accept": "I will bring it home.",
    "decline": "Not yet.",
    "steps": [
      {
        "do": "reach",
        "place": "glass",
        "text": "Follow Big Gaz north to the Glass Fields in the Ashlands.",
        "track": "Go to the Glass Fields",
        "say": [
          "Gaz sits on a dune of black glass with the coal in his bare palm. It does not burn him. Under the soot, his wrists are lit."
        ]
      },
      {
        "do": "kill",
        "foes": [
          "gaz"
        ],
        "need": 1,
        "text": "Take the hearth's coal back from Big Gaz Cindermouth.",
        "track": "Defeat Big Gaz Cindermouth",
        "say": [
          {
            "if": [
              [
                "flag:gaz=spare",
                "'Seven, I were. Wrists come up bright and they walked us out past the stones. Ballusbag. Aye. I know the road.'"
              ],
              [
                "flag:gaz=kill",
                "He holds the coal out to you as he falls. 'Tell 'em the lad from the bottom house fetched it back. ...Nah. Tell 'em nowt.'"
              ]
            ],
            "else": "The coal lies on the black glass where he dropped it. It is warm, and it has not gone out."
          }
        ]
      },
      {
        "do": "talk",
        "to": "elder",
        "text": "Bring word of the coal to Elder Maren by the hearth.",
        "track": "Return to Elder Maren",
        "say": [
          {
            "if": [
              [
                "flag:gaz=spare",
                "He was here an hour before you. He put the coal back in the cage with his own hand, and asked Hobb whether the bottom house still stood."
              ]
            ],
            "else": "The coal has come home in your hand, and nobody with it. So. That is twice this vale has put him out."
          },
          "The same Gaz. Born here. At seven his wrists showed, and the dead came to his window at night, and the vale walked him out past the stones."
        ]
      }
    ],
    "finish": [
      "I did not order it. I did not stop it. I wrote him down as lost, which is a kind of counting. Kayleigh's mother hid her child from that. Not from the Choir.",
      {
        "if": [
          [
            "flag:gaz=spare",
            "He has gone on to Kingsrubble ahead of you. He says no more bairns get walked out of here. A boy by the altar talks for the Choir. Begin with him."
          ]
        ],
        "else": "The coal is home. The child is not. A boy stands by the altar in Kingsrubble and talks for the Choir's master. Begin with him."
      }
    ],
    "reward": {
      "gold": 150,
      "xp": {
        "slaying": 250
      }
    },
    "journal": {
      "if": [
        [
          "flag:gaz=spare",
          "Gaz was born in Ballusbag and walked out as a lit child. Spared, he carried the hearth's coal home himself."
        ]
      ],
      "else": "Gaz was born in Ballusbag and walked out as a lit child. The coal came home in your hand, and nobody with it."
    }
  }
}
```

Trigger: talk to Maren with `a3_raid` done. Reach `glass`, beat `gaz` (the duel offers Spare and writes `gaz`),
talk to Maren. The turn is in three places so that it is earned and not announced: Maren's second offer box (he
knew a child of that name and hopes it is not the same one), the reach caption (the coal does not burn him; his
wrists are lit), and Maren's last lines (the vale walked him out at seven; Maren did not order it and did not stop
it). The kill caption, Maren's first box, the last finish box and the journal are keyed on `gaz`: spared, he
carries the coal home himself and goes on to Kingsrubble; killed, the coal comes back alone, "twice this vale has
put him out". Pays 150 garlic and slaying XP.

### 2.4 `a3_rite`: The Last Verse

```json
{
  "a3_rite": {
    "name": "The Last Verse",
    "act": 3,
    "order": 330,
    "giver": "tyler",
    "auto": true,
    "requires": [
      "quest:a3_glass"
    ],
    "steps": [
      {
        "do": "talk",
        "to": "tyler",
        "text": "Find Tyler, who speaks for the Choir, by the broken altar in Kingsrubble.",
        "track": "Speak to Tyler",
        "say": {
          "if": [
            [
              "flag:cast_hush=back",
              [
                "Been listenin', like you said. It's tonight. Throne hall, past the altar. He's got the lass and a bowl, and he's hummin' while he sharpens.",
                "He says the king only wants a drop to wake up. He says. He's not been right about owt yet. She's called him a wazzock twice. To his face."
              ]
            ],
            [
              "flag:cast_hush=vale",
              [
                "I legged it, like you said. Got as far as the bridge and come back. Don't look at us. I saw 'em carry her in. She bit one.",
                "It's tonight, I think. Dunno the hour, I were hid in a barrel. Throne hall, past the altar. Go now, yeah? I'm not brave. I'm just here."
              ]
            ]
          ],
          "else": [
            "He says the king's wakin' and you're invited. He says... sod what he says. They've got a little lass in there, and a bowl.",
            "I'm Tyler. I do his talkin'. I'm not doin' this bit. Throne hall, past the altar, tonight. I never said owt, yeah?"
          ]
        }
      },
      {
        "do": "reach",
        "place": "throne",
        "text": "Go to the throne hall of Crown's Ruin, past the altar in Kingsrubble.",
        "track": "Go to Crown's Ruin",
        "say": [
          "Red thread runs pillar to pillar. Kayleigh sits on the ash-buried throne with one sleeve cut back. The bowl is half full.",
          {
            "if": [
              [
                "flag:gaz=spare",
                "Gaz stands in the broken doorway with his back to you. The cantors hum at him. None of them gets past."
              ]
            ],
            "else": "Cantors close the doorway behind you, humming. The Precentor does not turn round."
          }
        ]
      },
      {
        "do": "kill",
        "foes": [
          "precentor"
        ],
        "need": 1,
        "text": "Stop the rite. Defeat the Precentor of the Quiet Choir.",
        "track": "Defeat the Precentor",
        "say": [
          "He falls without a sound. The bowl tips. What was in it runs into the ash under the throne, and the ash drinks it.",
          "The throne lifts. 'WHO WAKES THE KING OF ASH? ...Is this it? Is this my kingdom? A shed and some sheep?'"
        ]
      },
      {
        "do": "kill",
        "foes": [
          "king"
        ],
        "need": 1,
        "text": "The rite was half done. Put the Unburied King back down.",
        "track": "Defeat the Unburied King",
        "say": [
          "He comes apart at the ribs like a grate raked out. The crown hangs where his head was, then drops.",
          "'Is that him? The king? He's massive. ...Can we go home now? Me mam'll go spare.'"
        ]
      },
      {
        "do": "talk",
        "to": "elder",
        "text": "Go home to Ballusbag and tell Elder Maren who rose at Crown's Ruin.",
        "track": "Return to Elder Maren",
        "say": [
          {
            "if": [
              [
                "flag:gaz=spare",
                "Kayleigh came in ahead of you on Cindermouth's shoulders, shouting that the old king is massive and that you broke him. Her mother has her now."
              ]
            ],
            "else": "Kayleigh came in ahead of you at a run, shouting that the old king is massive and that you broke him. Her mother has her now."
          },
          "The old king. My father. He was in his shaft before the oath had words, and the Choir poured a child's blood on his chair to fetch him out.",
          {
            "if": [
              [
                "flag:a2_ending=tell",
                "You gave me my daughter's words off the stair, so I will ask. What did my father say? ...No. I see it. He asked after his ore."
              ],
              [
                "flag:a2_ending=keep",
                "You kept my daughter's words from me once, and I let you. I do not ask what my father said. I knew him. I can supply it."
              ]
            ],
            "else": "I do not ask what my father said. I knew him. I can supply it."
          }
        ]
      }
    ],
    "finish": [
      "He dug until the sky burned, and two hundred years under a chair taught him nothing. I had hoped to be the slowest of us to learn.",
      "The child is lit, and the vale knows it now. I have dressed no stone for her. Hobb watches me to see whether I will. So do I.",
      "One of my blood is left up the stair that you have not faced. Go when you are ready. I will not tell you what to do there. I never knew."
    ],
    "reward": {
      "gold": 250,
      "xp": {
        "blade": 250,
        "vitality": 200
      },
      "lore": [
        "kings_dig"
      ]
    },
    "journal": "The Choir's rite woke the Unburied King, father of Ansel and Maren, still asking for his ore. Kayleigh is home."
  }
}
```

Trigger: starts itself when `a3_glass` is done. Tyler's two boxes are keyed on `cast_hush`: `back`, he spied and
knows the hour; `vale`, he ran, came back, and tells it from fear; unset, he is a stranger who cracks. Reach
`throne`; the second caption is keyed on `gaz` (spared, Gaz holds the door). Beat `precentor`: the rite is half
done, and the caption carries the King's approved entrance whole. Beat `king`. Maren's first box is keyed on `gaz`
(who carried Kayleigh home), his third on `a2_ending`: `tell`, he asks what his father said and answers it
himself; `keep`, he does not ask. Maren knows the King rose because Kayleigh reached the vale first and said so.
The conversation is an act finale: three boxes and three. Pays 250 garlic, XP and the lore entry `kings_dig`.

### 2.5 `a3_ledger`: Paid in Full

```json
{
  "a3_ledger": {
    "name": "Paid in Full",
    "act": 3,
    "order": 340,
    "giver": "hobb",
    "auto": true,
    "requires": [
      "quest:a3_rite"
    ],
    "steps": [
      {
        "do": "reach",
        "place": "tower",
        "text": "Someone waits on the tower road. Go to the gate of the Ashgrave.",
        "track": "Go to the Ashgrave gate",
        "say": [
          "Jamsheed sits across the tower road with a chained ledger open on his knees. He does not get up. He is reading.",
          {
            "if": [
              [
                "quest:cast_page",
                "'Page four hundred and eleven. Thy name, a price, thirty struck out. Foot o' the page: paid, by the Hearth.'"
              ]
            ],
            "else": "'Ledger says the Hearth paid me. Paid me to drag kids back to a fire.'"
          },
          "'I've done some shite things, our kid. Not that. So. One last verse. I finish me pages.'"
        ]
      },
      {
        "do": "kill",
        "foes": [
          "jamsheed_last"
        ],
        "need": 1,
        "text": "Jamsheed has read who paid him. Fight his last duel on the tower road.",
        "track": "Defeat Jamsheed",
        "say": [
          {
            "if": [
              [
                "flag:jam=spare",
                "'Tha's let me up. Nobody lets me up. ...Reet. Tallymen kept this book. I'll go and close it. Every line.'"
              ],
              [
                "flag:jam=kill",
                "He goes down laughing, the ledger under him. Your page is on top. He has struck the price out himself."
              ]
            ],
            "else": "The ledger lies open on the road at your page. The price has been struck out."
          }
        ]
      },
      {
        "do": "talk",
        "to": "hobb",
        "text": "Tell Old Hobb in Ballusbag what became of the Slayer.",
        "track": "Speak to Old Hobb",
        "say": [
          {
            "if": [
              [
                "flag:jam=spare",
                "Big lad come through here at a run, book under his arm, shoutin' for Ledger Dunn. Never seen a man so chuffed to be out o' work."
              ],
              [
                "flag:jam=kill",
                "So that's the Slayer done. I've a bed'll nearly fit him. I'll put his book in wi' him. A man should be buried wi' his sums."
              ]
            ],
            "else": "So that's the Slayer seen to. Road's quiet. I don't trust it."
          },
          "He never knew whose garlic it were, tha knows. Thought he were huntin' for sport. Turns out he were on wages, same as the rest of us."
        ]
      }
    ],
    "finish": [
      "Aye, the elder paid. Out the same purse that buys the vale its bread. Warm costs, pet. It were never the fire come dear. It were keepin' it fed."
    ],
    "reward": {
      "gold": 200,
      "xp": {
        "slaying": 250
      },
      "lore": [
        "ledger_hand"
      ]
    },
    "journal": {
      "if": [
        [
          "flag:jam=spare",
          "Jamsheed read that the Hearth paid for every hunt. Spared, he has gone to close the Tallymen's book."
        ]
      ],
      "else": "Jamsheed read that the Hearth paid for every hunt. He fought his last duel on the tower road, and lost it."
    }
  }
}
```

Trigger: starts itself when `a3_rite` is done. The reach step's place is `tower`: that is the id of the tower
gate in `land.gd` and the one `oath` already uses (the plan calls it `gate`). The second reach caption is keyed on
`cast_page`: with the page bought, Jamsheed quotes it; without, he says the brief's line. Beat `jamsheed_last`
(the duel offers Spare and writes `jam`). The kill caption, Hobb's first box and the journal are keyed on `jam`.
Finish: Hobb, on what the warmth cost. Pays 200 garlic, slaying XP and the lore entry `ledger_hand`.

### 2.6 `a3_sluice`: A Hand on the Sluice

```json
{
  "a3_sluice": {
    "name": "A Hand on the Sluice",
    "act": 3,
    "order": 350,
    "giver": "alchemist",
    "requires": [
      "quest:a3_rite",
      "quest:a2_bell"
    ],
    "offer": [
      {
        "if": [
          [
            "flag:side_hexer=tell",
            "You know the price. A hand of the blood on the sluice, from inside, and the hand stays. I said I would ask when I was ready. I am asking."
          ]
        ],
        "else": "I have the key. Now hear what my order would not write down. The sluice wants a hand of the blood on it, from inside. The hand stays."
      },
      {
        "if": [
          [
            "loop>=1",
            "You have been to the top, and the fire stands. Then you know a sword will not do it. I can turn a key. I am not of the blood, and I cannot turn that."
          ]
        ],
        "else": "I can turn a key. I cannot turn that. I am not of the blood, and the sluice answers the blood, as the fire does."
      },
      "My sisters dug in secret. I will not. Say it at the hearth, before the elder, and let it be settled there whose hand."
    ],
    "accept": "I will say it at the hearth.",
    "decline": "Not yet.",
    "steps": [
      {
        "do": "choose",
        "to": "elder",
        "text": "Say at the hearth what the flood costs, and settle with Elder Maren whose hand is on the sluice.",
        "track": "Settle it at the hearth",
        "say": [
          "Wren stood at my hearth and said it plainly. A hand of the blood on her sluice, and the hand stays. She is the first of her order to ask.",
          {
            "if": [
              [
                "flag:a2_letter=keep",
                "I will not drown my brother on a Sister's word. I do not know what he wants. You hold the paper that might tell me, and you kept it."
              ],
              [
                "quest:a2_rune",
                "'One of us tends.' The Keeper reads it that one of us may stop. Then one of us may. It need not be the youngest."
              ]
            ],
            "else": "There are two hands of the blood at this hearth. Mine is the older. In two hundred years nobody has asked for it."
          },
          {
            "if": [
              [
                "flag:a2_letter=keep",
                "So it is your hand or no hand. Say which. I will not stop you. I never stopped one of you."
              ]
            ],
            "else": "Thirty times I let the stair decide. This once you say whose hand, and I will abide it."
          }
        ],
        "choices": [
          [
            "Ask Maren to hold the sluice.",
            "maren",
            [
              "!flag:a2_letter=keep",
              "quest:a2_letter"
            ]
          ],
          [
            "My hand. I will hold it.",
            "self"
          ],
          [
            "No hand. Leave the sluice shut.",
            "none"
          ]
        ],
        "reply": {
          "maren": [
            "Then I go up. Once. He asked me to send no one. He did not say that I could not come.",
            "Not before you stand in front of him. When the wheel is to be turned, I will be at it. I should like the walk to be a short one."
          ],
          "self": [
            "Yours. Then the stair has one more of you after all, and for once I was told beforehand. I do not know that it is better. It is different."
          ],
          "none": [
            "No hand, then. The water stays where her sisters left it. I will not pretend to be sorry. I keep both my hands, and my brother."
          ]
        }
      }
    ],
    "finish": [
      {
        "if": [
          [
            "flag:a3_sluice=maren",
            "Tell Wren she has her hand. Tell her it is old, and has cut a great many names, and will not slip. I go to air my good cloak."
          ],
          [
            "flag:a3_sluice=self",
            "Tell Wren she has her hand. Tell her I said she is to look at whose it is. I will dress no stone until I must."
          ]
        ],
        "else": "Tell Wren the key stays on its cord. She has waited longer than the water has. She will know how."
      }
    ],
    "reward": {
      "gold": 100,
      "xp": {
        "vitality": 150
      },
      "lore": [
        "sluice_price"
      ]
    },
    "journal": {
      "if": [
        [
          "flag:a3_sluice=maren",
          "The flood needs a hand of the blood, and the hand stays. Maren will hold the sluice when you face the Regent."
        ],
        [
          "flag:a3_sluice=self",
          "The flood needs a hand of the blood, and the hand stays. You told Maren and Wren it would be your own."
        ]
      ],
      "else": "The flood needs a hand of the blood, and the hand stays. You gave it none. The sluice stays shut."
    }
  }
}
```

Trigger: talk to Wren with `a3_rite` and `a2_bell` done. Her first offer box is keyed on `side_hexer` (`tell`: the
player already knows the price, and this is the asking she promised), her second on `loop>=1`. One step, a choice
at Maren, because Wren will not settle it behind his back. Maren's second box: with `a2_letter=keep` he refuses
(he does not know what his brother wants, and the player holds the paper that would tell him); with `a2_rune` done
he says "one of us may"; otherwise "mine is the older". The first choice carries a condition and is offered only
when Maren heard the letter (`a2_letter` done and not `keep`). The choice is stored as `a3_sluice`: `maren`,
`self` or `none`. The duel reads it: with `maren` or `self` the Regent's finisher offers "Open the sluice". Maren
stays at the hearth until that flood. Pays 100 garlic, vitality XP and the lore entry `sluice_price`.

The quest's name is 20 characters against the sheet's 16; with its tracker line it is 45 against the 52 the
tracker row holds, so it fits.

### 2.7 `a3_court`: A Keeper

```json
{
  "a3_court": {
    "name": "A Keeper",
    "act": 3,
    "order": 360,
    "giver": "elder",
    "auto": true,
    "requires": [
      "quest:a3_rite"
    ],
    "steps": [
      {
        "do": "win",
        "tier": 5,
        "text": "Climb the fifth stair and face the Hollow Regent. What is done with him is yours to say.",
        "track": "Face the Hollow Regent",
        "say": []
      }
    ],
    "finish": [
      {
        "if": [
          [
            "flag:ending=spare",
            "The pyre is dark. The stair is cold under your hand all the way down, and the gate at the foot of it stands open."
          ],
          [
            "flag:ending=throne",
            "The arms at the gate this morning were the last heir's. The last heir is not dead. They fit you all the same."
          ],
          [
            "flag:ending=flood",
            {
              "if": [
                [
                  "flag:a3_sluice=maren",
                  "Black water stands in the Pyre Court. You go down past the open sluice. A grey cloak is caught on the wheel."
                ]
              ],
              "else": "You are the first of the blood to wake with no fire on the hill. The square is dark. The cold is new to everyone."
            }
          ],
          [
            "flag:ending=finish",
            "The armour is standing again before you reach the door. There is nothing in it now. Far below, a gate opens."
          ]
        ],
        "else": "You have stood before the Regent already. What you did there was not written down. He will ask it of you again."
      }
    ],
    "reward": {
      "gold": 300,
      "xp": {
        "blade": 300,
        "vitality": 300
      }
    },
    "journal": {
      "if": [
        [
          "flag:ending=spare",
          "You spared the Hollow Regent. Ansel died released, the pyre went dark, and the door was left open."
        ],
        [
          "flag:ending=throne",
          "The last heir took the Regent's crown and keeps the fire. You are the next of the blood, and the stair is yours."
        ],
        [
          "flag:ending=flood",
          {
            "if": [
              [
                "flag:a3_sluice=maren",
                "Maren held the sluice and the pyre drowned, with both brothers in the tower. The warmth went with it."
              ]
            ],
            "else": "The last heir held the sluice and stayed. The pyre drowned. You are the next, and you woke to the cold."
          }
        ],
        [
          "flag:ending=finish",
          "You finished the Hollow Regent. The armour stood again, and the fire still burns."
        ]
      ],
      "else": "You have stood before the Hollow Regent already. What you did there was not written down."
    }
  }
}
```

Trigger: starts itself when `a3_rite` is done. One step, `win` tier 5; the ending is taken in the duel and the
engine writes `ending`. The last step is a `win`, so the finish is a caption with no speaker; it and the journal
are keyed on `ending`, and for the flood on `a3_sluice`. After `throne` and after a flood the heir held, the
caption is addressed to the new heir. A player who beat the Regent before Act 3 existed passes the step at once
with no `ending` stored: they get the last variant ("What you did there was not written down"), and `a3_after`
waits until they take an ending. Pays 300 garlic and XP.

### 2.8 `a3_after`: Who Pays

```json
{
  "a3_after": {
    "name": "Who Pays",
    "act": 3,
    "order": 390,
    "giver": "hobb",
    "auto": true,
    "requires": [
      "quest:a3_court",
      "!flag:ending="
    ],
    "steps": [
      {
        "do": "talk",
        "to": "hobb",
        "text": "Walk round Ballusbag and see what was kept warm. Begin with Old Hobb at the barrows.",
        "track": "Speak to Old Hobb",
        "say": {
          "if": [
            [
              "flag:ending=spare",
              [
                "Fire's out up top. I watched it go. Whole vale stood in the square in its nightshirt lookin' at a dark hill. Nobody said owt. Nobody knew the words.",
                "Door's open up there an' all, they say. All them beds, and I might never fill one. Go round, pet. Folk want to see who did it."
              ]
            ],
            [
              "flag:ending=throne",
              [
                "Up tha comes. Easy. Tha's not the one I pulled out last time. That un's up the hill wi' a crown on, burnin' nicely. Tha's the next.",
                "Folk here knew the last un. Fed 'em. Liked 'em, some. They'll look at thee funny. Go round anyway, and let 'em get it over with."
              ]
            ],
            [
              "flag:ending=flood",
              {
                "if": [
                  [
                    "flag:a3_sluice=maren",
                    [
                      "Hearth's out. Don't stare, it'll not come back for starin'. Went grey the same hour the hill did. I've stood here since, so there's somebody stood here.",
                      "Elder walked up to the gate in his good cloak and never walked down. I've dug him a bed, proper depth. Nowt to put in it. I should be used to that.",
                      "Go round. Tam's fetched his beans down off the lake. Thought the square might keep 'em warm. Square's as cold as the lake now."
                    ]
                  ]
                ],
                "else": [
                  "Up tha comes. Mind, it's cold. Hearth's out, hill's out. Tha weren't supposed to come up at all, wi' no fire. Nobody told the barrow.",
                  "The last un stopped down in the water wi' a hand on the wheel. Did it for us, like. Folk are cold and they're grateful, and it's a bad mix.",
                  "Go round. See the elder an' all. He's gone old overnight. Don't say owt about his hands."
                ]
              }
            ]
          ],
          "else": [
            "Tha went to the top, then. And it still burns. I saw it from here. Went out for the space of a breath and come back brighter, cheeky sod.",
            "Elder's counted it already. Don't ask him the number. Go round and let folk see thee. They've never had one back from the top to look at."
          ]
        }
      },
      {
        "do": "talk",
        "to": "alchemist",
        "text": "Speak to Sister Wren at her table in Ballusbag.",
        "track": "Speak to Sister Wren",
        "say": {
          "if": [
            [
              "flag:ending=spare",
              [
                "Dark. I watched it go from the fen side, where there is nobody to cheer. Two hundred years my order carried water at that fire. You put down a sword.",
                "I am not ungracious. I am out of work. Give me a week to learn what a Sister does in a vale with nothing to drown."
              ]
            ],
            [
              "flag:ending=throne",
              [
                "So you are the next. The last one sat at this table and smelled of the fen. Now they sit in the pyre, and I am to wish you luck against them.",
                "I liked them. I will not say it twice. There is a cloak on my shelf in their measure, and I do not know whether to fold it or burn it."
              ]
            ],
            [
              "flag:ending=flood",
              {
                "if": [
                  [
                    "flag:a3_sluice=maren",
                    [
                      "It is out. My sisters dug for that and drowned for that, and in the end it took an old man with a steady hand. I told him the wheel in one evening.",
                      "Now look at my table. Hearthbloom will not open without the warm. I have nine flasks and a vale full of chilblains. I wanted this. I still do. Count it with me."
                    ]
                  ]
                ],
                "else": [
                  "You are the next, and you woke to a cold square. That is my doing. The one before you held my sluice. I stood at the gate and let them go in.",
                  "I folded their cloak. It was cut to their measure and never worn. Hearthbloom will not open now. I count that too. I count all of it."
                ]
              }
            ]
          ],
          "else": [
            "You struck him down and the armour stood again. My order could have told you. A fire is not killed by killing the one who tends it.",
            "Sit a moment. I am glad not to be folding a cloak tonight. That is as near as I come to a welcome."
          ]
        }
      },
      {
        "do": "talk",
        "to": "smith",
        "text": "Speak to Brannoc at the forge.",
        "track": "Speak to Brannoc",
        "say": {
          "if": [
            [
              "flag:ending=spare",
              [
                "Nothing at the gate this morning. No arms laid out. I went up twice to look. First morning of my working life the tower sent me no work.",
                "I stood there like a man waiting on a late cart. Then I came home and made a hinge. Somebody in this vale wants a door that shuts."
              ]
            ],
            [
              "flag:ending=throne",
              [
                "The arms were at the gate this morning. Cleaned. Laid out. I knew every strap, for I cut them. The one who wore them is not dead, and still they came down.",
                "I have fitted them to you. They hang well. I am the only smith I know of who has armed both sides of one fight."
              ]
            ],
            [
              "flag:ending=flood",
              {
                "if": [
                  [
                    "flag:a3_sluice=maren",
                    [
                      "The forge is lit. She burns oak and never needed the hill. But there was frost on the anvil this morning. I had to ask Tam what it was.",
                      "No arms will come down now. I wanted that for years. Nan wants her stakes shod for frost, and half the vale wants a stove. I have work. It is all for the cold."
                    ]
                  ]
                ],
                "else": [
                  "No arms came to the gate. Hobb found them in the barrow with you, wet through. I have dried them. I changed the straps and nothing else.",
                  "Frost on my anvil this morning. The one before you paid to put the hill out. Half the vale wants a stove of me now. I make them. I do not price the rest."
                ]
              }
            ]
          ],
          "else": [
            "The sword came down in your own hand this time. I never fitted one that did that. I have looked it over twice for the trick.",
            "They say the top stands up again. Then the arms will keep coming down to me. I have cut you new straps already. Do not read anything into it."
          ]
        }
      },
      {
        "do": "talk",
        "to": "kayleigh",
        "text": "Speak to Kayleigh in Ballusbag.",
        "track": "Speak to Kayleigh",
        "say": {
          "if": [
            [
              "flag:ending=spare",
              [
                "Me wrists have gone dim. Look. Hardly owt. Not even when I'm proper angry, and I've tried. Me mam cried. She says it were the onions.",
                "Does that mean I'm not one of you now? ...I sort of wanted to be. Don't tell her that."
              ]
            ],
            [
              "flag:ending=throne",
              [
                "You're not them. You've got their walk on, but you're not them. They got us back off the choir lot. Do you remember that? ...Say you do.",
                "They're the king now, me mam says. The burny one. And you've to go up and fight 'em. That's well out of order. They were nice."
              ]
            ],
            [
              "flag:ending=flood",
              {
                "if": [
                  [
                    "flag:a3_sluice=maren",
                    [
                      "It's freezin'. Me mam's put us in two coats. I can see me own breath, look. Hhhh. ...Me wrists have gone out. Proper out.",
                      "Maren come round before he went up. Stood in the door again. Said I'd not be sent. Said it twice, so me mam'd hear. Then he went, and he's not back."
                    ]
                  ]
                ],
                "else": [
                  "You're the new one. I thought it were goin' to be me. Everyone did, they just never said. Then the fire went out, and you come up anyway.",
                  "Me wrists have gone out. So it can't be me now. The last one did that. Me mam says say ta, and I am sayin' it, but it's FREEZIN'."
                ]
              }
            ]
          ],
          "else": [
            "You're not dead! Me mam owes us a bulb. It's well past Tuesday.",
            "Is it true he gets back up? That's cheatin'. ...Me wrists went dead bright when you were up there. I've not told nobody. I'm tellin' you."
          ]
        }
      },
      {
        "do": "talk",
        "to": "hobb",
        "text": "Go back to Old Hobb at the barrows.",
        "track": "Return to Old Hobb",
        "say": {
          "if": [
            [
              "flag:ending=spare",
              [
                "It's warm yet. Elder's coal is still in its cage. But the hill's dark, and the dead are up in the Pale Acres, stood about, not knowin' which way to face.",
                "Two hundred year we were warm on thy family's backs, pet, and not one of us asked the price. Tha's just told us it. Give us a bit."
              ]
            ],
            [
              "flag:ending=throne",
              [
                "Last un sat down in that fire so we'd stop warm. And we will. We'll eat us bread and hang us washin' and not look up the hill. We've had the practice."
              ]
            ],
            [
              "flag:ending=flood",
              {
                "if": [
                  [
                    "flag:a3_sluice=maren",
                    [
                      "Winter's comin'. First in two hundred year. Some of us'll not see spring, I reckon, me among 'em. I've the beds dug. For us, this time. Not thy lot.",
                      "And I'll tell thee summat. I'd sooner dig for me neighbours than for one more bairn off that stair. Don't tell 'em I said. They're not there yet."
                    ]
                  ]
                ],
                "else": [
                  "Winter's comin'. First in two hundred year. Some of us'll not see spring, I reckon. I've the beds dug. For us, this time. Not thy lot.",
                  "The last un paid so no more bairns would. Then tha come up out the barrow anyway. I don't know what tha's for, pet. Happen tha's just for thysen. First ever."
                ]
              }
            ]
          ],
          "else": [
            "So. Still burns, still warm, bread still rises. And there's a bed here wi' thy name comin'. That's the price, same as ever. Thirty paid it. Tha's on tick."
          ]
        }
      }
    ],
    "finish": [
      {
        "if": [
          [
            "flag:ending=flood",
            "Kettle's on. It's the one fire in this vale I can vouch for."
          ]
        ],
        "else": "Kettle's on. It's always on."
      }
    ],
    "reward": {
      "gold": 300,
      "cinders": 10,
      "xp": {
        "vitality": 300
      }
    },
    "journal": {
      "if": [
        [
          "flag:ending=spare",
          "You walked the vale. The hill is dark, the hearth is lit, and nobody is owed. The door is open."
        ],
        [
          "flag:ending=throne",
          "You walked the vale as the next heir. They knew the last one, who keeps the fire now so that they stay warm."
        ],
        [
          "flag:ending=flood",
          {
            "if": [
              [
                "flag:a3_sluice=maren",
                "You walked the vale in its first frost. Maren paid for the flood. Hobb dug him a bed, with nobody for it."
              ]
            ],
            "else": "You walked the vale in its first frost. The last heir paid for the flood. Nobody else of the blood is owed."
          }
        ]
      ],
      "else": "You walked the vale. It is warm, the fire burns, and a bed is dug for you. The count goes on."
    }
  }
}
```

Trigger: starts itself when `a3_court` is done and an ending is stored (`!flag:ending=`). A walk round Ballusbag:
Old Hobb, Sister Wren, Brannoc, Kayleigh, and Hobb again. Every step is one variant on `ending`, and for the
flood on `a3_sluice`; the unnamed `else` is the `finish` text. Pays 300 garlic, 10 cinders and vitality XP.

Why Hobb opens and closes it, and Maren is not a step. A step has one `to`, and after a flood he held, Maren is
gone. The four people asked are always there. Hobb opened the game ("Thirty-one. Tha's late.") and hauls every new
heir out of the barrow, so he is the right voice for the two endings that begin with a new heir, and he stands at
the dead hearth when Maren is gone. Maren's last lines are his idle lines per ending (section 5; two boxes after a
flood the heir held), and Hobb's first lines send the player to him where he is still there.

What each ending shows:

|Ending|The vale|
|---|---|
|`finish`|Warm. The count goes on: the pyre "come back brighter", Brannoc has cut new straps already, Hobb has topped the bed up|
|`spare`|Warm for now, and unsure. Nothing at the gate, the dead standing about, Kayleigh's wrists dim, Wren out of work, the vale told the price at last|
|`throne`|Warm, and looking away. A new heir walks past people who knew the last one: Wren's unfolded cloak, the living heir's arms sent down, Kayleigh nearly saying the name|
|`flood`, Maren's hand|Cold. The hearth is grey and Hobb stands at it; frost on the anvil; hearthbloom will not open; Tam's beans; Maren's promise that Kayleigh would not be sent; a bed dug with nobody for it|
|`flood`, the heir's hand|Cold, and a new heir nobody expected. The last heir's arms found wet in the barrow; "cold and grateful, and it's a bad mix"; Maren grown old in a night|

## 3. Lore

```json
{
  "kings_dig": {
    "name": "The King's Dig",
    "text": "'Deeper, I told them. Always deeper.' The old king rose asking his sons for his pick. He did not ask how they were."
  },
  "sluice_price": {
    "name": "The Price of the Sluice",
    "text": "A flood wants a hand of the blood on the sluice, from inside. The hand stays. The Sisters would not write it down."
  },
  "ledger_hand": {
    "name": "Paid, by the Hearth",
    "text": "At the foot of every hunt in the Tallymen's book: paid, by the Hearth. Jamsheed read it last of anyone."
  }
}
```

`kings_dig` is paid by `a3_rite`, `ledger_hand` by `a3_ledger`, `sluice_price` by `a3_sluice`. None is paid twice.

## 4. Barks

Keyed by display name, 60 characters, one line. A list picks one at random. `spare` (Gaz, Jamsheed) is said at the
Spare; `kills` is Jamsheed's line when he wins.

```json
{
  "Ashborn Raider": {
    "intro": [
      "Howay! Coal's ours. Shift.",
      "Your little hearth's been keepin' warm what's ours."
    ],
    "enrage": "Burn the lot of it!",
    "death": "...Gaz has it... he's away north..."
  },
  "Big Gaz Cindermouth": {
    "intro": "I breathe ash, pet. I was born in it. Your lot just visit.",
    "again": "The Ashborn bow to nowt. Not kings. Not fire. Not you.",
    "enrage": "Get in the bin, ya radgie!",
    "death": "...bottom house... is it still stood?...",
    "spare": "Ya let us live? Soft as a Sunday. Right then."
  },
  "The Precentor": {
    "intro": [
      "Hush. Hush. The last verse wakes.",
      "He hums one note. The pillars hum it back."
    ],
    "again": "The hum does not stop. It only begins again.",
    "enrage": "The hum climbs. The red thread in his lips pulls tight.",
    "death": "The hum stops. The bowl does not."
  },
  "The Unburied King": {
    "intro": [
      "WHO WAKES THE KING OF ASH?",
      "Is this my kingdom? A shed and some sheep?"
    ],
    "again": "Deeper, I told them. Always deeper. The ore was singing.",
    "enrage": "Kneel to thy blood!",
    "death": "...Ansel... Maren... fetch thy father his pick..."
  },
  "jamsheed_last": {
    "intro": "One last verse, lit one. Then I know what I'm for.",
    "again": "Up tha gets. I've not finished readin' thee.",
    "enrage": "Thirty I dragged back! Make this un count!",
    "death": "Ha... paid in full. Nowt personal, our kid.",
    "spare": "Tha's let me up? ...Reet. I've a book to close.",
    "kills": "Another verse ended. This un I'm sorry for."
  },
  "The Usurper King": {
    "intro": [
      "To my heir: our cause is just. Finish it.",
      "To my heir: I got further than any. Get further than me.",
      "To my heir: you know this face under the helm. Write it."
    ],
    "again": "To my heir: if you can stop climbing, stop. I could not.",
    "enrage": "I read the oath! I swore it anyway!",
    "death": "To my heir: it will need a keeper. I am sorry."
  }
}
```

- **The Drowned Abbess** is in `quests_act2.json` (she belongs to `a2_bell`): the brief's three lines, the first
  cut in two for the box, and a death line for Wren.
- **The Precentor** never speaks. Every one of his lines is a caption of the hum; the first is the brief's.
- **The Unburied King**: the brief's entrance is 86 characters, so the bark has it in two halves and the caption
  on the Precentor's fall has it whole. His death line names both sons, which is how the player learns whose
  father he is before Maren says it.
- **`jamsheed_last`** is keyed by the foe key, not by the display name "Jamsheed": the roaming Jamsheed keeps his
  barks in `foes.json` under that name, and `Story.bark` would let an Act 3 entry called "Jamsheed" replace them
  everywhere. The boss lane should give the `jamsheed_last` row these lines (or look them up by this key).
- **The Usurper King** speaks only in heir letters. The enrage is the one line in his own voice.

### Duel captions for the engine

The text for the `TODO(W)` placeholders. Captions are 125 characters at most; a `hud.caption` line is 60 at most
(G1 is the brief's approved line and is 74). Shipped lines stay as they are.

|Ending|Id|Where|Text|
|---|---|---|---|
|`finish`|F1|shipped, unchanged|The Regent's `death` bark ("It will need a keeper. It always needs a keeper.") and `Story.CLEARED`.|
|`finish`|F2|`Run.captions`, after `CLEARED`|You finished it. The armour fell in pieces. Before you reach the stair, the pieces have begun to find each other.|
|`spare`|S1|shipped, unchanged|"...Then it ends with me. Go down, child. Leave the door open." and "You lowered the sword. The pyre guttered and went dark. ..."|
|`spare`|S2|`Run.captions`, after the shipped one|Under the helm, for the length of one breath, a boy's face. Then only the helm.|
|`throne`|T1|shipped, unchanged|"You took the crown from his head and the fire leaned toward you. ..." and "Long may you burn."|
|`throne`, new heir|T2|`Run.captions`, first line of the new bloodline|The last heir sits crowned in the pyre. Below, by the hearth, a hand breaks the earth of the barrow.|
|`throne`, new heir|T3|in place of `Story.heir_letter`|To my heir: I took the crown so that the vale stays warm. Come up and end me. I mean it kindly.|
|`throne`, new heir|T4|after "Bloodline N takes up the sword. ..."|Somebody hauls you out by the collar, and looks at your face a long time before letting go.|
|`flood`, both|L0|the finisher's button|Open the sluice|
|`flood`, `a3_sluice=maren`|M1|`hud.caption`, the Regent, as the wheel turns|...Brother? I said send no one. ...You came yourself.|
|`flood`, `a3_sluice=maren`|M2|`Run.captions`|Far below, a wheel turns that has not turned in two hundred years. The water comes up the stair without hurry.|
|`flood`, `a3_sluice=maren`|M3|`Run.captions`|It takes the Cisterns, the Foundry, the roost. The pyre goes out with the sound of a held breath let go.|
|`flood`, `a3_sluice=maren`|M4|`Run.captions`|Maren does not come up with the water. The Regent sits down in it like a boy on a river bank, and then is not there.|
|`flood`, `a3_sluice=maren`|M5|`Run.captions`, on the land|The hill is dark. In Ballusbag the hearth has gone grey in its cage. Your breath shows in the air.|
|`flood`, `a3_sluice=self`|X1|`hud.caption`, the Regent, as the heir turns to go down|...You would stay? None of them stayed.|
|`flood`, `a3_sluice=self`|X2|`Run.captions`|You leave him on his throne and go down to the second stair. The wheel is cold. It turns for your hand as if it had waited.|
|`flood`, `a3_sluice=self`|X3|`Run.captions`|The water comes up without hurry. You keep your hand on the wheel. It is the last warm thing in the tower. Then it is not.|
|`flood`, `a3_sluice=self`, new heir|X4|in place of `Story.heir_letter`|To my heir: I put it out. It is cold now, and that is my doing. Ask them if it was worth it. I could not stay to ask.|
|`flood`, `a3_sluice=self`, new heir|X5|`Run.captions`, first line of the new bloodline|The pyre is out. The hearth is out. In Ballusbag the barrow stirs all the same. Nobody told it.|
|`flood`, `a3_sluice=self`, new heir|X6|after "Bloodline N takes up the sword. ..."|Somebody is hauling you out by the collar. It is cold, and there is no light in the square.|
|`flood`, against the Usurper King|U1|`hud.caption`, in place of M1 or X1|To my heir: put it out. I could not.|
|Spare, Big Gaz (`gaz=spare`)|G1|`hud.caption` at Spare: the brief's line whole (the bark `spare` is it cut to 60)|Ya let us live? Soft as a Sunday. Right then. Whose head are we cavin' in?|
|Spare, Big Gaz (`gaz=spare`)|G2|`Run.captions`|He closes his fist on the coal, gets up off the glass, and starts walking south. He does not wait for you.|
|Spare, Jamsheed (`jam=spare`)|J1|`hud.caption` at Spare|Tha's let me up? ...Reet. I've a book to close.|
|Spare, Jamsheed (`jam=spare`)|J2|`Run.captions`|He nails your page to the gate with the price struck out, and goes south at a run.|

After `throne` and after a flood the heir held, the new heir's captions replace the ordinary death-in-the-tower
ones (the heir letter and the line before "Bloodline N takes up the sword"). The quest captions follow from
`a3_court`'s finish, and Hobb's first lines in `a3_after` are written to come after T4 and X6.

## 5. What characters say when nothing is asked of them

`Quests.idle_lines` reads Act 3 first. Each entry answers for an ending, then for Act 3's state before one is
taken, and otherwise gives nothing, so the Act 2, side and cast lines still play. `flood` splits on `a3_sluice`
where the two differ (Maren, Wren, Hobb). `gaz_npc` stands in Ballusbag only when Gaz was spared and `a3_rite`
is done. Maren is hidden after a flood he held, so his entry for it is empty.

```json
{
  "elder": {
    "if": [
      [
        "flag:ending=finish",
        "You reached the top, and the fire still burns. You struck him down and something in his arms got up. I do not ask whether it has his eyes."
      ],
      [
        "flag:ending=spare",
        "The gate stands open, they tell me. I sat facing a shut one for two hundred years. I have turned my stool round. That is as far as I have got."
      ],
      [
        "flag:ending=throne",
        "You have the last one's walk. They took his crown and sat down in his fire, and I am to send you after them. I know this work. It does not get plainer."
      ],
      [
        "flag:ending=flood",
        {
          "if": [
            [
              "flag:a3_sluice=maren",
              ""
            ]
          ],
          "else": [
            "Look at my hands. They shake. Tam waited sixty years to see me old, and it took one night. I find I do not mind it. I mind the frost.",
            "Ansel is under the water and I am above it, for a while yet. The one before you bought that, with a hand younger than mine."
          ]
        }
      ],
      [
        "flag:a3_sluice=maren",
        "My good cloak is aired. When you stand before him, I will be at the wheel. Until then I am an old man at a hearth, and glad of the hour."
      ],
      [
        "flag:a3_sluice=self",
        "You gave Wren your own hand. I have dressed no stone. I am learning to be late with that."
      ],
      [
        "quest:a3_rite",
        "My father is down again and my brother is up the stair. I am between them, as I have always been. It is at least a place I know."
      ],
      [
        "quest:a3_glass",
        "I count the coals each night now. They are all there. I had not thought that would ever need saying."
      ]
    ],
    "else": ""
  },
  "alchemist": {
    "if": [
      [
        "flag:ending=finish",
        "It stood up again. Of course it did. A sword does not kill a fire. I could have told you, and you would have gone up all the same."
      ],
      [
        "flag:ending=spare",
        "A dark hill and a warm hearth. My order never planned for mercy. We had only buckets."
      ],
      [
        "flag:ending=throne",
        "The last one sits in the fire now. I do not fold a cloak for the living. It lies open on the shelf, and the moth may make of that what it likes."
      ],
      [
        "flag:ending=flood",
        {
          "if": [
            [
              "flag:a3_sluice=maren",
              "Hearthbloom will not open. Nine flasks, and a vale with chilblains. It is out. I would do it again, and I say so with my hands in my sleeves."
            ]
          ],
          "else": "I folded the cloak I cut for the one before you. Then I unfolded it and put it on. It is cold, and they would have laughed."
        }
      ],
      [
        "flag:a3_sluice=maren",
        "The elder came and asked how the wheel turns. He wrote nothing down. He said he had cut enough into stone to remember one thing."
      ],
      [
        "flag:a3_sluice=self",
        "Your hand, then. I asked for one of the blood for years. Now I have it, and I find I had hoped for somebody I did not know."
      ],
      [
        "flag:a3_sluice=none",
        "The key is on its cord. I do not reproach you. Water keeps."
      ],
      [
        "flag:sluice_key=1",
        "I have the key under my veil. She wore it under the water all this time, and it is not even green. I am nearer ready than I was."
      ]
    ],
    "else": ""
  },
  "smith": {
    "if": [
      [
        "flag:ending=finish",
        "It got up again, they tell me. Then the arms will keep coming down. Your new straps are cut and hanging. I told you not to read anything into it."
      ],
      [
        "flag:ending=spare",
        "Nothing at the gate again this morning. I still walk up to look. A man gets used to being sent work."
      ],
      [
        "flag:ending=throne",
        "I fitted the last one for the stair, and I have fitted you to go after them. The same arms. They do not seem to mind."
      ],
      [
        "flag:ending=flood",
        {
          "if": [
            [
              "flag:a3_sluice=maren",
              "Frost on the anvil again. Half the vale wants a stove, and I have work until the thaw, if there is to be one."
            ]
          ],
          "else": "Frost on the anvil again. Half the vale wants a stove, and I have work until the thaw, if there is to be one."
        }
      ],
      [
        "quest:a3_raid",
        "An Ashborn blade was left in my doorpost. Poor iron, good edge. No mark on it at all. I have kept it to look at."
      ]
    ],
    "else": ""
  },
  "hobb": {
    "if": [
      [
        "flag:ending=finish",
        "Still burns, still warm. I've topped thy bed up where the rain got in. No rush, pet."
      ],
      [
        "flag:ending=spare",
        "All them beds, and I might never fill a one. Dunno what a gravekeeper's for wi' no graves. Kettle, mostly."
      ],
      [
        "flag:ending=throne",
        "I've pulled a few out o' that barrow. Tha's the first whose last un's still breathin'. Up a hill. On fire. But breathin'."
      ],
      [
        "flag:ending=flood",
        {
          "if": [
            [
              "flag:a3_sluice=maren",
              "I keep the hearth swept. Daft, sweepin' a dead fire. But he stood here two hundred year, and somebody should mind the spot."
            ]
          ],
          "else": "Dug the last un a proper bed. Empty, o' course. Water kept 'em, same as fire kept the rest. I chalked the name anyway."
        }
      ],
      [
        "quest:a3_ledger",
        "Hearth paid the Tallymen, Tallymen paid the Slayer, and we all sat warm and asked nowt. I've dug cleaner holes than that."
      ],
      [
        "quest:a3_raid",
        "Three Ashborn in the heirs' barrows. First bodies I ever had, and I can't even say their names right."
      ]
    ],
    "else": ""
  },
  "kayleigh": {
    "if": [
      [
        "flag:ending=finish",
        "It's still on, then. The fire. Me wrists knew before you got down. ...Don't tell Maren that either."
      ],
      [
        "flag:ending=spare",
        "Wrists have gone dim. I keep checkin'. Me mam says stop checkin'."
      ],
      [
        "flag:ending=throne",
        "You walk like them. It's well weird. I keep nearly sayin' their name."
      ],
      [
        "flag:ending=flood",
        {
          "if": [
            [
              "flag:a3_sluice=maren",
              "I can see me breath. Hhh. Look. Me wrists are out, though. Me mam says that's worth a cold nose. I've not decided."
            ]
          ],
          "else": "I can see me breath. Hhh. Look. Me wrists are out, though. Me mam says that's worth a cold nose. I've not decided."
        }
      ],
      [
        "quest:a3_rite",
        "The king were massive. I bit a choir man an' all. Me mam says I've not to tell it at table any more."
      ]
    ],
    "else": ""
  },
  "tyler": {
    "if": [
      [
        "flag:ending=finish",
        "Still burnin', then. He'd have loved that. No endin'. He'd have hummed for a week."
      ],
      [
        "flag:ending=spare",
        "Hill's dark. Choir lot that's left just sit there. Story's finished and nobody clapped. I've took the thread off me neck."
      ],
      [
        "flag:ending=throne",
        "You're the new one, yeah? Last one's the king now. That's what he wanted, sort of. A king. Wrong one. Good."
      ],
      [
        "flag:ending=flood",
        {
          "if": [
            [
              "flag:a3_sluice=maren",
              "Gone dead quiet up here. Proper quiet, not his sort. No hum in the floor. I keep waitin' for it. Well cold, an' all."
            ]
          ],
          "else": "Gone dead quiet up here. Proper quiet, not his sort. No hum in the floor. I keep waitin' for it. Well cold, an' all."
        }
      ],
      [
        "quest:a3_rite",
        "He's dead and I'm still talkin'. First words in a year that are all mine. They're mostly swearin'."
      ]
    ],
    "else": ""
  },
  "ketch": {
    "if": [
      [
        "flag:ending=finish",
        "Bells at dusk, bells at dawn, and the fire's still up there eatin'. Creed's happy. Ask me if I am."
      ],
      [
        "flag:ending=spare",
        "Hill's dark, and every dead un in the Acres is up and facin' it. Not walkin'. Waitin'. I've stopped ringin'. Seemed rude."
      ],
      [
        "flag:ending=throne",
        "New face, same light in the wrists. Dead turned to look at thee comin'. Never did that for the last un. Don't ask me."
      ],
      [
        "flag:ending=flood",
        {
          "if": [
            [
              "flag:a3_sluice=maren",
              "Braziers are lit and the dead don't care. They've stopped walkin' south. They just stand, facin' where the hill were. I ring anyway. Habit."
            ]
          ],
          "else": "Braziers are lit and the dead don't care. They've stopped walkin' south. They just stand, facin' where the hill were. I ring anyway. Habit."
        }
      ],
      [
        "quest:a3_raid",
        {
          "if": [
            [
              "flag:cast_bells=dark",
              "Aye, they come up in the square. Hands out to the hearth like bairns at a shop window. That's me answer. I didn't like it."
            ],
            [
              "flag:cast_bells=light",
              "Braziers held the night the Ashborn come. Don't tell the abbot I were pleased. I've a reputation."
            ]
          ],
          "else": ""
        }
      ]
    ],
    "else": ""
  },
  "oswin": {
    "if": [
      [
        "flag:ending=finish",
        "It stands again. The oath counts the line as one keeper, and you are still of the line. The stone is exact. I did not say it was kind."
      ],
      [
        "flag:ending=spare",
        "He was released by one of the blood. The wording bears it. I told you it would, and I am sorry it took a death to parse it."
      ],
      [
        "flag:ending=throne",
        "A new keeper, and a new heir to follow. 'While one of us tends.' The stone is satisfied. I have read it four times today hoping it was not."
      ],
      [
        "flag:ending=flood",
        {
          "if": [
            [
              "flag:a3_sluice=maren",
              "'While one of us tends the fire.' There is no fire. The wording has nothing left to hold, and I check it each morning all the same."
            ]
          ],
          "else": "'While one of us tends the fire.' There is no fire. The wording has nothing left to hold, and I check it each morning all the same."
        }
      ],
      [
        "quest:a3_rite",
        "The old king stood up forty paces from my altar and never once looked at the oath. It was not written for him. I had wondered."
      ]
    ],
    "else": ""
  },
  "gaz_npc": {
    "if": [
      [
        "flag:ending=finish",
        "Still burnin'. Aye, well. I've slept in worse than a village wi' a bonfire. Hobb's found us the bottom house. Roof's shite."
      ],
      [
        "flag:ending=spare",
        "Pyre's out, hearth's in. Ashborn'll be back for that coal, pet. Not my lot. Other lot. I'll be stood here. They know us."
      ],
      [
        "flag:ending=throne",
        "Ya not the one that let us live. Ya walk like 'em, mind. That'll do. Whose head are we cavin' in?"
      ],
      [
        "flag:ending=flood",
        "Cold? This is nowt, man. Try the Glass Fields in a north wind. I've showed 'em how to bank a fire in a pit. They think I'm a genius."
      ]
    ],
    "else": "Seven year old, they walked us out of here. Now I'm on the door. Divvn't tell us that's not funny."
  },
  "fisher": {
    "if": [
      [
        "flag:ending=finish",
        "The hum is louder. I do not need the stones for it now. It is in the kettle."
      ],
      [
        "flag:ending=spare",
        "The hum has stopped. I stood in the ring to be sure. Sixty years of it, and now I can hear my own boots."
      ],
      [
        "flag:ending=throne",
        "A new face, and the hum pitched higher. Like a young voice. I do not say what that means."
      ],
      [
        "flag:ending=flood",
        {
          "if": [
            [
              "flag:a3_sluice=maren",
              "I took the beans down to the square, and then I carried them home. Ice at the edge of the lake this morning. Sixty years, and I never saw it do that."
            ]
          ],
          "else": "I took the beans down to the square, and then I carried them home. Ice at the edge of the lake this morning. Sixty years, and I never saw it do that."
        }
      ]
    ],
    "else": ""
  },
  "nan": {
    "if": [
      [
        "flag:ending=finish",
        "The line held this year. I know now what holds it. I drive the stake all the same."
      ],
      [
        "flag:ending=spare",
        "Hearthbloom stopped a full row short this morning. I drove the stake, and then I stood there. It never moved in one night before."
      ],
      [
        "flag:ending=throne",
        "The line moved out a row. Out. It has never done that. Somebody new is feeding it, then. I did not cheer."
      ],
      [
        "flag:ending=flood",
        {
          "if": [
            [
              "flag:a3_sluice=maren",
              "Frost took the top rows. Hearthbloom is black to the hearthstone. I have pulled my stakes for firewood. There is no line left to mark."
            ]
          ],
          "else": "Frost took the top rows. Hearthbloom is black to the hearthstone. I have pulled my stakes for firewood. There is no line left to mark."
        }
      ]
    ],
    "else": ""
  },
  "ranger": {
    "if": [
      [
        "flag:ending=finish",
        "You went, and you came down, and it still burns. I told you not to go for me. I hope you had a better reason."
      ],
      [
        "flag:ending=spare",
        "The door is open and nobody is owed. Then I struck my name for nothing. Good. I would do it for nothing again."
      ],
      [
        "flag:ending=throne",
        "So the last one sat down in it. I refused a stair. They accepted a chair. I cannot tell which of us the oath is laughing at."
      ],
      [
        "flag:ending=flood",
        {
          "if": [
            [
              "flag:a3_sluice=maren",
              "It is out, and nothing is owed. I went to the stump to cut my name back in. My hands were too cold to hold the knife."
            ]
          ],
          "else": "It is out, and nothing is owed. I went to the stump to cut my name back in. My hands were too cold to hold the knife."
        }
      ]
    ],
    "else": ""
  },
  "villager": {
    "if": [
      [
        "flag:ending=finish",
        "Still warm. I hung the washing by the north wall and did not look up. We are good at that."
      ],
      [
        "flag:ending=spare",
        "We left bread on the hearthstone last night, and somebody ate it. First time in my life the plate came back empty."
      ],
      [
        "flag:ending=throne",
        "You are not the one who ate at my table. I left the bread out anyway. It is for whoever comes."
      ],
      [
        "flag:ending=flood",
        {
          "if": [
            [
              "flag:a3_sluice=maren",
              "The bread will not rise. There is no warm in the stone to prove it. We ate it flat, and left a flat one out for the heir, from habit."
            ]
          ],
          "else": "The bread will not rise. There is no warm in the stone to prove it. We ate it flat, and left a flat one out for the heir, from habit."
        }
      ]
    ],
    "else": ""
  },
  "dunn": {
    "if": [
      [
        "quest:a3_ledger",
        {
          "if": [
            [
              "flag:jam=spare",
              "Big lad's had me book, and now he's after me lads. I'm retirin', la. As of him comin' round that corner."
            ]
          ],
          "else": "Heard you closed the Slayer's line. Big line, that. He had me book on him, mind. I'm doin' sums on me cuffs."
        }
      ]
    ],
    "else": ""
  }
}
```

The plan asks for the elder, Wren, Brannoc, Hobb, Kayleigh, Tyler, Ketch and Oswin. Tam, Nan, Isolde, the
villagers and Dunn are added so that the cost of each ending is seen away from the square as well: ice on the
lake, the last stake pulled for firewood, bread that will not rise, a name that cannot be cut back in.

## 6. Check against the code

Places: `bell`, `glass`, `throne` (new `spot` rows, boss lane) and `tower` (shipped). Foes in `kill` steps:
`abbess`, `raider`, `gaz`, `precentor`, `king`, `jamsheed_last` (the boss lane's `quest` group; the quest engine
counts them through `Quests.on_kill`). NPCs in steps: `hobb`, `elder`, `tyler`, `alchemist`, `smith`, `kayleigh`,
all in `quests.json`. `gaz_npc` has idle lines only and needs a name in `quests.json` `npcs` ("Big Gaz") and a
place. Skills in rewards: vitality, slaying, blade. No item rewards, so nothing needs pairing with garlic. Reward
keys used that the engine lane is adding: `cinders` (`a3_after`), a third element on a choice (`a3_sluice`).
Conditions used: `quest:`, `flag:` (with `!`), `loop>=1`; `!flag:ending=` for "an ending has been taken".

Until the other lanes merge, `python3 tools/content_lint.py` rejects: `quests_act3.json` as a file it does not
know; the six foe keys as not wild foes; the three-element choice. Nothing else.

How Act 3 behaves for each earlier choice:

|Earlier choice|Act 3 does|
|---|---|
|`cast_glowy=tell`|`a3_taken`: Hobb sends the player to ask where Maren's watch was; Maren: "I set no watch. I did not wish to be seen counting her."|
|`cast_glowy=secret`|Hobb asks the player to tell Maren; Maren learns it now: "you helped her, and she was right to ask"|
|`cast_glowy` unset|Hobb has told the elder himself; Maren: "I did not count her"|
|`a2_letter=read` or `give`|`a3_taken`: "I heard 'Send no one after me' at last". `a3_sluice`: Maren can be asked to hold the sluice|
|`a2_letter=keep`|`a3_taken`: "paper you would not give me". `a3_sluice`: Maren refuses, and the choice is the heir's hand or none|
|`cast_bells=light`|`a3_raid`: the braziers hold the dead at the barrows; Hobb is glad of the bell|
|`cast_bells=dark`|The dead come up into the square, hands to the hearth; Hobb and Ketch say what it showed|
|`cast_beds=mine` / `last`|Hobb lays the raiders next to the player's name, or next to "the last un"|
|`gaz=spare`|He carries the coal home, holds the door at Crown's Ruin, carries Kayleigh back, and stands in Ballusbag (`gaz_npc`)|
|`gaz=kill`|The coal comes home alone: "twice this vale has put him out". The cantors close the door behind the player|
|`cast_hush=back` / `vale` / unset|Tyler knows the hour / ran and came back / is a stranger who cracks|
|`a2_ending=tell` / `keep`|Maren asks what his father said, and answers it himself / does not ask|
|`cast_page` done|Jamsheed quotes page four hundred and eleven|
|`jam=spare` / `kill`|He goes to close the Tallymen's book (Hobb, Dunn) / Hobb buries him with his sums|
|`side_hexer=tell`|`a2_bell` and `a3_sluice` open on the price already known: "I said I would ask when I was ready. I am asking."|
|`side_hexer=silent` or unset|Wren says the price for the first time in `a3_sluice`|
|`a2_rune` done|Maren: "The Keeper reads it that one of us may stop. Then one of us may."|
|`a3_sluice=maren`|Maren airs his good cloak; a flood takes him, the hearth stands empty, Hobb digs him a bed|
|`a3_sluice=self`|A flood takes the heir; the next heir wakes to the cold, and Maren has grown old in a night|
|`a3_sluice=none`, or the quest not done|No flood is offered|
|`loop>=1` before Act 3|`a3_court` passes at once with its own caption; `a3_sluice`'s offer has a variant; `a3_after` waits for an ending|
|`bloodline>=2`|No Act 3 line counts heirs or says "thirty-first"; the new heir's lines are keyed on the ending, which is what makes a new heir here|

## 7. Line check

Measured offline by a script against the style sheet and REVIEW_S3 section 2: talk lines 160, the last box before
choices or accept 125, captions 125, journal 115, tracker 34, choice labels 36, barks 60, lore 125, four boxes a
conversation (six for `a3_rite` and `a3_after`); 451 strings, none over, except the name noted in 2.6. The same
script checks that every flag read is written by a choice, a reward or the duel, with the value read; that every
quest id in a condition exists; and that no line in the dry voice has a contraction, a dash or an exclamation
mark. The HUD audit (`_qb_audit`) has not been run on Act 3: the game was not built in this lane.

Speaker pass: every `finish` and `reply` is in the voice of the last step's NPC, first person (Maren: `a3_taken`,
`a3_glass`, `a3_rite`, `a3_sluice`; Hobb: `a3_raid`, `a3_ledger`, `a3_after`; captions: `a3_court`). Knowledge
pass: Maren speaks of the tower only as a place he has not entered ("He did not say that I could not come"); what
he knows of Crown's Ruin he has from Kayleigh; Wren says herself that she is not of the blood; Brannoc speaks of
the gate, the straps and his anvil, never of the inside.

## 8. Small facts this text invents

Listed for the owner in `OWNER_QUESTIONS.md`, part (d).
