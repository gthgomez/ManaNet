# ManaNet campaign implementation ledger

Continue on [PR 23](https://github.com/gthgomez/ManaNet/pull/23) from main c643002. [Assignment](https://github.com/gthgomez/ManaNet/blob/docs/mananet-p0-p4/docs/plans/MANANET_AGENT_PROMPT.md) · [Acceptance matrix](https://github.com/gthgomez/ManaNet/blob/1fafbe4c4061200a9bbf33881955eff02f5f162c/docs/plans/MANANET_P0_P4.md)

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
- [ ] Next, check P1 schedules against all existing regression gates and repeat four-map browser runs.

## Remaining phases

- [ ] P1 — deterministic schedules and shared rules, authored 1–15, three support enemies, browser routes and hold versus adaptive comparisons on all maps.
- [ ] P2 — Standard 16–30, convoy and burst tuning, transactional checkpoint ledger, migration and save-failure recovery, Blender candidates and human review.
- [ ] P3 — Hard and Expert through 60, 18 regular types, 12 bosses, six modifiers, Archive and finale. Check every direct goal and continuation.
- [ ] P4 — bounded Endless, 1,000+ generated schedules, combat soaks, provenance and retirement, browser continuation through 65 and reload.
- [ ] Review approved assets, verify deployed revision and device coverage. Do not promote candidate art automatically.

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
