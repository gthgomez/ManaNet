# ManaNet P0–P4 implementation plan

The goal is to let players read the next threat, make a useful change to their defense, and see whether it worked. A newcomer gets a complete 15-wave game. A returning player can take the same defense into later chapters or start a harder challenge. Each milestone below should leave a playable build.

Planning baseline — [ManaNet main at c643002](https://github.com/gthgomez/ManaNet/tree/c643002003814c333771fc90c7f2e463320472bc). Read `AGENTS.md`, `docs/PROJECT_CONTEXT.md`, `docs/IDENTITY_AND_UX_DIRECTION.md`, `docs/MENUS.md`, `docs/ARCANA_PLAZA.md` and `docs/WEB_PLAY.md` in the checkout. Check the original gameplay concept at `art/references/authoritative/nov-2026/reference_c_gameplay.png` when reviewing visual changes.

## Decisions for this proposal

| Run selected on the map screen | Victory wave | Base lives to test | Extra enemy modifiers |
| --- | ---: | ---: | --- |
| Beginner, selected by default | 15 | 10 | Introduce sparingly |
| Standard | 30 | 8 | Up to one |
| Hard | 45 | 6 | Up to two, introduced separately first |
| Expert | 60 | 4 | Up to two, coordinated formations |
| Endless, offered after a win | No final wave | Carry remaining lives | Curated combinations within limits |

- Treat 10/8/6/4 as a balance hypothesis. A leak currently costs one life. A fresh, unmodified run starts at 100% Integrity relative to its capacity. Show the number of hits the core can take on the selection screen. Preserve explicit run overrides, Cyber-Deck bonuses and map-specific starting Credits. Keep terrain difficulty separate from the selected run.
- Keep the chosen mode and starting modifiers throughout the run. Introduce later chapter mechanics even in a continued Beginner game. Use one authored sequence through wave 60 with mode-specific variations. Direct starts begin at wave 1. Continuing from an easier victory keeps the existing map, towers, Credits, Integrity, Patches, seed and starting difficulty. Keep records for continuations distinct from direct starts on harder settings. Award the win at the selected goal. Crossing an earlier chapter in a longer run gives a checkpoint, never a forced end screen.
- At a win, offer return to menu, continue to the next available chapter and, once P4 is enabled, Endless. After 60, offer return or Endless. Endless chosen earlier plays the remaining authored waves in order before generation starts at 61. Hide unavailable choices until they work.
- Keep current tower paths, variants, user settings, map IDs and profile investments compatible. The encounter designs are original ManaNet content. Use this plan for scope and verify implementation details against the current checkout.

## P0 — Make the next decision clear and make pause reliable

1. Capture a baseline on the same build, map, viewport and combat scene. Record active and paused battlefield work, frame times and screenshots. Start with a real 15-wave Spiral run and its existing hold strategy.
2. In `simulation/core/GameState.gd`, make EMP suspend eligible enemy abilities, including Regenerator healing, for the existing disruption duration. Keep direct shield damage and the special boss hit shield distinct. Define reapplication, expiry and partial healing ticks. A blocked tick earns no deferred healing. Cover this at 1×, 2× and 3×.
3. In `scenes/GameScreen.gd` and `rendering/GameRenderer.gd`, stop per-frame battlefield updates, event consumption and redraw requests on true pause. Keep the HUD, pause menu, settings and input responsive. Inspect the Arcana 2D district, animated shader clock, effects and overlay separately. Its one-shot background may already be cached. If the GPU keeps rendering the world, cache a single frame or use a paused world viewport. Refresh once on resize. Preserve the simulation clock and refresh normally on resume. Avoid recurring texture readbacks.
4. In `ui/controllers/TowerDetailsOverlayController.gd`, compact controls and `data/upgrade_paths.gd`, show path name, current → next tier, the main change, price and lock reason. Keep purchase actions visible. Put full tiers and secondary stats behind a tap. Source values from the same calculations as combat and buying. For example, Grid-Toxin 1 → 2 gives 8% → 11% root chance for 1.2 seconds. Support all six towers, variants, max tiers, unaffordable actions and path restrictions.
5. Add a compact, native incoming-wave strip with enemy icons, one plain-language warning and an actionable counter. While the current selector is random, show only guaranteed bosses and possible threats. Never draw extra random numbers to populate the UI. P1 supplies exact scheduled groups.

**Exit checks** — At 568×320, 900×600 and 1280×720 the price and purchase button stay visible and all details work by touch. Pause mid-projectile for 30 seconds, open settings, resize, then resume with unchanged state and no catch-up. Verify zero repeating battlefield update calls while idle and paused, and record actual render measurements separately. Verify a disabled auto-pause setting still allows live tower inspection. Clear a normal Beginner run.

## P1 — Make waves predictable and build the first three new enemies

1. Define data for enemy IDs, names, base stats, abilities, modifier eligibility, visual keys, counter tags and threat cost. Preserve old IDs with aliases where needed. Separate speed from stealth so an early runner is a fair introduction. Keep all combat and scheduling logic in UI-free `simulation/`.
2. Define run rules and ordered spawn groups with start time, interval, count, enemy ID, modifiers and boss metadata. Generate a single immutable schedule per wave from seed, map, mode and wave. The HUD, preview, spawner, victory logic, Patch milestones and tests read it. Label summons as conditional. Keep combat, offer and cosmetic randomness isolated.
3. Migrate 1–15 first. Replace duplicated assumptions around `MAX_WAVE`, boss lists, win text and reward thresholds. Require all scheduled groups and live summons to resolve before victory. Preserve the viable opening budget. Teach stealth and shields with visible warnings and affordable counters.
4. Build and test Splitter, Restorer and Ward Weaver in controlled encounters before enabling Standard. Bound summon depth, support range, heal rate and shield stacking. Summoned children cannot create infinite Credits or recursively split. Give each ability an interruptible cue and at least two viable responses.
5. Extend `tools/web/play.py` beyond its hardcoded 15-wave loop and result check. Preserve current CLI defaults, menu and touch tests. Read the visible goal, result and preview. Provide mode, continuation and finite test-stop options for the later releases. Add a counter-aware strategy alongside the existing hold comparison. Only player input changes the game. Update `.github/workflows/web-play.yml` with selectable mode and route, keep quick pull request checks separate from long sessions and archive each run under a unique path. A loss in a comparison run should be recorded as a loss without preventing other tests.

**Exit checks** — Validate invalid IDs, timing, incompatible modifiers, seed replay, preview parity, boss placement and child accounting. Verify all four maps still support a fresh-profile 15-wave clear. Record the first leak, outcome and Credits for both holding and adapting, including losses. Previewing or opening a menu must leave the schedule unchanged.

## P2 — Ship Standard and prove that a longer run works

1. Add Beginner and Standard to `scenes/MapSelectScreen.gd`. Carry the choice through run setup, restart, pause, HUD, results, progression and browser flows. Keep the map carousel easy to swipe. Supply a single definition of the 15/30 objectives.
2. Author 16–30 using the roster below. Alternate teaching, pressure, recovery and boss waves. Wave 18, The Convoy, puts a Restorer behind tanks with runners following. Wave 28, Fragment Storm, sends three Splitter bursts with gaps. Telegraph enemy abilities before they can cause unavoidable leaks.
3. Replace unchecked extrapolation of enemy count, HP, speed, kill rewards and clear bonuses with measured curves. Track time to spawn, live count including summons, first leak, Credits held, purchase choices and clear rate by map. Limit runaway permanent Patch stacking. Keep short-lived Patch durations accurate. Make routine choices quick and reserve fuller drafts for milestone waves.
4. In `autoloads/Progression.gd`, `scenes/GameScreen.gd` and the end screen, separate a secured victory from ending the run. Use a durable run ID, checkpoint ID and persisted reward ledger. Commit the win and rewards together before displaying them as saved. Credit only incremental rewards, tower statistics and unlock progress afterward. A later loss never erases a win. A failed save remains retryable. Preserve old profiles and prior failure handling.
5. Offer save and resume at safe, between-wave checkpoints. Persist run rules and version, map, next wave, seed and relevant random streams, defenses, targeting, upgrades, economy, Integrity, Patches, pending choices and reward state. Resume without repeating a grant, a shop or a wave. Test unsupported and corrupt saves in an isolated profile.
6. Produce original Blender models, animations, modifier effects and legible reduced-motion alternatives. Extend `tools/arcana/foundry.py` and `rendering/arcana/Units.gd`. Retain the fixed-camera 2D runtime with pre-rendered transparent 256 px regular and 384 px boss frames, direction changes, animated poses and effects. Start with the support convoy and its visible healing link. Provide distinct silhouettes, cues that work without color, mobile fallbacks and a size/performance comparison. Honor the repository art promotion rules. Integrate new approved assets without overwriting shipped art. Record which candidates still need review.

**Exit checks** — Complete direct Standard and Beginner → 30 in the exported game. Compare the same convoy with and without a counter and document a measurable benefit, such as fewer leaks or faster clearance. Test victory → save failure → retry → reload → continue → loss, with one award for each earned milestone. Confirm direct and continued records stay separate.

## P3 — Complete Hard, Expert and the Threat Archive

1. Enable 45 and 60 only with complete chapters, all six remaining boss encounters, working saves and visual cues. At wave 39, Ghost Protocol, send armor before Ghostblades. At wave 59, System Collapse, combine previously taught threats. Give The Singularity three clearly signaled phases covering shields, summons and focused damage.
2. Add six reusable modifiers. Veiled requires detection. Fortified adds armor. Regenerating restores health. Overclocked increases speed. Barrier supplies a shield. Volatile releases bounded children. Show distinct shapes and effects. Introduce each alone before combining, cap at two through wave 60 and reject combinations that eliminate affordable counterplay. Prevent recursive Volatile chains and support loops.
3. Integrate the Threat Archive beside the Cyber-Deck with encounter-based discovery, a turntable made from rendered frames or a lightweight portrait, ability, first appearance, counter paths, defeat counts and short lore. Use the same definitions as previews. Show silhouettes for undiscovered entries and load detailed frames on demand.
4. Finish the art and animation pass across the roster and four maps. Validate readable enemy size, contrast, motion, impact cues and boss health bars at gameplay zoom. Compare build size, startup and frame times against P0.

**Exit checks** — Verify 18 distinct regular enemy IDs, 12 encounters and 60 authored schedules. Complete direct 45 and 60 and continue a previous win to 60. Checkpoint reloads must preserve the next wave, offers and stats. Confirm the archive survives relaunch and unlocks only encountered threats.

## P4 — Add bounded, reproducible Endless play

1. Offer Endless after any completed goal. Use authored schedules through 60. At 61 generate from a seeded library of formations with costs, minimum wave, compatibility rules, support limits and a guaranteed fallback. Generate on demand. Keep a reproducible record of seed, rules version, map, starting mode and wave.
2. Start with three pressure waves, one recovery and a boss per five-wave block. Calibrate the first block to wave 60. Test about 8% more threat per block as an initial hypothesis. Cap speed, simultaneous enemies and summons, spawn time, ability frequency, status stacking and visual effects. Spend excess budget on stronger eligible enemies within safe numeric ranges. Use stable high-wave math and bounded generation work.
3. Persist best waves per map and starting mode, keep continuation provenance, and award only new milestone deltas. Provide save, resume and retire. Avoid retaining the history of every generated wave.
4. Sweep multiple seeds through at least 1,000 generated wave definitions. Reject impossible schedules, unbounded loops, invalid budgets and numeric overflow. Run actual combat soaks separately and measure memory, frame time, duration and live enemies. Exercise an uninterrupted browser continuation through wave 65 or later, including a generated boss and a checkpoint. Verify reload on an additional run.

**Exit checks** — Verify 60 → 61, 64 → 65, identical replay for the same inputs, varied encounters across seeds, finite work per wave, correct records after retiring or losing, and no duplicate reward after restart. Report generated waves, simulated combat and browser clears as separate evidence.

## Encounter reference

The following are proposed first appearances. Retain the six recognizable regular enemies, splitting the existing Scout into a visible runner and a stealth specialist. Five more regular types arrive by 30, four more by 45 and two more by 60.

| Wave | Enemy | What the player sees | Response to teach |
| ---: | --- | --- | --- |
| 1 | Bitling | Basic walker | Cover a bend |
| 2 | Fragment | Tight group | Area damage |
| 3 | Dashling | Visible runner | Rapid fire or slow |
| 4 | Ironclad | Armor plating | Kernel Pierce or sustained fire |
| 6 | Specter | Stealth | Laser Focus or a detector |
| 8 | Sky Wraith | Flying, veiled threat | Detection and overlapping coverage |
| 11 | Aegis Brute | Energy shield | EMP or concentrated damage |
| 16 | Splitter | Releases three Fragments | Splash or a second line |
| 18 | Restorer | Visible healing link | Rear targeting or EMP |
| 21 | Ward Weaver | Temporary allied shields | EMP or burst damage |
| 24 | Phase Runner | Brief, telegraphed phase | Slow before phasing or cover its exit |
| 27 | Mana Leech | Local attack-speed penalty | Range or disruption |
| 31 | Prism Guardian | Temporary resistance to repeated tower types | Mix damage sources or stagger attacks |
| 34 | Nullcaster | Warns before suppressing nearby towers | Separate towers or interrupt |
| 37 | Ghostblade | Fast, armored and veiled | Reveal plus armor penetration |
| 41 | Brood Engine | Periodic, limited Fragment spawns | Focus fire or area coverage |
| 46 | Chronophage | Pulses haste to escorts | Slow or disrupt |
| 51 | Void Sentinel | Switches armor and shields | Combine piercing with EMP |

| Wave | Boss | Signature mechanic |
| ---: | --- | --- |
| 5 | The Gatekeeper | Breakable hit shield |
| 10 | The Hive Mother | Releases a swarm on defeat |
| 15 | The Regenerator | Interruptible self-healing |
| 20 | The Iron Colossus | Breakable armor layers |
| 25 | The Phantom King | Visible and stealthed phases |
| 30 | The Corrupted Archon | Summons healers and shield support |
| 35 | The Brood Queen | Waves of bounded reinforcements |
| 40 | The Null Architect | Signaled suppression zones |
| 45 | The Eclipse Dragon | Armored and airborne phases |
| 50 | The Time Devourer | Accelerates escort formations |
| 55 | The Void Emperor | Rotates defenses with readable cues |
| 60 | The Singularity | Shield, swarm and exposed core |

## Verification and handoff

Use a fresh, isolated profile for tests, including autoload startup. For direct commands set `MANANET_PROFILE_PATH` to a disposable profile. Use current repo instructions if command names move.

```sh
python3 tools/verify_game.py --all
godot --headless -s scripts/benchmark.gd
godot --headless -s tests/simulation/strategy_benchmark.gd
godot --headless -s tests/simulation/economy_probe.gd
QA_SIZES="568x320 900x600 1280x720" xvfb-run -a tools/qa/capture_matrix.sh docs/qa/captures
```

Run the repository's visual checkpoint smoke test for sprite work. Follow `docs/WEB_PLAY.md` for Playwright. Build a fresh web export with `bash tools/web/build.sh` when the matching editor and templates are installed, or `bash tools/web/bootstrap.sh` on a clean Linux host. The browser runner serves that local export. With the current runner, these are baseline examples.

```sh
python3 tools/web/play.py --menus
python3 tools/web/play.py --touch-menus
python3 tools/web/play.py --map spiral --hold
python3 tools/web/play.py --map spiral --speed 3
```

- For each release, play newly enabled goals in the browser. By P4, cover S-Curve, Gauntlet, Spiral and Arcana Plaza at all four direct goals. Include real wins, a deliberate loss, restart, continuation, failure recovery and the 61–65 transition. Use normal clicks, touch, keyboard and visible HUD information. Do not force waves, funds, kills, saves or victories. Keep deterministic fault injection in separate tests.
- Compare the unchanged hold strategy with counter-aware placements over comparable runs. Record map, mode, build, seed where available, start/end wave, outcome, time, first leak, remaining Integrity, unspent Credits, strategy and a short account of which choices mattered. If either strategy dominates every chapter, retest encounter pacing and economy before broad stat changes.
- Update map, run and web documentation alongside the code. Keep commits independently reviewable. Include commands and results, browser traces, before/after captures, profile migration checks, measured performance, art review state and remaining risks. Report failures and untested platforms explicitly. A generated schedule, a simulation result and an input-driven browser victory answer different questions.
