# Pre-game menus

Start at **Play** to browse sectors. Use a swipe, wheel, the named controls under the cards, or left and right on a focused Play button. The indicator shows which cards are in view. The pink dot marks the entrance and the gold dot marks the exit. The same map ID selects the scene and supplies the route, difficulty, deployment bonus and tip.

Tap the mode above the map cards to cycle Beginner (15 waves, 10 hits), Standard (30, 8), Hard (45, 6) and Expert (60, 4). The shown capacity includes the current loadout. Map bonuses and starting Credits stay with the sector. Each fresh start begins at wave 1. **Resume** restores the saved sector, mode, defender choices, Patches and economy. There is one active checkpoint. A later checkpoint replaces it.

Open **Threat Archive** from the home screen to review first appearances, counter suggestions and defeats. An enemy you saw but failed to destroy appears with zero defeats. Unseen threats remain silhouettes. Records update when a checkpoint or result saves.

**Cyber-Deck** shows the Shard balance. Unlock starters in order, then equip one. Upgrades apply automatically. Select purchased challenges under the map cards. Both placement and kill goals count toward a variant. Equip one variant per defender. Changing a setting or equipping an item preserves the list and its focused control.

The old free-choice offer has no selection step in `RunSetup`. Geomancer already unlocks through its play goals. The two redundant charges are disabled in the catalogue. Existing profile entries and save format are preserved.

## Continuing a defense

After a win saves, choose **Continue** to play to the next chapter or **Endless** to remove the final goal. A continuation keeps your starting difficulty, sector, defense, Credits, Patches and Integrity. Entering Endless on wave 15 starts at 16. All routes use the authored campaign through 60. Subsequent blocks contain three pressure waves, one recovery and a boss. Every five cleared waves after Endless entry earn six Shards. See the **Threat Archive** for best Endless waves by sector, starting difficulty and route.

The game checkpoints after every fifth clear, then updates that save after the Patch choice. To stop between waves, pause during the build phase and use **Save & exit**. To close an Endless run permanently, confirm **Retire**. An earlier victory stays in your history. A failed save leaves a retry action.

## Maintenance

- Edit the short map tips in `data/maps.gd`. Keep map order and IDs in sync with `MapSelectScreen.ORDER` and the browser route list.
- The district and card landscapes sample scenery from the original illustrations. `LobbyArt` and `MapScenicThumb` contain the source rectangles. Buttons, descriptions, costs, progress meters and route lines are all drawn by Godot.
- `MenuTheme` extends the game theme. Use `MenuTheme.style` for stable hit areas and keyboard outlines. The home wordmark uses vector polygons.
- Test mouse input, selection, purchases, reset, tab offsets and keyboard reachability using `godot --headless tests/ui/InteractionTest.tscn`. Run `godot --headless tests/ui/ViewportGeometryTest.tscn` to check the sizing matrix. Use an isolated profile per test.
- Build with `bash tools/web/build.sh`. With Playwright and Chromium installed, run `python3 tools/web/play.py --menus` for the pre-game browser journey. Use `--touch-menus` for a separate Chromium mobile swipe and launch check. Add `--url https://mananet-play.vercel.app/` to check the deployed build. The read-only HUD locates controls while Playwright supplies real mouse and keyboard events. Screenshots go to `build/evidence/`.
