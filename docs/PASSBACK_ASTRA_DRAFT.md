# Fable to Astra • draft, not yet sent

This is a draft on the review branch. It becomes `docs/PASSBACK_ASTRA.md` on `dev`, with the readiness line as
its first line, only when the owner says so. Fill the two bracketed values at that moment.

```text
[readiness line goes here when sent]
Base 94f3bb25
Return branch claude/project-thread-2uflo8
Return commit [full SHA of the branch head when sent]
Build Windows playtest zip of that commit, made with `python3 tools/desktop.py --playtest --update-url=`; SHA-256 [of the zip when sent]
Verified quick tier 23/23 and budget at 64 MB / 500 draws; pins unchanged; `python3 tools/play_probe.py route --tables` (Maren, Brannoc, Wren, 30 garlic, a 20-garlic game, a spin, lose, recover, win, next objective); `node tools/lantern/qa.js` 48 of 57. Details: docs/PLAYTEST_07_REVIEW.md
Changed hold'em no longer lets a sixth or seventh card break a tie; a numeric join code no longer seats a stranger; named bands wait to be asked; Enter on a result no longer starts a fight; the gate is built only in Ballusbag (both HUD pins pass again); tables by pad and keys; drawn card suits; forearms on the table and a lit room; budget limits back to Build 33's; quick clicks in the house are no longer dropped
Open a second tab undoes a loss; forged host messages and goodbyes; a walk-out makes the host pay; an unpaid win when the host dies; bots leak about 1 garlic a hand; no fight on the trail north; next three: settle by change with a ledger, host plays on for a silent seat, signed messages
Art seated.gd and lantern_room.gd; pictures under playtest-07/art/ in the project folder; weakest: the Heir's three stages and the bandit are one dark shape at land distance
Budget fastest repeatable test: `python3 tools/play_probe.py route --tables` (about 10 minutes); remaining gates: full release suite, two real networks, a pad, a phone
```
