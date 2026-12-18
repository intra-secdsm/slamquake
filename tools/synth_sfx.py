#!/usr/bin/env python3
"""Synthesizes ring impacts and crowd reactions (pure stdlib, deterministic).

    python3 tools/synth_sfx.py      -> game/assets/audio/sfx/*.wav

These are original procedural sounds (no third-party audio).
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parents[1] / "game/assets/audio/sfx"


def env(t, attack, decay):
    if t < attack:
        return t / attack
    return math.exp(-(t - attack) / decay)


class Lowpass:
    def __init__(self, cutoff):
        self.a = 1 - math.exp(-2 * math.pi * cutoff / RATE)
        self.y = 0.0

    def __call__(self, x):
        self.y += self.a * (x - self.y)
        return self.y


def render(length, fn, seed):
    rnd = random.Random(seed)
    return [fn(i / RATE, rnd) for i in range(int(length * RATE))]


def thump(freq_start, freq_end, length, noise_cut, noise_amt, seed, click=0.3):
    lp = Lowpass(noise_cut)
    phase = [0.0]

    def fn(t, rnd):
        f = freq_end + (freq_start - freq_end) * math.exp(-t / 0.03)
        phase[0] += 2 * math.pi * f / RATE
        body = math.sin(phase[0]) * env(t, 0.002, length * 0.35)
        n = lp(rnd.uniform(-1, 1)) * noise_amt * env(t, 0.001, length * 0.18)
        c = rnd.uniform(-1, 1) * click * env(t, 0.0005, 0.004)
        return body + n * 3 + c
    return render(length, fn, seed)


def whoosh(length, seed):
    lp1, lp2 = Lowpass(300), Lowpass(300)

    def fn(t, rnd):
        cut = 400 + 2600 * math.sin(math.pi * t / length)
        lp1.a = 1 - math.exp(-2 * math.pi * cut / RATE)
        lp2.a = lp1.a
        x = rnd.uniform(-1, 1)
        band = lp1(x) - lp2(lp1.y) * 0.6
        return band * math.sin(math.pi * t / length) ** 2 * 1.6
    return render(length, fn, seed)


def rope(length, seed):
    lp = Lowpass(900)

    def fn(t, rnd):
        f = 72 * (1 + 0.02 * math.sin(2 * math.pi * 6 * t))
        saw = ((t * f) % 1.0) * 2 - 1
        creak = lp(rnd.uniform(-1, 1)) * env(t, 0.003, 0.05) * 2.5
        return lp(saw) * env(t, 0.004, 0.18) * 0.9 + creak
    return render(length, fn, seed)


def bell(length, seed):
    """Ring bell: inharmonic partials with long decays."""
    partials = [(820, 1.0, 1.2), (1640 * 1.01, 0.5, 0.8), (2290, 0.35, 0.5), (3170, 0.2, 0.3), (410, 0.3, 1.0)]

    def fn(t, rnd):
        strike = rnd.uniform(-1, 1) * env(t, 0.0005, 0.006) * 0.5
        return strike + sum(a * math.sin(2 * math.pi * f * t) * env(t, 0.001, d) for f, a, d in partials)
    return render(length, fn, seed)


def clang(length, seed):
    """Steel chair shot: bright inharmonic ring over a hard thump."""
    partials = [(523, 1.0, 0.18), (1187, 0.7, 0.12), (1871, 0.5, 0.09), (2711, 0.35, 0.06), (3990, 0.2, 0.04)]
    lp = Lowpass(1200)

    def fn(t, rnd):
        hit = lp(rnd.uniform(-1, 1)) * env(t, 0.0005, 0.03) * 3
        return hit + sum(a * math.sin(2 * math.pi * f * t) * env(t, 0.0005, d) for f, a, d in partials)
    return render(length, fn, seed)


def crash(length, seed):
    """Table breaking: splintering cracks plus a heavy body thud."""
    rnd0 = random.Random(seed)
    cracks = sorted(rnd0.uniform(0.0, 0.18) for _ in range(9))
    lp, lp2 = Lowpass(2500), Lowpass(500)
    phase = [0.0]

    def fn(t, rnd):
        x = 0.0
        for c in cracks:
            if t >= c:
                x += rnd.uniform(-1, 1) * math.exp(-(t - c) / 0.012)
        phase[0] += 2 * math.pi * (70 + 40 * math.exp(-t / 0.04)) / RATE
        thud = math.sin(phase[0]) * env(t, 0.002, 0.12) * 1.5
        rumble = lp2(rnd.uniform(-1, 1)) * env(t, 0.01, 0.25) * 2
        return lp(x) * 2 + thud + rumble
    return render(length, fn, seed)


class Resonator:
    """Two-pole band-pass: gives filtered noise a vowel-like formant."""
    def __init__(self, freq, r):
        self.c1 = 2 * r * math.cos(2 * math.pi * freq / RATE)
        self.c2 = -r * r
        self.y1 = self.y2 = 0.0

    def __call__(self, x):
        y = x * 0.05 + self.c1 * self.y1 + self.c2 * self.y2
        self.y2, self.y1 = self.y1, y
        return y


def crowd(length, seed, rise, hold, formants, claps=0):
    """A crowd reaction: many voices as formant-filtered noise, swelling and fading."""
    res = [Resonator(f, 0.985) for f in formants]
    lp = Lowpass(3000)
    rnd0 = random.Random(seed)
    clap_t = sorted(rnd0.uniform(0.1, length * 0.8) for _ in range(claps))
    wob = [rnd0.uniform(0, 6.28) for _ in range(4)]

    def fn(t, rnd):
        a = min(1.0, t / rise) if t < rise + hold else math.exp(-(t - rise - hold) / (length * 0.25))
        flutter = 1 + 0.15 * sum(math.sin(2 * math.pi * (3 + k * 1.7) * t + wob[k]) for k in range(4)) / 4
        n = rnd.uniform(-1, 1)
        voice = sum(r(n) for r in res) + lp(n) * 0.25
        c = 0.0
        for ct in clap_t:
            if 0 <= t - ct < 0.02:
                c += rnd.uniform(-1, 1) * math.exp(-(t - ct) / 0.004) * 0.5
        return (voice * flutter + c) * a
    return render(length, fn, seed)


def zap(length, seed):
    """Special ready: a bright rising arpeggio with a shimmer."""
    notes = [440, 554, 659, 880, 1109]

    def fn(t, rnd):
        i = min(len(notes) - 1, int(t / (length * 0.12)))
        f = notes[i] * (1 + 0.004 * math.sin(2 * math.pi * 7 * t))
        sq = 1.0 if (t * f) % 1.0 < 0.5 else -1.0
        shimmer = math.sin(2 * math.pi * f * 2.01 * t) * 0.4
        return (sq * 0.35 + shimmer) * env(t, 0.005, length * 0.45)
    return render(length, fn, seed)


def parry(length, seed):
    """Reversal/parry: a sharp slap with a short metallic ping."""
    slap = thump(420, 260, length, 5000, 0.6, seed, click=1.0)
    return [x + 0.6 * math.sin(2 * math.pi * 1760 * i / RATE) * env(i / RATE, 0.001, 0.05)
            for i, x in enumerate(slap)]


def boom(length, seed):
    """Finisher impact: a big body slam over a deep sub boom."""
    body = thump(85, 38, length, 800, 1.0, seed, click=0.4)
    out = []
    for i, x in enumerate(body):
        t = i / RATE
        out.append(x + 1.2 * math.sin(2 * math.pi * (32 + 30 * math.exp(-t / 0.08)) * t) * env(t, 0.003, 0.35))
    return out


def pyro(length, seed):
    """Entrance pyro: a deep whoomp followed by crackling sparks."""
    rnd0 = random.Random(seed)
    pops = sorted(rnd0.uniform(0.15, length * 0.9) for _ in range(70))
    lp, lp2 = Lowpass(300), Lowpass(4000)
    phase = [0.0]

    def fn(t, rnd):
        phase[0] += 2 * math.pi * (40 + 60 * math.exp(-t / 0.08)) / RATE
        boom = math.sin(phase[0]) * env(t, 0.004, 0.35) * 1.4 + lp(rnd.uniform(-1, 1)) * env(t, 0.01, 0.4) * 4
        crackle = 0.0
        for p in pops:
            if 0 <= t - p < 0.01:
                crackle += rnd.uniform(-1, 1) * math.exp(-(t - p) / 0.002)
        return boom + lp2(crackle) * 1.2
    return render(length, fn, seed)


def triple(samples, gap):
    out = [0.0] * (len(samples) + 2 * int(gap * RATE))
    for k in range(3):
        o = k * int(gap * RATE)
        for i, x in enumerate(samples):
            out[o + i] += x
    return out


def normalize(samples, peak=0.9):
    m = max(abs(s) for s in samples) or 1.0
    return [s * peak / m for s in samples]


def write(name, samples):
    OUT.mkdir(parents=True, exist_ok=True)
    data = b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 32767)) for s in normalize(samples))
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data)
    print(f"wrote {name}.wav")


def mix_at(dst, source, delay, gain):
    start = int(delay * RATE)
    for i in range(min(len(source), len(dst) - start)):
        dst[start + i] += source[i] * gain


def fade_tail(samples, seconds):
    count = min(len(samples), int(seconds * RATE))
    for i in range(count):
        samples[-1 - i] *= i / count
    return samples


def contact(seed, pitch, decay, snap, cloth, second=0, canvas=0):
    """A short surface crack, a falling body resonance and the rustle after contact.

    second is the delay between two contacts in seconds. Canvas adds a separate
    low ring frame, board resonances and spring chatter after the initial hit.
    """
    lp, mid, air = Lowpass(1200), Lowpass(4200), Lowpass(7500)
    length = decay * 6 + second + (.52 if canvas else .10)

    def fn(t, rnd):
        noise = rnd.uniform(-1, 1)
        dull = lp(noise)
        band = mid(noise) - dull
        edge = air(noise) - mid.y
        # Integral of a falling pitch envelope. The second mode breaks up the pure tone.
        ph = math.tau * pitch * (t + .023 * (1 - math.exp(-t / .015)))
        body = (.78 * math.sin(ph) + .29 * math.sin(1.78 * ph)) * env(t, .002, decay)
        skin = (band * 2.8 + edge * 2) * env(t, .0007, .016) * snap
        scrape = (2.4 * dull + .63 * band) * env(t, .012, .057) * cloth
        return body + skin + scrape

    dry = render(length, fn, seed)
    out = dry.copy()
    if second:
        mix_at(out, dry, second, .72)
    if canvas:
        def frame(t, rnd):
            boards = sum(g * math.sin(math.tau * hz * t) * env(t, .006, d)
                         for hz, g, d in [(47, .74, .145), (79, .42, .102), (136, .27, .074), (213, .14, .055)])
            return boards + rnd.uniform(-1, 1) * .075 * env(t, .023, .068)
        mix_at(out, render(length, frame, seed + 740), .013, canvas)
        for i, delay in enumerate((.048, .073, .121, .185)):
            mix_at(out, thump(310, 149, .09, 2000, .55, seed + i), delay, canvas * .14 / (1 + i))
    # Short, quiet arena reflections arrive after the direct sound.
    mix_at(out, dry, .054, .12)
    mix_at(out, dry, .092, .066)
    return fade_tail([math.tanh(x * .85) for x in out], .055)


def chant():
    """Three sections of the stands trading two shouts and a clap in time."""
    out = [0.0] * int(4.5 * RATE)
    for bar in range(3):
        for beat, vowel in enumerate([(610, 1060, 1850), (470, 840, 1530)]):
            shout = crowd(.52, 96 + bar * 3 + beat, .07, .105, vowel, claps=6)
            mix_at(out, normalize(fade_tail(shout, .14)), .04 + bar * 1.36 + beat * .34, .72)
        for k in range(12):
            clap = thump(275, 169, .115, 4700, 1, 37 + bar * 12 + k, click=1.1)
            mix_at(out, clap, bar * 1.36 + .715 + (k * 7 % 13) * .008, .072)
    return out


def nearfall():
    """An intake of breath breaks into applause as the shoulder comes up."""
    gasp = crowd(.63, 65, .06, .15, (385, 690, 1130))
    roar = crowd(2.6, 66, .25, .61, (590, 920, 1520, 2340), claps=85)
    out = [0.0] * (3 * RATE)
    mix_at(out, normalize(fade_tail(gasp, .19)), .025, .82)
    mix_at(out, normalize(fade_tail(roar, .5)), .26, 1)
    return out


# Thunder Bomb keeps the long sub-bass boom. Other finishers layer a canvas
# transient with a short motif, timed from the authored contact frame.
def finish(seed, pitch, *layers):
    out = [0.0] * int(1.35 * RATE)
    mix_at(out, normalize(contact(seed, pitch, .096, .96, .72, canvas=1.3)), 0, 1)
    mix_at(out, normalize(thump(pitch * 1.6, pitch * .56, .7, 630, .42, seed + 1)), .008, .8)
    for delay, gain, sound in layers:
        mix_at(out, normalize(sound), delay, gain)
    return fade_tail(out, .11)


def ring_out(freq, decay, ratios):
    """Resonant chord or metallic overtone series."""
    return [sum(math.sin(math.tau * freq * ratio * i / RATE) / (j + 1)
                for j, ratio in enumerate(ratios)) * env(i / RATE, .002, decay)
            for i in range(int(RATE * min(1.35, decay * 6)))]


FINISHERS = {
    "volt_shock": lambda: finish(101, 104, (0, .61, zap(.21, 102)), (.39, .72, boom(.65, 103))),
    "iron_drop": lambda: finish(104, 51, (.012, .54, clang(.54, 105)), (.04, .62, ring_out(87, .24, [1, 2.71, 5.2]))),
    "quetzal_rana": lambda: finish(106, 88, (0, .62, whoosh(.32, 107)), (.06, .53, rope(.42, 108))),
    "checkmate": lambda: finish(109, 72, (0, .83, parry(.13, 110)), (.094, .71, thump(265, 116, .24, 3200, .78, 111))),
    "wipeout": lambda: finish(112, 61, (0, .81, crash(.78, 113)), (.02, .54, whoosh(.89, 114))),
    "system_crash": lambda: finish(115, 57, *[(i * .075, .7 - .1 * i, ring_out(220 / (1 + i), .04, [1, 2, 4]))
                                             for i in range(4)]),
    "supernova": lambda: finish(116, 66, (0, .72, boom(.86, 117)), (.02, .48, ring_out(523, .21, [1, 1.5, 2, 3]))),
    "riot_spiral": lambda: finish(118, 84, (0, .74, clang(.32, 119)), (.015, .63, ring_out(73.42, .16, [1, 1.5, 2])),
                                  (.32, .86, contact(120, 59, .09, .52, .78, canvas=1.2))),
    "death_knell": lambda: finish(125, 42, (.01, .86, ring_out(98, .44, [1, 2.1, 3.9, 5.2]))),
    "full_bloom": lambda: finish(126, 85, (.04, .54, whoosh(.43, 127)), (.14, .5, ring_out(660, .14, [1, 1.5, 2]))),
    "overdrive": lambda: finish(128, 75, (0, .57, zap(.32, 129)), (.13, .6, boom(.61, 130))),
    "hammer_fall": lambda: finish(131, 48, (0, .77, clang(.6, 132)), (.2, .61, clang(.4, 133))),
    "cold_front": lambda: finish(134, 62, (.02, .69, crash(.68, 135)), (.06, .41, ring_out(784, .19, [1, 3, 5]))),
    "clock_out": lambda: finish(122, 59, (.012, .65, clang(.24, 123)), (.18, .52, thump(190, 70, .23, 2200, .74, 124))),
    "last_chime": lambda: finish(121, 54, (.015, .84, ring_out(174.61, .36, [1, 2.01, 2.77, 4.13, 5.43]))),
}


SOUNDS = {
    **FINISHERS,
    "jab": lambda: contact(21, 137, .031, .86, .34),
    "cross": lambda: contact(22, 91, .058, 1.08, .64),
    "big_boot": lambda: contact(23, 77, .076, .62, 1.08),
    "clothesline": lambda: contact(24, 98, .045, 1.24, .88, second=.021),
    "dropkick": lambda: contact(25, 84, .057, .81, .87, second=.043),
    "superkick": lambda: contact(26, 119, .061, 1.7, .46, second=.009),
    "tackle": lambda: contact(27, 60, .093, .36, 1.3),
    "knee": lambda: contact(28, 103, .043, .5, .74, second=.015),
    "crossbody": lambda: contact(29, 68, .064, .43, 1.15, second=.062),
    "chop": lambda: contact(30, 178, .024, 1.86, .4),
    "slam": lambda: contact(31, 70, .103, .74, .89, canvas=1.24),
    "suplex": lambda: contact(32, 74, .084, .67, .94, second=.064, canvas=1.1),
    "stomp": lambda: contact(33, 92, .045, .51, .37, canvas=.51),
    "crowd_chant": chant,
    "crowd_nearfall": nearfall,
    "crowd_boo": lambda: fade_tail(crowd(3.15, 68, .34, 1.16, (310, 540, 805)), .62),
    "crowd_gasp": lambda: fade_tail(crowd(.82, 69, .075, .13, (470, 760, 1040)), .17),
    "hit_light": lambda: thump(180, 95, 0.16, 2500, 0.35, 1, click=0.6),
    "hit_heavy": lambda: thump(140, 62, 0.26, 1600, 0.5, 2, click=0.8),
    "block": lambda: contact(34, 167, .028, .42, .89, second=.023),
    "body_fall": lambda: contact(35, 82, .07, .48, .84, canvas=.78),
    "whoosh": lambda: whoosh(0.22, 5),
    "rope": lambda: rope(0.45, 6),
    "mat_slap": lambda: thump(240, 120, 0.12, 3500, 0.7, 7, click=0.9),
    "bell": lambda: bell(1.6, 8),
    "chair_hit": lambda: clang(0.5, 10),
    "table_crash": lambda: crash(0.9, 11),
    "bell_triple": lambda: triple(bell(1.4, 9), 0.32),
    "special_ready": lambda: zap(0.7, 12),
    "parry": lambda: parry(0.18, 13),
    "finisher_impact": lambda: boom(1.1, 14),
    "crowd_pop": lambda: crowd(3.2, 15, 0.25, 0.9, (480, 820, 1350), claps=40),
    "crowd_ooh": lambda: crowd(1.6, 16, 0.2, 0.3, (420, 760)),
    "pyro": lambda: pyro(2.2, 17),
}

if __name__ == "__main__":
    for name, make in SOUNDS.items():
        write(name, make())
