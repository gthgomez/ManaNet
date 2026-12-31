"""Rebuild ManaNet audio with Motif Atlas 2.0.0 and Node.js.

python tools/audio/atlas.py /path/to/dist-engine/index.js /path/to/output
Requires numpy, scipy and soundfile.
Review the mix before copying just music/ and sfx/ into assets/.
"""
import json
import subprocess
from pathlib import Path
import sys

import numpy as np
import soundfile as sf

from black_relay import RATE, arrange


# (preset, semitone offset, peak dB). Keep rapid events behind placement feedback.
CUES = {
    "btn_press": ("ui-click", -3, -18),
    "tower_place": ("latch", -5, -10),
    "tower_upgrade": ("ui-confirm", 2, -10),
    "tower_promote": ("lightning", -4, -9),
    "tower_sell": ("ui-click", -8, -14),
    "enemy_death": ("impact", 4, -24),
    "boss_appear": ("gears", -7, -8),
    "wave_start": ("swoosh", -3, -13),
    "wave_clear": ("ui-confirm", -5, -12),
    "wave_shop": ("latch", 3, -13),
    "integrity_lost": ("clang", -7, -12),
    "error": ("ui-error", -3, -14),
    "purchase": ("latch", 7, -13),
    "game_over": ("ui-error", -10, -10),
    "win": ("level-up", -7, -8),
}


def render(engine, dest):
    # Use the local engine directly. No browser, network or sampled music.
    script = """
        import {writeFileSync} from 'node:fs';
        import {join} from 'node:path';
        const [url, dest, cues] = process.argv.slice(1);
        const m = await import(url);
        if (m.ENGINE_VERSION !== '2.0.0') throw Error('Expected Motif Atlas 2.0.0');
        const score = m.composeCue({
            ...m.cueSettings('battle', 49087), styleId: 'metro-pulse',
            key: {rootPc: 2, mode: 'phrygian'}, tempo: 120, bars: 32, complexity: 0.35
        });
        writeFileSync(join(dest,'score.json'), JSON.stringify(score));
        for (const [name,[preset,pitch]] of Object.entries(JSON.parse(cues))) {
            const pcm = m.renderSfx({
                ...m.defaultSfx(preset, 9600 + name.charCodeAt(0) * 31 + name.length), pitch
            });
            writeFileSync(join(dest, name+'.wav'), m.encodeWav(pcm));
        }
    """
    subprocess.run(["node", "--input-type=module", "-e", script, engine.resolve().as_uri(),
                    str(dest), json.dumps(CUES)], check=True)
    layers = arrange(json.loads((dest / "score.json").read_text(encoding="utf8")))
    for kind, names in [("music", layers), ("sfx", CUES)]:
        (dest / kind).mkdir(exist_ok=True)
        for name in names:
            if kind == "sfx":
                db = CUES[name][2]
                samples, rate = sf.read(dest / (name + ".wav"))
            else:
                samples, rate = layers[name], RATE
            if kind == "sfx":
                samples = samples.mean(axis=1) if samples.ndim == 2 else samples
                samples *= 10 ** (db / 20) / np.max(np.abs(samples))
            elif len(samples) != rate * 64:
                raise ValueError("Unexpected loop duration")
            path = dest / kind / (name + ".ogg")
            # libsndfile uses stack buffers proportional to the write size on Windows.
            channels = 1 if samples.ndim == 1 else samples.shape[1]
            with sf.SoundFile(path, "w", rate, channels, subtype="VORBIS") as out:
                for i in range(0, len(samples), 4096):
                    out.write(samples[i:i + 4096])
            decoded, hz = sf.read(path)
            peak = np.max(np.abs(decoded))
            if hz != rate or decoded.shape != samples.shape or not 0.001 < peak < 1:
                raise ValueError(path)
            print(name, round(len(decoded)/hz, 3), round(20*np.log10(peak), 1), "dBFS")


def main(engine, dest):
    dest.mkdir(parents=True, exist_ok=True)
    render(engine, dest)


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
