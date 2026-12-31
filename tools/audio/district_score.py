"""Original 120 BPM arrangements for ManaNet. Source events come from local Motif Atlas."""
import json
from pathlib import Path
import subprocess
import sys

import numpy as np
import soundfile as sf

from black_relay import RATE as SR, TAU, filter_at, tone

# id, seed, bar count, drive, sixteenth kick positions, timbre, sub pulse pattern
CUES = [
    ("sentinel", 740, 16, .15, (0, 11), .08, (0, 8)),
    ("city", 519, 16, .08, (), .18, (0, 7, 12)),
    ("access", 193, 16, .44, (0, 6, 10), .32, (0, 3, 6, 10, 14)),
    ("dead_channel", 184, 16, .18, (0, 14), .65, (0, 7, 8, 11)),
    ("overclock", 364, 32, .96, (0, 4, 8, 11, 14), .64, (0, 2, 3, 6, 8, 10, 11, 14)),
    ("root", 736, 16, .9, (0, 3, 7, 12, 14), .84, (0, 3, 7, 10, 12)),
    ("collapse", 521, 16, .61, (0, 2, 8, 10), .5, (0, 2, 8, 10, 15)),
    ("singularity", 83, 32, 1., (0, 3, 6, 8, 10, 12, 15), 1., (0, 3, 6, 9, 12, 14)),
    ("restored", 327, 4, .2, (0,), .05, (0, 7)),
    ("lost", 944, 4, .3, (0, 3), .79, (0, 4, 7)),
]


def compose(engine, out):
    node = """
    import {writeFileSync} from "node:fs";
    import {join} from "node:path";
    const [engine,dir,cues] = process.argv.slice(1);
    const m = await import(engine);
    if(m.ENGINE_VERSION !== "2.0.0") throw Error("Expected Motif Atlas 2.0.0");
    for(const [id,seed,bars,drive] of JSON.parse(cues)) {
        const score = m.composeCue({
            ...m.cueSettings("battle",seed), styleId:"metro-pulse",
            key:{rootPc:2,mode:"phrygian"}, tempo:120, bars:Math.max(8,bars), complexity:.29+drive*.37
        });
        writeFileSync(join(dir,id+".json"),JSON.stringify(score));
    }"""
    subprocess.run(["node", "--input-type=module", "-e", node, engine.resolve().as_uri(),
                    str(out), json.dumps(CUES)], check=True)


def clock(seconds):
    return np.arange(round(seconds * SR)) / SR


def envelope(t, attack, release):
    return np.minimum(1., t / attack) * np.minimum(1., (t[-1] - t) / release)


