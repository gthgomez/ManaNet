# Arcana Plaza art and playtest guide

The [original gameplay concept](../art/references/authoritative/nov-2026/reference_c_gameplay.png) is the visual target. Choose **Play** and **Play Arcana Plaza** from the map screen. The three earlier routes still have their original paths. The new boulevard follows the concept’s left-to-right turns. All four use the same combat, progression, prices and rewards. The short Plaza gives 300 extra deployment credits at the start, for 600 on a fresh profile. This covers more of the single-pass road before the first rush.

[![Live Arcana Plaza at wave three in Chromium](arcana-review/plaza-combat.png)](arcana-review/plaza-combat.png)

[Inspect a defender in the same match](arcana-review/plaza-inspect.png) · [Browser capture run](https://github.com/gthgomez/ManaNet/actions/runs/52013780161) · [Blender render run](https://github.com/gthgomez/ManaNet/actions/runs/52010744492)

## Production plan and design choices

1. Model the original roster at one consistent camera angle. Produce editable Blender masters and transparent Cycles renders from the same script.
2. Build the district around a real path. Reserve the skyline for the company sign, the AI mural and the facades. Leave the sight line along the road clear. Mount the portals on the route endpoints.
3. Keep all important state live. Offer the shop, build command, speed, pause and inspector as ordinary Godot controls. Test the controls with the same pointer events the browser receives.
4. Check silhouettes at 900 × 600, compare the full-width composition at 1672 × 941 and play to results. Keep the earlier sprites available when an installation lacks the new set.

### What is in the frame

- The six towers and nine intruders are real Blender models rendered to **159 transparent frames**. Three turret sheets have sixteen viewing directions. Three static towers have individual renders with animated energy effects. Nine robots have four articulated phases viewed from the side, front and rear. The side view is mirrored on westbound segments.
- The runtime uses Godot's 2D renderer and a fixed camera. It loads the sheets directly, so a web client does not require Blender or a live 3D scene. Normal and boss frames are 256 and 384 px. Ground contact, depth sorting, aim, range, muzzle positions, recoil, walk timing, hover, tint, shields and hit flashes follow live combat. A switch to real-time meshes would require a different lighting and performance budget.
- The building walls, gates, planting beds, wordmark and technical silhouettes come from the project-owned reference. Courtyard.gdshader blends the facade and foreground masks into a tiled floor in a one-shot viewport. The arena, units, route, prices, controls, bars and inspectors are drawn at runtime. The painting's demonstration stats are never displayed as the player's stats.
- Conduit.gdshader lights a triangle strip along the real waypoints. Small corner fillets are visual only. The dashed ring uses the tower's actual circular range so that its coverage remains accurate on the game board.
- The command slot on the left shows **Start Wave** while building. It becomes the Defender Dock label during combat. The short-screen variant keeps a separate launch button. Tap the base or the visible weapon to inspect a tower. The inspector retains the additional path choices, targeting and resale actions from the live game.
- The concept depicts a staged twelve-wave match. Here the user buys each unit with earned credits, advances through fifteen waves, and can change the layout at any time. The composition and coverage therefore depend on play, aspect ratio and current upgrade choices.

## Rebuild the masters

Run the manual **Arcana 3D** workflow. It renders with Blender's Python module and uploads the masters and runtime PNGs for review. It has read-only access. For a local bake with Blender 5 and Cycles, run the following from the repository root.

```sh
ART_OUT=/tmp/arcana/png BLENDS=/tmp/arcana/masters SAMPLES=28 DENOISE=1 \
  blender -b --factory-startup --python-exit-code 1 -P tools/arcana/foundry.py
```

Use `ONLY=archer,Enemy` for a small proof. Set `DENOISE=0` if the local Blender package lacks Open Image Denoise. The master files are ordinary editable scenes with the camera, materials, lights and posed geometry for each sheet. Review the alpha margins and check the silhouettes in combat at native display size. Keep the earlier `assets/sprites` source and production sets intact.

Open `compare.html` beside the game in the web export to compare the concept with these unedited captures. The page and full-size images load separately from play.

## Reproduce the browser checks

Use Godot 4.6.2 with Web export templates and the Python dependencies from `tools/web/requirements.txt`. The browser test reads visible control labels and positions through the opt-in `#playtest` observer. It never creates towers, injects gold or chooses outcomes through a simulation API.

```sh
bash tools/web/build.sh
python3 tools/web/play.py --map spiral
python3 tools/web/play.py --map plaza
python3 tools/web/play.py --showcase
```

The first two commands after export play to a results screen. A defeat is a failed run, with screenshots in `build/evidence`. The showcase stops after buying the six different defenders and capturing the battle and the inspector at reference resolution. Runs can differ with enemy rolls and patch offers. Use the **Browser playtest** workflow to run an individual route remotely or choose the showcase capture.
