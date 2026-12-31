# ManaNet

Cyber-themed tower defense game — Godot 4.6 port of the Python/Kivy TowerDefenseKivy.

**[Play ManaNet in your browser](https://mananet-play.vercel.app/)** · [Browser builds and Playwright testing](docs/WEB_PLAY.md)

## Watch a scripted gameplay demo

[![Actual S-Curve combat preview](docs/showcase/gameplay-preview.gif)](docs/showcase/gameplay.mp4)

[Watch/download the full ~21-second MP4](docs/showcase/gameplay.mp4) ·
[Capture source, method, and limits](docs/showcase/README.md)

Real Godot 4.6.2 rendering from the shipped scenes: menu → map selection →
three normal-cost Plasma Repeaters → the first wave on S-Curve. AI-operated
scripted actions run the actual simulation; the clip is silent and uses fixed
30 FPS movie time. It is a local demo, not an online playable build.

| Choose a route | Deploy and defend |
| --- | --- |
| ![S-Curve, Gauntlet, and Spiral map choices](docs/showcase/maps.png) | ![Live wave one combat with three Plasma Repeaters](docs/showcase/combat.png) |

Defend 12 districts with six Core and six Tech defenders. Kills and
wave clears pay Credits. Keep enemies away from your Cyber-Deck. Beginner, Standard, Hard and Expert end at waves
15, 30, 45 and 60. After a win, continue to the next chapter when available
or enter seeded Endless. Resume from a checkpoint, retire with a record,
and use the Threat Archive to review enemies and modifiers.

See the [playtest guide and Expert balance results](docs/FIRST_CONTACT.md).

## Getting started

- Choose **Spiral → Beginner**. Place a Plasma Repeater near the inner
  bend, then start the wave. Sentinel-07 introduces enemies as they arrive.
  Clear the fifth wave to finish the opening and claim 15 Shards once.
- Switch on **Links** before starting to try the Mana Network. A Tesla Spire
  near a Plasma Repeater activates Overcharge. Preview the line before
  committing. Each defender can maintain two links. A shorter connection
  can displace an older one. Find the other combinations under
  **Cyber-Deck → Links**. Link diagnostics cover the current play session.
- Choose **Story campaign** for the 11 missions of The Arcana Incident.
  Each chapter of this story has its own objectives and first-clear rewards.
- During combat tap **Hide tray** on a wide or short landscape display.
  Tap **Build** to reopen it. Choose **Tactical** in the Interface settings
  for fewer effects. Reduced motion takes precedence over combat effects.

## Commanding the grid

- Open **City & trials** on the home screen to see district progress. Select a
  district to focus its map card. **Records** shows recent runs, the most
  deployed defender and lineups recorded since this update.
- Drag a defender over a bend. The bright segments show how much of the
  entire route is in range, counting repeat passes. This measures distance.
  Damage, lineups and enemy speed still matter. A dashed line indicates
  stealth detection. A gold outline previews base upgrade reach.
- With **Confirm placement** enabled, drag again after pinning to fine-tune
  the position. The lens shows nearby obstacles, price, remaining Credits
  and separate stretches in range. **Snap** searches nearby valid spots.
  Only **Place** spends Credits. **Cancel** discards the preview.
- Tap a path to buy. Hold and release to inspect it first, or open **i**
  for all tiers and the defender report. On short screens you can also swipe
  the sheet title up. Confirming a second path permanently caps it at two
  tiers and locks the third. The original path can reach tier five.
- Open **Intel & Towers → Tower Codex** (**Intel** on compact screens).
  Try upgrades in purchase order, undo choices and save a favorite per
  defender on this device. Practice uses standard prices and unmodified
  towers. It never spends run Credits or changes a checkpoint.
- During a build phase use **Pause → Undo placement** or **Ctrl+Z** to
  recover the actual purchase cost. Upgrading, selling, starting combat
  or restoring a checkpoint ends the undo window.
- Open **Pause → Tactical View** to inspect ranges, stealth detection,
  targeting priority, recent support links and interrupts. Tap a unit
  or use **Next unit**. Cycle the layer to see sampled coverage gaps, overlap,
  movement control, last contact on escaping enemies and last-wave damage.
  Crosses show the last damaging hit on up to 64 escapes. Reports count
  damage to health, wards and shields up to the remaining amount. Firing
  time estimates the share of combat spent reloading. Support counts are
  applications, including refreshes. These diagnostics reset on load.
  Back returns to pause.
- After clearing waves 5, 10, 15 and every fifth wave thereafter, choose
  one of three Patches or skip. A chapter-ending Patch appears if you
  continue. Other clears still pay Credits and return to the build phase.
- **Settings → Gameplay → Smart Auto Patch** is off by default. Enable it
  to apply the suggested card automatically. You can switch it in Pause too. It weighs missing Integrity,
  available Credits and defender upgrades against the next wave. A short
  message explains the choice. It never buys a tower or starts a wave.
- Under **Settings** you can mirror the tray, scale the HUD, reduce effects,
  switch off mastery crests, or slow boss waves automatically. Drag the
  name in a defender sheet to move it.
- A saved chapter can be reopened from home. Next chapter keeps the
  current difficulty, build, Credits, Integrity and permanent Patches.
  Endless pays 6 Shards per five additional clears. Generated encounters
  begin at wave 61. Starting a new checkpoint replaces the previous one.

## Breach Lab and challenges

After defeat, open **Breach Lab** to scrub the final seconds at half speed.
The replay samples positions in simulation time and shows the actual leaks,
shields, support and detector coverage. **Practice** reloads that wave's
starting board for a one-wave experiment. In-wave purchases and input
timing can change the outcome. The replay is held in memory until the next
run or reload.

Use **Share** to copy a challenge code. Another player can paste it under
**City & trials → Challenges** and try to save the same defense with three
changes. A purchase, sale, upgrade or retarget costs one move. The code
includes the layout, seed, difficulty, modifiers and combat parameters.
It excludes account data, profile history and run identifiers. Codes are
versioned and checked for copying errors. They are editable puzzles and
carry no competitive verification.

The daily defense rotates at midnight UTC. Everyone starts the same dated
scenario with one Integrity, three changes and a fixed loadout. Every
Monday at 00:00 UTC three previous breaches return under **Challenges**.
Scroll down to **Defense Sandbox** to try any of waves 1–60 in any
district, with 50,000 Credits and unlimited changes. These one-wave
exercises leave your checkpoint, Shards and campaign records untouched.

Open **City & trials → Mastery** to track placement and kill goals for
variants and see which defenders can link. The Cyber-Deck shows how much
you still need for your next unlock.

This capture shows the opening
wave only; it does not claim a full-game clear or Android-device verification.

### Try it locally

Open `project.godot` in **Godot 4.6.2**, import its resources, and press **F5**
to start the main menu. Or from the repo root:

```sh
godot --path . --editor --import
godot --path .
```

> **Status: proprietary.** This repository is public for source visibility and
> transparency. It is **not open source** — there is no license grant to reuse,
> modify, or redistribute this code. See [LICENSE](LICENSE).

- **Stack:** Godot 4.6, GDScript
- **Package:** com.mananet.godottd
- **Build:** Open in Godot 4.6 Editor
- **Docs:** [docs/](docs/)
- **Agent instructions:** [AGENTS.md](AGENTS.md) (sole authority)
- **Project context:** [docs/PROJECT_CONTEXT.md](docs/PROJECT_CONTEXT.md)

## Setup and verification

The verification toolchain is pinned to **Godot 4.6.2**. Install Godot 4.6.2
and make it available to the verifier in either of two portable ways:

- set the `GODOT_BIN` environment variable to the Godot 4.6.2 executable, or
- put a Godot 4.6.2 binary named `godot` on your `PATH`.

No absolute workstation paths are required; the checkout can live anywhere
(including paths with spaces). From the repository root:

```sh
# Full functional audit — exits 0 clean, 1 on any failure
python tools/verify_game.py

# Headless boot smoke test
python tools/verify_game.py --quit

# Test-only negative control: injects one deliberate failure; must exit 1
python tools/verify_game.py --negative-control

# Exit-status contract tests (clean=0, injected failure=1, missing engine=2)
python tests/verifier_exit/test_verifier_exit.py
```

A failing check always produces a nonzero exit status; a printed PASS
summary is never treated as success. `python3 tools/verify_game.py --all`
runs the same gates on an isolated profile. That Linux result does not
qualify Android, Windows, or a physical device, and a simulation-step
benchmark is not a rendered frame rate.

Android export is not configured: there is no `export_presets.cfg`, CI does
not install export templates, and this tree has not been packaged or run on
a device. A device build needs Godot 4.6.2 export templates, the Android
SDK/NDK, and a debug keystore created outside the repo. The project is
landscape-only; portrait sizes load but are not a playable target. The
checked-in gameplay MP4/GIF are an older scripted capture, not proof of the
current UI. See `docs/verification/2026-11-10-corrective-campaign.md`.
