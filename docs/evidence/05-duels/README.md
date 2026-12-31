# Playtest 05 • Combat HUD and weapon mastery

The older version counted down some group openings using the duration from an earlier winded state. The new bar measures the current opening after tick and tutorial adjustments. A notch marks its final 30 percent and the text changes to STRIKE NOW. The gesture lesson sits below the blades. Damage, timing, parry and dodge rules are unchanged.

| Playtest 04 | Playtest 05 |
|---|---|
| ![Old group prompt](bandprior-close.png) | ![Current group prompt](bandfinal-close.png) |
| ![Old spoils](bandprior-recap.png) | ![Wrapped spoils and mastery progress](bandfinal-recap.png) |

Both diagnostic runs used the same Windows party of two brutes and a poacher, tick seed 5, skill level 12. The closing frames show comparable moments in two runs. The capture harness waited for the recap instead of quitting on RESULT. It is excluded from the shipped archive.

The weapon line records the points actually granted, including the Blade bonus and shared weapon aliases. Five ranks at 1,500 points each are unchanged. The after shot shows 693 earned and 807 left. This reads the existing save and adds no new save fields. The recap still awards skills only through the existing training call.

## Short screen

![Fixture with five gains and capped mastery](soloedge05-recap.png)

A disposable fixture exercised a 960 × 540 logical recap, all five skill rows, three lines of drops, maximum Blade level and the final mastery rank. It also checked points just below and above rank boundaries against the previous formula. This is a layout check, not a claim about what one enemy normally awards.

## Windows archive

The final ZIP was extracted before testing. A copied older save reached startup and exited without engine errors. Separate isolated runs beat a Field Thrall in 10.8 seconds and the three-enemy group in 17.8 seconds. A stationary hero lost in 32.8 seconds. All three exited normally without logged errors. Physical phone, controller and long-term balance remain unverified.

## Protect the mastery rules

The old calculation in Run.mastery_level divided by 1,500 and capped at five. The new recap shares those same values with the calculation. Add MASTERY_STEP and MASTERY_CAP to the content snapshot to protect both numbers from accidental changes. Comparing the parsed objects after adding just those two keys to the previous expectation gave equality across the entire content file. The old values, XP rates, enemy tables and input timing did not change.