def render(score, name, seed, bars, power, kicks, edge, pulses):
    rng = np.random.default_rng(seed)
    tracks = {t["name"]: t["events"] for t in score["tracks"]}
    ppq = score["ppq"]
    mix = np.zeros((bars*2*SR, 2), dtype=np.float32)

    def add(time, x, pan=0.):
        start = round(time * SR) % len(mix)
        stereo = x[:, None] * np.sqrt([1-pan, 1+pan])
        n = min(len(x), len(mix) - start)
        mix[start:start+n] += stereo[:n]
        mix[:len(x)-n] += stereo[n:]

    # Brass-like detuned carriers, a clipped sub oscillator and hydraulic drums.
    for bar in range(bars):
        s = bar * 2
        notes = [e for e in tracks["Bass"] if e["start"] // (4 * ppq) == bar]
        key = 38 + ((notes[0]["pitch"] - 38) % 12 if notes else 0)
        if key > 44:
            key -= 12
        if name == "restored" and bar >= 2:
            key = 38
        hz = tone(key)
        t = clock(2.65)
        f = TAU*hz*t
        for side in (-1, 1):
            fm = np.sin(f*1.5 + .8*np.sin(t*2)) * (.48 + edge*1.5)
            pad = np.sin(f*(2+side*.007) + fm) + .32*np.sin(f*(3-side*.004))
            add(s, .115*pad*envelope(t,.32,.71), side*.68)
        if name in ("city", "dead_channel", "sentinel"):
            air = filter_at(rng.normal(size=t.size), [600, 3400], "bandpass")
            add(s, air*.065*envelope(t,.6,.79), np.sin(bar*1.2)*.6)
        for step in pulses:
            if bar % 8 == 7 and step > 8:
                continue
            t = clock(.37 - .15*power)
            p = TAU*hz*t*(2 if step == 14 else 1)
            sub = np.sin(p) + .45*np.sin(2*p) + edge*.32*np.sin(5*p)
            x = np.tanh(sub*(1+edge*2.7))*np.exp(-t*(4+power*4))
            add(s+step/8, .34*x*envelope(t,.003,.05))
        for step in kicks:
            if bar % 8 == 7 and step > 4:
                continue
            t = clock(.32)
            rumble = np.sin(TAU*(49*t+2.3*(1-np.exp(-50*t))))
            add(s+step/8, .69*power*np.tanh(1.8*rumble)*np.exp(-14*t)*envelope(t,.0006,.032))
        if power >= .4:
            t = clock(.21)
            hiss = filter_at(rng.normal(size=t.size), [640, 6200], "bandpass")
            body = .52*np.sin(TAU*185*t) + .18*np.sin(TAU*533*t)
            for step in ((4, 12) if power > .9 else (8,)):
                add(s+step/8, power*.36*(body+hiss)*np.exp(-23*t)*envelope(t,.001,.04))
    # Leave breathing space for impact effects. Distinct call and response voices.
    used = set()
    for e in tracks["Lead"]:
        time = e["start"] / (2 * ppq)
        slot = int(time * (2 if power > .5 else 1))
        if time >= bars*2 or slot in used or slot % 8 in (3, 4, 5):
            continue
        used.add(slot)
        hz = tone(50 + (e["pitch"]-50) % 12)
        t = clock(.25 + .85*(1-power))
        fall = (1.2 if name == "lost" else .04) * t
        p = TAU * hz * t * np.exp(-fall)
        lead = np.sin(p + (.75+edge*3)*np.sin(p*2.007)*np.exp(-5*t))
        lead += .41*np.sin(1.005*p) + .32*np.sin(2.99*p)
        if name == "singularity":
            lead += .6*np.sin(.5*p) + .4*np.sin(p*1.5)
        add(time, lead*.14*envelope(t,.015,.17), (-1)**slot*.4)
    for delay, gain in [(.021,.12), (.065,.08), (.375,.17), (.75,.09)]:
        mix += np.roll(mix[:, ::-1], round(delay*SR), axis=0)*gain
    if bars == 4:
        mix *= envelope(clock(8.),.032,2.)[:, None]
    mix = np.tanh(mix*1.23)
    return mix * (.58 / np.max(np.abs(mix)))


def store(path, data):
    with sf.SoundFile(path, "w", SR, 1 if data.ndim == 1 else 2, subtype="VORBIS") as f:
        for start in range(0, len(data), 4096):
            f.write(data[start:start+4096])
    decoded, rate = sf.read(path)
    peak = np.max(np.abs(decoded))
    if rate != SR or len(decoded) != len(data) or not .001 < peak < .85:
        raise ValueError(path)
    print(path.name, len(decoded) / rate, round(peak, 3), flush=True)


def main(engine, out):
    for folder in ("music", "sfx"):
        (out / folder).mkdir(parents=True, exist_ok=True)
    compose(engine, out)
    for cue in CUES:
        name = cue[0]
        score = json.loads((out / (name + ".json")).read_text(encoding="utf-8"))
        store(out / "music" / (name + ".ogg"), render(score, *cue))
    for name, freq, tail, drop, level in [
            ("link", 342, .31, -.75, .18), ("shield_break", 210, .54, 4., .28),
            ("rail", 480, .18, 8., .075), ("servo", 240, .13, 3., .07),
            ("arc", 670, .16, 6., .052), ("pulse", 124, .23, 2., .086)]:
        t = clock(tail)
        p = TAU*freq*t*np.exp(-drop*t)
        noise = np.random.default_rng(int(freq)).normal(size=len(t))
        x = np.sin(p+.53*np.sin(p*2.4)) + .33*np.sin(p*1.49)
        x += filter_at(noise, [650, 5000], "bandpass") * (1.6 if name == "shield_break" else .25)
        x *= np.exp(-4*t/tail)*envelope(t,.001,.03)
        store(out / "sfx" / (name + ".ogg"), level*x/np.max(np.abs(x)))


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
