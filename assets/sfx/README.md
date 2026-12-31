# ManaNet audio

The soundtrack and all 21 effects are original procedural renders made with
Motif Atlas 2.0.0. No sampled recordings or external tracks are required.
The game ships the Ogg files and has no runtime engine dependency.

## Black Relay

Motif Atlas supplies the D Phrygian score. The offline synth in
[black_relay.py](../../tools/audio/black_relay.py) turns its bass notes into
a pulsing power grid. A half-time kick and metallic snare mark the arrival
of intruders. A distorted two-register alarm answers them during boss waves.
The 120 BPM loop lasts 32 bars (64 seconds). The backing, beat and
melody share the same transport. Build mode drops the beat, waves restore
it, and bosses bring the lead forward. Pause lowers the backing. The main
menu mute covers music and effects. Adjust them separately under Settings
→ Audio & motion.

## District arrangements

Up to one additional track follows the Black Relay beat. The menu and city
have distinct cues. Early attacks, the blackout and tunnel routes, late
waves and low Integrity have different rhythms. Bosses override those
layers and the final encounter has its own arrangement. Victory and defeat
play eight-second endings. Rail, servo, arc and pulse effects share a
145 ms cooldown so adding defenders does not drown out warnings. Linking
and breaking a shield have their own cues.

## Rebuilding

Use a local build of Motif Atlas, Node.js, and Python 3 with numpy, scipy and soundfile.

```sh
python tools/audio/atlas.py /path/to/dist-engine/index.js /tmp/mananet-audio
python tools/audio/district_score.py /path/to/dist-engine/index.js /tmp/mananet-audio
```

The generator runs offline in Node.js and Python. It writes the editable
score to score.json and validates the lengths and peaks of decoded renders.
Review the mix and copy the Ogg files from music/ and sfx/ into their
matching folders under assets/. The cue table in atlas.py defines tuning
and peak targets. Frequent events like enemy deaths sit below warnings
and purchases. The older generate_sfx.py produces the legacy sound set.
