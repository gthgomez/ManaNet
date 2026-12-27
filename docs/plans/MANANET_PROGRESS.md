# ManaNet campaign implementation ledger

Continue on [PR 28](https://github.com/gthgomez/ManaNet/pull/28) from main c643002. [Assignment](https://github.com/gthgomez/ManaNet/blob/docs/mananet-p0-p4/docs/plans/MANANET_AGENT_PROMPT.md) · [Acceptance matrix](https://github.com/gthgomez/ManaNet/blob/1fafbe4c4061200a9bbf33881955eff02f5f162c/docs/plans/MANANET_P0_P4.md)

A check marks code pushed. Exit evidence is tracked separately. Nothing released.

## P0 — verified in Linux CI and Chromium at a6ac5b2

- [x] Instrument pre-change Spiral hold on a separate QA branch, 3a9f0b1, [baseline run](https://github.com/gthgomez/ManaNet/actions/runs/52049973617). Never merge that branch.
- [x] EMP regeneration and speed regression, feedb4f and 171c2a1. Reapplication extends to the later deadline. Preserve pre-hit fractions. Only time after expiry earns healing. Shield damage and hit shields keep their existing rules.
- [x] Detached stat projections, shared combat values, path previews and purchase controls, 52af95e, 317dc84, c43734a and aa49dfe.
- [x] Paused world viewport and HUD integration, add133c and b9b492e. Incoming hints use existing frames and no random draws. No art or save files changed.
- [x] Read-only browser counters, timed probe and review workflow, b0ea30f, 856c8e3 and dad1723.
- [x] Fix [export parse failure](https://github.com/gthgomez/ManaNet/actions/runs/52050272457) with f748d17. Add projection and resume regression checks in b22fd46.
- [x] 12af0ff restores 48 px controls. [CI](https://github.com/gthgomez/ManaNet/actions/runs/52050568089) and asset checks passed. Simulation step p50/p95/p99 measured 0.608/0.753/0.850 ms.
- [x] Chromium, 720×480, Spiral 3×, seven max-base Rail Ballistas. Both comparison checks ended red because the runner requires victory. [Baseline screenshots](https://github.com/gthgomez/ManaNet/actions/runs/52049973617/artifacts/17952870207) and [12af0ff screenshots](https://github.com/gthgomez/ManaNet/actions/runs/52050568087/artifacts/17952935837). Both lost on 15. From wave 1 ready to result including pause, 379 s and 373 s. Entered 15 with 12/10 Integrity and 10,646 Credits versus 14/10 and 9,818. First exact leak and final balance unavailable. Random offers differed.
- [x] Wave 3 active and paused browser rAF p50/p95 in ms. Baseline 50.0/66.7 and 50.1/83.2. Review 49.9/50.1 and 50.0/83.3. Baseline lacked engine counters. [Review log](https://github.com/gthgomez/ManaNet/actions/runs/52050568087/job/160940417532) shows 39 active updates, zero repeated paused updates or battlefield draws over 563 frames, 75 paused draw calls per sampled frame, sim time fixed at 58875 ms. No browser speedup demonstrated.
- [x] [Browser run](https://github.com/gthgomez/ManaNet/actions/runs/52051742251) and [screenshots and HUD history](https://github.com/gthgomez/ManaNet/actions/runs/52051742251/artifacts/17953246205). b82f47e, bb70bf1 and 2aa2418. Grid-Toxin purchase at 568×320 cost 80 Credits. Expanded all three paths at three sizes. Live combat advanced with auto-pause off. Undefended Spiral leaked on wave 1 and lost on 2 after 26 s. Reinforced Spiral went to 10, 13 and 17 max-base Ballistas on waves 11, 13 and 14. Entered 15 with 5,142 Credits and 16/10 Integrity, won at 406 s including pause with no observed leaks, then returned to menu. Random offers differed. The one-type win warrants counterplay testing. The probe samples mid-combat without asserting a projectile was present.
- [x] [Full verifier, strategy, economy and captures](https://github.com/gthgomez/ManaNet/actions/runs/52051742276/artifacts/17953006185). Both Spiral seeds cleared with mage and economy strategies. Archer lost on 7 and 8. No physical-device check or manual inspection of zipped captures in this environment.
- [x] P1 schedule regression gates and four-map browser runs are recorded below.

## P1 — Beginner verification

- [x] Scheduled groups cbed23c, temporary shields 84432c7, support and spawn logic 6f703d2, preview and goal integration 94e1aa0/95d326f/d189308/d6ad3d7. Regression coverage ce18ce8. Browser player 1606d40 and comparison workflow 6753cc9.
- [x] Reproduced speed divergence (15 vs 3 cleared) and fixed fast-forward steps in 46961e3. S-Curve lost on 14 in the next check. c611a43 separated consecutive stealth groups. [Headless CI](https://github.com/gthgomez/ManaNet/actions/runs/52053691510) passed unchanged. Economy-first seed 4242 had 3, 5 and 11 lives left on S-Curve, Gauntlet and Spiral.
- [x] [First four-map browser comparison](https://github.com/gthgomez/ManaNet/actions/runs/52053691540). Values below are the last observed build balances. Holds lost on all routes. Direct counters and reinforcements changed together, with random offers. No causal claim for a single upgrade.

| Map / approach | First leak | Last wave | Seconds | Credits | Integrity | Result |
|---|---:|---:|---:|---:|---|---|
| Spiral hold | 15 | 15 | 259 | 8454 | 14/10 | Loss |
| Spiral adaptive | none observed | 15 | 349 | 3744 | 11/10 | Win, Pierce 4 and EMP 11/13/15 |
| Plaza hold | 10 | 10 | 174 | 2609 | 100% | Loss |
| Plaza adaptive | none observed | 15 | 514 | 60 | 13/10 | Win, Focus 6/7/9 and EMP 11/13/15 |
| S-Curve hold | 11 | 13 | 202 | 5676 | 20% | Loss |
| S-Curve adaptive | 12 | 13 | 242 | 5708 | 12/10 | Loss |
| Gauntlet hold | 13 | 13 | 234 | 6477 | 13/10 | Loss |
| Gauntlet adaptive | 12 | 13 | 230 | 5638 | 13/10 | Loss |

- [x] [Replay at 52a0c93](https://github.com/gthgomez/ManaNet/actions/runs/52055208576). Four adaptive wins with no observed leak. S-Curve 346 s, 2807 Credits, 15/10. Gauntlet 359 s, 2351, 13/10. Both deployed 20 defenders including EMP at (390,345) and (205,400) respectively. Spiral 362 s, 3805, 14/10. Plaza 454 s, 112, 12/10. Values are at wave 15 launch. All four holds lost. [Full CI](https://github.com/gthgomez/ManaNet/actions/runs/52055208601) passed. Browser instructions 2d5efe8.

## P2 — Standard

- [x] [PR 25](https://github.com/gthgomez/ManaNet/pull/25) follows 52a0c93. Authored groups and chapter combat 46ceb0d, 646d265, 1e6745e and 70a1a46. Serialization a765092, incremental awards 1a47051. Screens 3e09238, a4adce7, a855c36 and 91c293f.
- [x] [Nine Blender candidate sheets and masters](https://github.com/gthgomez/ManaNet/actions/runs/52057143309/artifacts/17955485328) at 076d4ef from foundry 8bae1b0. Six regular sheets of 536–584 KiB, three boss sheets about 1.2 MiB each. Twelve poses per sheet. No human promotion yet. Use CANDIDATES=1 BLENDS=/tmp/masters SAMPLES=12 DENOISE=1 blender -b --factory-startup --python-exit-code 1 -P tools/arcana/foundry.py.
- [x] [CI and full verifier at 03f8e78](https://github.com/gthgomez/ManaNet/actions/runs/52057338648) passed the 23f3653 failed save, retry, resume and loss scenario. Reproduce with an isolated profile and tests/simulation/save_faults.gd.
- [x] [Initial browser journeys](https://github.com/gthgomez/ManaNet/actions/runs/52057338663) use 8e19f21, e003ec8 and feec93e. Reproduce with python3 tools/web/play.py --mode standard --map spiral --adaptive or python3 tools/web/play.py --map spiral --adaptive --continue-to next --reload-before 17. Check all four direct maps, 18 and 28. Verify the controlled convoy regression 90af2d0.

- [x] ab84252 [full verifier](https://github.com/gthgomez/ManaNet/actions/runs/52061766214) and [five browser wins](https://github.com/gthgomez/ManaNet/actions/runs/52061766243). No observed Integrity loss. Wave 30 launch Credits and finish seconds for Plaza 308/838, Gauntlet 3455/695, S-Curve 2872/805, Spiral 6789/803 and Beginner continuation on Spiral 3900/808. Reload before wave 17 preserved HUD. The isolated convoy healed 30 HP vs 0 under EMP. Wave 28 distributes Splitters over three bursts.
- [x] Bars and pulses 627b7a4 and d605814. Confirmation handling c97ed6c and 54c7460. Income reduction ba652bf and 4fbd18b exposed two wave 30 losses. Reinvest in critical hits 7168556 and remove duplicate boss scaling ab84252. Spare Credits and reliance on Ballistas remain concerns.

## P3 — Hard and Expert

- [x] de5b483 schedules, 7be1aea and bb18f3d entities, 5dc9d3a combat, 378972e Archive, a9a4214 signals, eb87c8b regression tests, 73649df Blender candidates. 7b32345 fixes burn against phase gates and e0959a3 tests discovery persistence.
- [x] Initial [CI](https://github.com/gthgomez/ManaNet/actions/runs/52064917664), [candidate bake](https://github.com/gthgomez/ManaNet/actions/runs/52064917585) and [browser matrix](https://github.com/gthgomez/ManaNet/actions/runs/52064917631). Run python3 tools/web/play.py --adaptive --map spiral --mode expert and python3 tools/web/play.py --adaptive --map spiral --continue-to next --stop-after 60 --reload-before 46.

- [x] All 21 [Blender sheets and masters](https://github.com/gthgomez/ManaNet/actions/runs/52064917585/artifacts/17958535585) baked. Review required. Web ZIP 28,924,955 bytes at P0 and 28,957,538 at 73649df. HTTP GET to home capture 3.01 s and 2.83 s in single CI samples. [Phone replay](https://github.com/gthgomez/ManaNet/actions/runs/52066841391/artifacts/17959039049) dad3aff fixed unreadable arrows and stale menu copy. Active and paused median browser frame intervals 50 ms each. Across 559 paused frames no battlefield counter change, sim frozen at 51,849 ms.
- [x] Initial Expert Spiral hit 21/4 and S-Curve lost 10 hits on 50. fbd09a7 and 672a6fc bound healing offers and haste. 6220067 invests in reach. All nine [replays at e6d70a7](https://github.com/gthgomez/ManaNet/actions/runs/52068521245) won. Results below give launch Credits, Integrity, first observed leak and elapsed seconds at the finish. Use each job's journey.json for exact purchases. A new profile gets a fresh seed, so differences between runs include random offers.

| Map | Hard | Expert |
| --- | --- | --- |
| Spiral | 749, 8/6, none, 1160 | 8391, 6/4, none, 1244 |
| Gauntlet | 372, 8/6, none, 1129 | 3208, 6/4, none, 1471 |
| S-Curve | 951, 8/6, none, 1097 | 4846, 6/4, 30, 1562 |
| Plaza | 317, 8/6, none, 1200 | 1957, 6/4, 50, 1637 |

Beginner through Expert on Spiral finished in 1447 s with 10503 Credits at launch and 12/10, no observed leaks. The wave 46 reload retained 25/30 discoveries. Reviewed the actual Archive, 39 preview and 60 combat frames. The final swarm is visually busy. Ballista-heavy coverage remains strong on Spiral.
- [x] c581337 passed [strict zero-kill recovery](https://github.com/gthgomez/ManaNet/actions/runs/52071989816) after 0098b5c fixed JSON counts. The [repeat matrix](https://github.com/gthgomez/ManaNet/actions/runs/52071989779) also passed Expert defeat and retry at wave 1 with 300 Credits, the chapter reload and all eight direct goals.

## P4 — Endless

- [x] Generator eaf2731, combat a0bd52c and a51d57a, save format 40ea58b, reward ledger 9ddb454, victory e883e71, resume 064d503 and HUD 314e7b0. The generator samples only the current block, uses a separate seed, caps density and scales durability 8% per block for up to 60 increases.
- [x] [Linux verification](https://github.com/gthgomez/ManaNet/actions/runs/52073193109/job/161012508935) at cd373dd. c65003c swept 1280 definitions over eight seeds including extreme indices. Longest spawn window 22,330 ms. The separate 61–85 soak with eight Ballistas and extra lives used 16,269 updates, 780,448 simulated ms, 7.82 wall seconds, 480 µs mean, 1602 µs worst, +49,248 static bytes, 48 peak live and 20 max summons. 830 leaks. This is a stress fixture. 922540d checked early entry, two saves at the same boundary, reload and retirement.
- [x] [Uninterrupted Beginner](https://github.com/gthgomez/ManaNet/actions/runs/52073193132/artifacts/17962517754) and [Expert reload at 62](https://github.com/gthgomez/ManaNet/actions/runs/52073193132/artifacts/17962616941) on Spiral. Both reached the wave 66 build phase and retired. Launch 65 had 9920 Credits and 12/10, 11294 and 6/4 respectively. Elapsed 1438 and 1681 seconds, no observed leaks. Expert retained 30/30 Archive entries. Beginner exit showed 351 Shards after securing 291 at wave 15. Browser evidence and reproduction commands in docs/WEB_PLAY.md.
- [x] Visual review prompted retirement accounting e9607b1, escort labeling c216731 and record display acaab96. 3fc43af loads newly promoted sheets only from the shipped asset folder. Replay seeds b547487 and e6d4dfa. Reward verification 27efabf. The review PR carries final matrix links and results for 6ed12ca and later revisions.


## Handoff

- [x] P1 — deterministic schedules and shared rules, authored 1–15, three support enemies, browser routes and hold versus adaptive comparisons on all maps.
- [x] P2 — Standard 16–30, convoy and burst tuning, transactional checkpoint ledger, migration and save-failure recovery, Blender candidates. Human review outstanding.
- [x] P3 — Hard and Expert through 60, 18 regular types, 12 bosses, six modifiers, Archive and finale. Check every direct goal and continuation.
- [x] P4 — bounded Endless, 1,000+ generated schedules, combat soaks, provenance and retirement, browser continuation through 65 and reload.
- [ ] Review approved assets, verify deployed revision and device coverage. Do not promote candidate art automatically. Review the candidate models, especially recognition at phone scale. Confirm physical touch performance and the deployed SHA after release. Current production alias verified at c643002. The assessment of timing remains specific to software WebGL.

## Reproduce from the repository root

Use a separate disposable profile for each direct Godot command. Browser invocations use clean Chromium contexts. Archive build/evidence after each invocation.

```sh
python3 tools/verify_game.py --all
for script in scripts/benchmark.gd tests/simulation/{regression_checks,speed_parity,save_faults,strategy_benchmark,economy_probe}.gd; do
  MANANET_PROFILE_PATH="$(mktemp -d)/profile.json" godot --headless -s "$script" || exit 1
done
MANANET_PROFILE_PATH="$(mktemp -d)/profile.json" QA_SIZES="568x320 900x600 1280x720" xvfb-run -a tools/qa/capture_matrix.sh docs/qa/captures
bash tools/web/bootstrap.sh
python3 -m pip install -r tools/web/requirements.txt
python3 -m playwright install --with-deps chromium
python3 tools/web/play.py --menus
python3 tools/web/play.py --touch-menus
python3 tools/web/play.py --map spiral --hold --pause-probe
python3 tools/web/play.py --map spiral --speed 3
```
