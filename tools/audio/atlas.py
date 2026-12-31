"""Rebuild ManaNet audio with Motif Atlas 2.0.0 and offline Chromium Web Audio.

python tools/audio/atlas.py /path/to/dist-engine/index.js /path/to/output
Requires numpy, soundfile and playwright with Chromium or ATLAS_BROWSER=msedge.
Review the mix before copying just music/ and sfx/ into assets/.
"""
import base64
import io
import os
from pathlib import Path
import sys

import numpy as np
from playwright.sync_api import sync_playwright
import soundfile as sf


# (preset, semitone offset, peak dB). Keep rapid events behind placement feedback.
CUES = {
    "btn_press": ("ui-click", -3, -18),
    "tower_place": ("latch", -5, -10),
    "tower_upgrade": ("ui-confirm", 2, -10),
    "tower_promote": ("level-up", 0, -9),
    "tower_sell": ("coin", -6, -14),
    "enemy_death": ("impact", 4, -24),
    "boss_appear": ("growl", -4, -8),
    "wave_start": ("swoosh", -3, -13),
    "wave_clear": ("heal", 3, -12),
    "wave_shop": ("notification", -2, -13),
    "integrity_lost": ("clang", -7, -12),
    "error": ("ui-error", -3, -14),
    "purchase": ("coin", 3, -13),
    "game_over": ("ui-error", -10, -10),
    "win": ("level-up", 5, -8),
}


def render(page, dest):
    page.evaluate("""async () => {
        const m = window.engine = await import('/engine.js');
        if (m.ENGINE_VERSION !== '2.0.0') throw Error('Expected Motif Atlas 2.0.0');
        const score = window.score = m.composeCue({
            ...m.cueSettings('battle', 81493), styleId: 'metro-pulse',
            tempo: 120, bars: 32, intensity: 0.56, complexity: 0.47
        });
        const {stems} = await m.renderStems(score, {loopBody:true, targetLufs:-17});
        window.layers = Object.fromEntries(stems.map(s => [s.id, s.pcm]));
    }""")
    (dest / "score.json").write_text(page.evaluate("JSON.stringify(score)"), encoding="utf8")
    for kind, names in [("music", ["bed", "drive", "theme"]), ("sfx", CUES)]:
        (dest / kind).mkdir(exist_ok=True)
        for name in names:
            preset, pitch, db = CUES.get(name, (None, 0, 0))
            size = page.evaluate("""([name,preset,pitch]) => {
                const pcm = preset ? engine.renderSfx({
                    ...engine.defaultSfx(preset, 9600 + name.charCodeAt(0) * 31 + name.length),
                    pitch
                }) : layers[name];
                window.wav = engine.encodeWav(pcm);
                return wav.length;
            }""", [name, preset, pitch])
            data = bytearray()
            for start in range(0, size, 524288):
                encoded = page.evaluate("""i => {
                    let s = '';
                    for (let j=i; j<i+524288; j+=16384)
                        s += String.fromCharCode(...wav.subarray(j,j+16384));
                    return btoa(s);
                }""", start)
                data.extend(base64.b64decode(encoded))
            samples, rate = sf.read(io.BytesIO(data))
            if preset:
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
    with sync_playwright() as pw:
        browser = pw.chromium.launch(channel=os.getenv("ATLAS_BROWSER"))
        page = browser.new_page()

        def offline(route):
            if route.request.url == "http://atlas.local/engine.js":
                route.fulfill(path=engine, content_type="text/javascript")
            elif route.request.url == "http://atlas.local/":
                route.fulfill(body="<title>ManaNet</title>", content_type="text/html")
            else:
                route.abort()

        page.route("**/*", offline)
        page.goto("http://atlas.local/")
        render(page, dest)
        browser.close()


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
