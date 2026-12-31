# ManaNet audio

The soundtrack and all 15 effects are original procedural renders made with
Motif Atlas 2.0.0. No sampled recordings or external tracks are required.
The game ships the Ogg files and has no runtime engine dependency.

## Signal Grid

A 120 BPM D minor loop lasts 32 bars (64 seconds). The backing, beat and
melody share the same transport. Build mode drops the beat, waves restore
it, and bosses bring the lead forward. Pause lowers the backing. The main
menu mute covers music and effects. Adjust them separately under Settings
→ Audio & motion.

## Rebuilding

Use a local build of Motif Atlas, Python 3 with numpy, soundfile and
Playwright, and Chromium. Set ATLAS_BROWSER=msedge to use installed Edge.

```sh
python tools/audio/atlas.py /path/to/dist-engine/index.js /tmp/mananet-audio
```

The generator intercepts browser requests locally. It writes the editable
score to score.json and validates the lengths and peaks of decoded renders.
Review the mix and copy the Ogg files from music/ and sfx/ into their
matching folders under assets/. The cue table in atlas.py defines tuning
and peak targets. Frequent events like enemy deaths sit below warnings
and purchases. The older generate_sfx.py produces the legacy sound set.
