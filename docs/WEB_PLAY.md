# Play ManaNet in a browser

[Launch the game](https://mananet-play.vercel.app/). Use a WebGL 2 browser with hardware acceleration where possible. Click Play, choose Spiral, select a tower, click on the map and press Start Wave. A second click on an armed tower card cancels placement. The browser has its own save storage. A fresh Playwright context starts with a clean profile.

## Run the automated player

From the repository root on Ubuntu 24.04, install the browser in a virtual environment.

```sh
python3 -m venv .venv
source .venv/bin/activate
pip install -r tools/web/requirements.txt
python -m playwright install --with-deps chromium
python tools/web/play.py --url https://mananet-play.vercel.app/
```

Add `--headed` to watch the run from a graphical desktop or `--manual` to take control yourself. On a server without a display, use the default headless Chromium. The game still renders every frame using WebGL. For a normal desktop playthrough without automation, open the launch link directly.

The automated route selects Spiral, clicks the 3× speed button, builds seven Rail Ballistas, buys base upgrades and takes the first offered Patch. It reinforces with three more Ballistas before wave 11 and another three before wave 13. It uses the live shop, including continuous placement. Beginner groups come from the seeded schedule. The player reads the HUD goal and leaves Patch rolls untouched. It requires a victory at the visible goal and a successful return to the menu. A defeat preserves the end screen and fails the victory check. Use `--hold` to test the original seven-tower Spiral strategy without late reinforcements. Other routes are available via `--map gauntlet` or `--map s-curve`. Use `--speed 1` for regular speed. These are strategies to try, with no guaranteed wins.

Use `--adaptive` to respond to the incoming hint. The player buys Kernel Pierce for armor, Laser Focus for stealth when a Repeater is available, and EMP for shields or healing when a Spire is in range of the route. This strategy also reinforces, so its results cannot isolate the contribution of a single upgrade. Use `--hold --comparison` to keep the seven-tower cap and record a genuine loss without suppressing input failures. `--undefended` expects defeat. `--pause-probe` samples browser animation intervals and engine counters on wave 3 before and during 30 seconds of pause, changes a setting twice and resizes before resuming.

```sh
python3 tools/web/play.py --map spiral --mode beginner --adaptive --evidence-dir build/evidence/spiral-adaptive
python3 tools/web/play.py --map spiral --hold --comparison --evidence-dir build/evidence/spiral-hold
python3 tools/web/play.py --map plaza --stop-after 5 --evidence-dir build/evidence/plaza-five
```

Each journey.json records visible purchases, wave outcomes and the first observed Integrity drop. An early stop is a partial playthrough. The runner rejects missing mode or continuation controls. Only use those routes when the game presents them.

Screenshots go to `build/evidence/` and wave summaries go to stdout. Archive the directory before repeating a run if you want to keep previous screenshots. A compact window or slow software graphics can affect timing. Check the last screenshot and the console if a click times out.

## Build and serve a local copy

On Linux x86-64 with Bash, Python 3, curl and coreutils, run the following commands.

```sh
bash tools/web/bootstrap.sh
python tools/web/play.py
```

The bootstrap downloads Godot 4.6.2 and its official export archive, verifies SHA-512 checksums and installs only the single-threaded Web release template in the build cache. With the matching editor and templates already installed, use `bash tools/web/build.sh` instead. Set `GODOT_BIN` if the editor is outside PATH.

The runner serves the local export on a temporary loopback port. To keep the server running for manual play, use `python3 -m http.server 8040 --bind 127.0.0.1 --directory build/web` and visit [localhost](http://127.0.0.1:8040/). Opening the HTML directly from disk will fail.

## How it works

The builder stages the runtime directories and the two menu artwork dependencies outside the working tree. It adds a Web-only observer and a single-threaded export preset to this copy. The original Godot project settings and the desktop and Android builds stay unchanged.

Godot draws the entire interface on a canvas. Opening the game with the `#playtest` fragment enables a one-way snapshot of visible control text, centers, disabled flags and board layout in `window.manaHUD`. Playwright reads those coordinates and sends mouse events. The observer has no game commands, no access to enemy rolls and no save writes. Ordinary visits leave it off.

## Continuous testing and deployment

Use [Browser playtest](https://github.com/gthgomez/ManaNet/actions/workflows/web-play.yml) → Run workflow to build a chosen revision. The job uploads the playable static files as `mananet-web` and screenshots as `browser-evidence`. The Linux runner uses Chromium with software WebGL, so a run may take considerably longer than on a gaming PC.

The Vercel project is `mananet-play`. Its build command is `bash tools/web/bootstrap.sh`, its output directory is `build/web` and it needs no package install command. Only deploy the contents of the web output directory. Serve the WASM file as `application/wasm` over HTTPS.

## Campaign and Endless evidence

Build this branch with `bash tools/web/bootstrap.sh` before testing locally. The public deployment may serve a different revision. The following commands use a clean browser profile for each invocation.

```sh
for mode in beginner standard hard expert; do
  for sector in s-curve gauntlet spiral plaza; do
    python3 tools/web/play.py --adaptive --mode "$mode" --map "$sector" --evidence-dir "build/evidence/$sector-$mode" || exit 1
  done
done
python3 tools/web/play.py --mode expert --undefended --evidence-dir build/evidence/retry
python3 tools/web/play.py --adaptive --continue-to next --stop-after 60 --reload-before 46 --evidence-dir build/evidence/chapters
python3 tools/web/play.py --adaptive --continue-to endless --stop-after 65 --evidence-dir build/evidence/uninterrupted
python3 tools/web/play.py --mode expert --adaptive --continue-to endless --reload-before 62 --stop-after 65 --evidence-dir build/evidence/reload
```

The player reads the visible wave goal and clicks only enabled controls. It uses a planned layout, generally favors Ballistas, reacts to counter hints, and buys reach after 30. The first available Patch is a simple heuristic. A reload uses Save & exit before the named wave, opens the Archive, refreshes Chromium, checks discovery count and resumes. Compare the Credits, Integrity and wave labels on both sides of the refresh. Checkpoint payload corruption, blocked writes and retry belong in the isolated save suite.

At 65 the Endless test must reach the next build phase and confirm retirement. A finite stop during another mode only documents progress. Each run archives screenshots and journey.json. Capture timestamps measure wall time including player actions and screenshots. Use the browser trace for first observed leaks and simulation diagnostics for precise timing. Software WebGL and emulated touch do not establish device performance.
