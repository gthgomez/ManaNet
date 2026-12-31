"""Black Relay. Motif Atlas event arrangement and offline industrial synth rack."""
import numpy as np
from scipy.signal import butter, sosfilt

RATE = 44100
TAU = 2 * np.pi


def filter_at(x, hz, kind="lowpass"):
    return sosfilt(butter(2, hz, btype=kind, fs=RATE, output="sos"), x)


def tone(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def arrange(score):
    # 32 bars of 4/4 at 120 BPM. Overhangs and delay taps wrap to sample zero.
    tracks = {t["name"]: t["events"] for t in score["tracks"]}
    rng = np.random.default_rng(49087)
    length = 64 * RATE
    bed, drive, lead = [np.zeros((length, 2), dtype=np.float32) for _ in range(3)]

    def add(bus, start, x, pan=0):
        i = round(start * RATE) % length
        y = x[:, None] * np.sqrt([1 - pan, 1 + pan])
        n = min(length - i, len(x))
        bus[i:i+n] += y[:n]
        bus[:len(x)-n] += y[n:]

    def clock(seconds):
        return np.arange(round(RATE * seconds)) / RATE

    def voice(bus, start, hz, seconds, strength, drive_amt, pan, attack):
        t = clock(seconds)
        p = TAU * hz * t
        env = np.minimum(t / attack, 1) * np.minimum((seconds - t) / min(.18, seconds / 2), 1)
        # Detuned oscillators and a moving FM sideband retain midrange on phone speakers.
        mod = np.sin(p * 2.01) * (.6 + 1.6 * np.exp(-8*t))
        x = np.sin(p) + .43*np.sin(p*1.992 + mod) + .28*np.sin(3.015*p)
        if bus is lead:
            # Rusted siren with a falling pitch transient and detuned saw teeth.
            sweep = .36 * (1 - np.exp(-44*t))
            teeth = sum(np.sin(k*(p*1.006 + TAU*sweep) + mod*.36) / k for k in range(1, 14))
            x = .38*x + .85*teeth + .38*np.sin(p*.5)
        x = filter_at(np.tanh(x * drive_amt), 580 + 1050 * drive_amt)
        add(bus, start, strength * x * env, pan)

    # Low pump rumble and asymmetrical relay pulse. Pull roots from the Atlas bass.
    for bar in range(32):
        start = bar * 2
        phrase = (bar // 8) % 4
        notes = [e for e in tracks["Bass"] if e["start"] // (4 * score["ppq"]) == bar]
        root = 38 + ((notes[0]["pitch"] - 38) % 12 if notes else 0)
        if root > 44:
            root -= 12
        hz = tone(root)
        voice(bed, start, hz, 2.12, .24, 1.65, 0, .08)
        for side in (-1, 1):
            voice(bed, start, hz * (3 + side*.013), 2.23, .054, .8, side*.77, .47)
        # High electrical hiss and transformer whine behind the machinery.
        t = clock(2.4)
        haze = filter_at(rng.normal(size=t.size), [490, 2100], "bandpass")
        pad = np.sin(TAU*hz*4*t + 2*np.sin(TAU*hz*1.497*t))
        add(bed, start, (.044*haze + .034*pad)*np.sin(t*np.pi/2.4)**2, (-1)**bar*.64)
        steps = [0, 3, 6, 10, 12] if bar % 2 == 0 else [0, 3, 7, 11, 14]
        if phrase == 2:
            steps = [0, 7, 12]
        for step in steps:
            voice(bed, start+step/8, hz*2, .145, .12, 2.3, .14, .004)
        # Half-time backbeat, with one-beat dropouts at phrase boundaries.
        kicks = [0, 6, 11] if bar % 2 == 0 else [0, 3, 10, 14]
        for step in kicks:
            if bar % 8 == 7 and step >= 10:
                continue
            t = clock(.36)
            kick = np.sin(TAU*(49*t + 2.5*(1-np.exp(-72*t))))
            grit = filter_at(rng.normal(size=t.size), 2600)
            add(drive, start+step/8, .84*np.tanh(kick*2.8 + grit*np.exp(-48*t))*np.exp(-10*t))
            # Let the transient punch through the continuous bass layer.
            index = round((start + step/8)*RATE)
            n = min(length-index, len(t))
            bed[index:index+n] *= (1 - .67*np.exp(-13*t[:n]))[:, None]
        if bar % 4 in (1, 2):
            t = clock(.68)
            carrier = TAU*hz*t
            grind = np.sin(carrier + (3 + 3*np.sin(7*t))*np.sin(carrier*2.005))
            gate = .5 + .5*np.tanh(6*np.sin(t*TAU*8))
            add(lead, start+1.25, .34*np.tanh(3*grind)*gate*np.sin(t*np.pi/.68), -.23)
        t = clock(.32)
        snare = filter_at(rng.normal(size=t.size), 1100, "highpass")
        add(drive, start+1, .59*np.tanh(.49*snare + np.sin(TAU*178*t)*np.exp(-23*t))*np.exp(-15*t))
        # Short, gated hydraulic vents at the end of each four-bar exchange.
        if bar % 4 == 3:
            t = clock(.5)
            vent = filter_at(rng.normal(size=t.size), [900, 3800], "bandpass")
            add(drive, start+1.5, vent*.28*np.sin(np.pi*t*2)**2, .44)

    for e in tracks["Percussion"]:
        when = e["start"] / (2 * score["ppq"])
        if e["pitch"] < 42 or int(when*8) % 4 == 0:
            continue
        t = clock(.09)
        hat = filter_at(rng.normal(size=t.size), 6900, "highpass")
        add(drive, when, hat * np.exp(-59*t) * e["velocity"]/800, rng.uniform(-.6,.6))

    # A low alarm answers the grid. Keep only one lead attack per beat.
    occupied = set()
    for e in tracks["Lead"]:
        when = e["start"] / (2 * score["ppq"])
        beat = int(when*2)
        if beat in occupied or beat % 16 in (4, 5, 6, 7, 14, 15):
            continue
        occupied.add(beat)
        note = 50 + (e["pitch"] - 50) % 12
        voice(lead, when, tone(note), .56 if beat % 4 == 0 else .23,
              .38, 3.1, .15 if beat % 2 else -.15, .009)
    for bus, delay, gain in [(lead, .375, .31), (bed, .75, .12), (drive, .125, .08)]:
        bus += np.roll(bus[:, ::-1], round(delay*RATE), axis=0) * gain
    # Diffuse reflections of the station walls. Delays wrap across the loop boundary.
    for bus in (bed, lead, drive):
        for delay, gain in [(.043,.16), (.071,.12), (.119,.09), (.239,.065)]:
            bus += np.roll(bus[:, ::-1], round(delay*RATE), axis=0)*gain
    # Shared conservative peak budget, even if all layers coincide.
    for bus, peak in [(bed,.26), (drive,.41), (lead,.21)]:
        bus *= peak / np.max(np.abs(bus))
    return {"bed": bed, "drive": drive, "theme": lead}
