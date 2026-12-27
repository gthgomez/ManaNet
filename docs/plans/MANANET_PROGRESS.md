# ManaNet campaign implementation ledger

Continue on [PR 23](https://github.com/gthgomez/ManaNet/pull/23) from main c643002. [Assignment](https://github.com/gthgomez/ManaNet/blob/docs/mananet-p0-p4/docs/plans/MANANET_AGENT_PROMPT.md) · [Acceptance matrix](https://github.com/gthgomez/ManaNet/blob/1fafbe4c4061200a9bbf33881955eff02f5f162c/docs/plans/MANANET_P0_P4.md)

A check marks code pushed. Exit evidence is tracked separately. Nothing released.

## P0 — in review

- [x] Instrument pre-change Spiral hold on a separate QA branch, 3a9f0b1, [baseline run](https://github.com/gthgomez/ManaNet/actions/runs/52049973617). Never merge that branch.
- [x] EMP regeneration and speed regression, feedb4f and 171c2a1. Reapplication extends to the later deadline. Preserve pre-hit fractions. Only time after expiry earns healing. Shield damage and hit shields keep their existing rules.
- [x] Detached stat projections, shared combat values, path previews and purchase controls, 52af95e, 317dc84, c43734a and aa49dfe.
- [x] Paused world viewport and HUD integration, add133c and b9b492e. Incoming hints use existing frames and no random draws. No art or save files changed.
- [x] Read-only browser counters, timed probe and review workflow, b0ea30f, 856c8e3 and dad1723.
- [x] Fix [export parse failure](https://github.com/gthgomez/ManaNet/actions/runs/52050272457) with f748d17. Add projection and resume regression checks in b22fd46.
- [ ] Next, verify CI and browser results on current head. Compare the baseline and current 720×480 Spiral wave 3 hold at 3×. Record first leak, duration, Integrity, Credits and end screen. Report animation-frame intervals separately from renderer calls and simulation time.
- [ ] Check a live projectile, 30-second pause, responsive settings, resize, resume, disabled auto-pause, actual touch purchases and tier text at 568×320, 900×600 and 1280×720. Check a fresh Beginner victory. Review screenshots against Arcana Plaza and the gameplay reference.
- [ ] Record full verifier, economy, strategy and performance results, then remove temporary branch-specific test routing. No physical-device results yet.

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
