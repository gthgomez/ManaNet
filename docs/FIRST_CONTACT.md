# First Contact playtest guide

This build brings the campaign, map browser, Smart Auto Patch and Black
Relay changes together. It keeps profile version 1. Existing saves use
Balanced effects unless the player chooses another view.

## A short run

1. Start at home with an isolated profile. Pick Spiral, Beginner and Links.
   Leave the starting Credits and difficulty unchanged.
2. In Plan place a Plasma Repeater and Tesla Spire close together on the
   inner bend. See the link before spending. Undo and redo one defender.
   Deploy once and confirm 60 of the original 300 Credits remain.
3. Start the wave. Hide and restore the tray. Open a defender, inspect a
   tier and return to battle. Try Tactical view and reduced motion.
4. Hold the exit through wave five. Verify that the Patch appears only
   after the clear. Claim the tutorial reward once. Repeat with Smart
   Auto Patch enabled. Save, close the game and resume.
5. In Story, try Perimeter Boot. Classic modifiers stay on the Classic
   loadout. Restarting a resumed mission must keep its objective. Verify
   a failed save and retry do not double the first-clear reward.
6. Open City & trials. Try a weekly operation and a Sandbox battle.
   A Sandbox run uses Expert rules, one selected wave, 50,000 Credits,
   unlimited edits and an optional Mana Network. A victory and a breach
   should both show defender damage and spend. Neither awards Shards
   or replaces a saved campaign. A shared challenge still has three moves.
7. Verify the six Core and six Tech icons at phone scale. Review the
   original production art and the separate optional tech_preview build.
   Check the mix on device speakers and headphones, the back gesture,
   app suspension and return, and sustained performance in a busy district.

## Expert strategy experiment

Run these separately with Godot 4.6.2 from the repository root. Use a
disposable MANANET_PROFILE_PATH. Each MATCH row records the seed,
strategy, cleared waves, first leak, purchases, kill counts and Credits.

```sh
godot --headless --path . -s tests/simulation/strategy_benchmark.gd -- --districts --focus
godot --headless --path . -s tests/simulation/strategy_benchmark.gd -- --districts --expand
```

Seeds 4242 and 1002, using three policies per build, yielded the following
Expert wins. The policies were Links off with the first Patch, Links on
with the first Patch, and Links on with Smart Auto Patch. The first
experiment capped each defense at seven or eight units.

| Build | Spiral | Arcana Plaza |
| --- | ---: | ---: |
| Rail Ballista-heavy | 0/6 | 0/6 |
| Tech only | 3/6 | 0/6 |
| Mixed relay | 6/6 | 0/6 |

Each policy won three of its twelve runs. The ledger balanced in all 36.
The Plaza relay with Links and Smart Auto Patch reached wave 60 twice
but lost while holding 22,875 and 20,666 Credits. Repeating the order
after upgrading the first eight defenders isolated the spending limit.

| Plaza seed | Defenders | Final Credits | Cleared | Integrity |
| --- | ---: | ---: | ---: | ---: |
| 4242 | 23 | 584 | 60 | 4 |
| 1002 | 21 | 641 | 60 | 4 |

Both expanded runs also reconciled every Credit. These paired outcomes
support a prompt to expand when a defense is holding a large reserve.
They give too little evidence to change prices or infer human win rates.
The optional full --districts sweep covers 864 runs across all districts
and difficulties. The table above reports only the 38 focused runs.
