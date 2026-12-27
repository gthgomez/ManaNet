# ManaNet implementation prompt

Copy the block below into the coding agent with access to the ManaNet repository. The linked plan contains the full enemy roster, boss schedule, progression rules and verification matrix.

```text
Implement the ManaNet P0–P4 campaign expansion in gthgomez/ManaNet. Start by inspecting the latest checkout, then write, integrate, playtest and refine the actual Godot game. Complete the phases in order. A planning response alone does not complete this assignment.

The full design and acceptance criteria are here
https://github.com/gthgomez/ManaNet/blob/1fafbe4c4061200a9bbf33881955eff02f5f162c/docs/plans/MANANET_P0_P4.md

Read docs/plans/MANANET_P0_P4.md at commit 1fafbe4c4061200a9bbf33881955eff02f5f162c via GitHub or the docs/mananet-p0-p4 branch if that file is absent locally. Use it as the feature specification for this request. Begin implementation from current main, preserving work in progress. Read AGENTS.md and docs/PROJECT_CONTEXT.md first, then relevant design, art, menu, and web-play docs. Check for features already completed and keep them working. Use the project's existing Godot 4.6.2, Blender and Chromium workflows.

Player goal
A new player should understand what is coming, see an affordable response and know why a defense succeeded or failed. Default to Beginner 15. Add Standard 30, Hard 45, Expert 60 and optional Endless, separately from map selection. Keep Credits, Integrity, Shards, Cyber-Deck and Patches consistent. Compare every visual change with the original ManaNet gameplay reference and the working Arcana Plaza screen. Use live controls, text and values.

Implementation order

P0. Capture a browser and performance baseline. Fix EMP so disruption suspends eligible abilities including Regenerator healing without catch-up. Stop recurring battlefield work during a true pause while retaining a frozen frame and live menu. Handle resize, settings, resume and auto-pause off. Make upgrades readable at 568×320 with the live current-to-next effect, cost, lock reason, visible purchase and tap-to-expand tiers. Add an honest incoming-threat preview.

P1. Keep combat and wave rules UI-free in simulation/. Introduce enemy definitions, run settings and deterministic scheduled groups shared by previews, spawns, bosses, Patches and results. Rework 1–15, teach one threat at a time and build Splitter, Restorer and Ward Weaver. Extend the actual browser player and GitHub workflow beyond their 15-wave assumptions. Keep the original hold strategy for comparison.

P2. Ship Standard and waves 16–30. Complete the roster and bosses for this chapter. Tune wave 18's healer convoy and wave 28's Splitter bursts against both basic and counter-aware play. Use one run configuration across map select, HUD, restart, pause, win, continuation and saves. Persist checkpoints, protect earned wins and grant only incremental rewards and stats across retries, reloads, losses and retirement. Preserve old saves, existing upgrades, map bonuses and settings. Use the current Blender-to-transparent-frame pipeline, including motion cues and fallbacks. Follow the repository's asset review process.

P3. Complete Hard, Expert and all 60 authored waves. Deliver 18 regular enemy types and 12 distinct bosses in total, six reusable modifiers, readable ability warnings, the three-phase Singularity finale and a persistent Threat Archive. Give dangerous mechanics multiple affordable responses. Verify their actual behavior against their descriptions. Cap simultaneous effects and support stacking. Keep visuals clear at gameplay zoom.

P4. Offer Endless after any victory. Keep the player's defenses and starting difficulty. Play remaining authored waves through 60, then generate reproducible five-wave blocks from wave 61. Limit spawn time, live units including summons, movement speed and generation cost. Save progress and separate direct-mode records from continuations. Treat 10/8/6/4 base lives and about 8% growth per block as starting experiments. Measure them before finalizing balance.

Working and verification requirements

- For each phase, reproduce the problem, add focused regression coverage, implement a playable change, run its checks and record evidence in a focused commit. Keep advancing after each passing phase. Fix failures at the source. Keep unfinished routes out of player-facing menus.
- Use isolated profiles. Run python3 tools/verify_game.py --all, relevant simulation, economy, speed, save and UI tests, visual smoke checks and the real exported game. Follow docs/WEB_PLAY.md to build the current changes. Use tools/web/play.py and normal clicks, taps and keys. HUD observation is allowed. Never mutate the game via test hooks or skip waves to claim a browser victory.
- Validate phone and desktop menus, a 30-second mid-combat pause and a resize. Compare actual battlefield work and frame times. Check S-Curve, Gauntlet, Spiral and Arcana Plaza at each released goal, then victory continuation, an intentional loss, retry after a failed save and a browser run through at least wave 65. Separately test many seeds and large wave numbers. Distinguish simulation, generated schedules, browser play and physical-device evidence.
- Compare an unchanged defense with adaptive play. Record first leak, duration, Credits, Integrity, outcome and the exact upgrade, targeting or placement decisions that mattered. Improve encounters that reward waiting, require one build, hide their counter or strain the browser. Never weaken test assertions just to make runs pass.
- Update documentation and the browser workflow with the code. Push reviewable changes using the authorized project workflow. Verify the exact deployed revision when releasing. If a dependency is blocked, proceed with independent work and state precisely what remains unverified. Keep a concise phase checklist, commit IDs, reproduction commands and next incomplete item so work can resume across sessions.

Finish with a short report by phase including evidence links, screenshots, before/after timings, browser results and honest gameplay observations. Separate implemented, tested, released and still-pending work. Begin with P0 now.
```
