"""Quiet carols for the living room: public-domain tunes, arranged for harp, glockenspiel and strings.
usage: uv run --with numpy,scipy,soundfile python carols.py <dir with VSCO samples> <assets/music dir>"""
import sys
from kit import *
V, OUT = sys.argv[1], sys.argv[2]

CHORD = {"": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10)}


def tune(text):  # "G4 1.5, A4 .5" -> [(67, 1.5), ...]; "-" is a rest
    out = []
    for part in text.replace("|", ",").split(","):
        if part.strip():
            n, d = part.split()
            out.append((None if n == "-" else midi(n), float(d)))
    return out


def chords(text):  # "C 3, G7 3"
    out = []
    for part in text.replace("|", ",").split(","):
        if part.strip():
            n, d = part.split(); m = re.fullmatch(r"([A-G][#b]?)(m7|m|7|)", n)
            out.append((midi(m[1] + "0") % 12, CHORD[m[2]], float(d)))
    return out


# name: beats per minute (of the unit), units per bar, transpose, pickup, bells, tune, chords. Written in C, chords start after the pickup.
SONGS = {
    "stille_nacht": dict(bpm=126, bar=6, key=-2, up=0, bells=False, tune="""
        G4 1.5,A4 .5,G4 1,E4 3|G4 1.5,A4 .5,G4 1,E4 3|D5 2,D5 1,B4 3|C5 2,C5 1,G4 3
        |A4 2,A4 1,C5 1.5,B4 .5,A4 1|G4 1.5,A4 .5,G4 1,E4 3|A4 2,A4 1,C5 1.5,B4 .5,A4 1|G4 1.5,A4 .5,G4 1,E4 3
        |D5 2,D5 1,F5 1.5,D5 .5,B4 1|C5 3,E5 3|C5 1.5,G4 .5,E4 1,G4 1.5,F4 .5,D4 1|C4 6""",
        chords="C 6|C 6|G7 6|C 6|F 6|C 6|F 6|C 6|G7 6|C 6|C 3,G7 3|C 6"),
    "tannenbaum": dict(bpm=92, bar=3, key=0, up=.5, bells=False, tune="""
        G4 .5|C5 .75,C5 .25,C5 1.5,D5 .5|E5 .75,E5 .25,E5 1.5,E5 .5|D5 .5,E5 .5,F5 1,B4 1|D5 1,C5 1,- .5,G4 .5
        |C5 .75,C5 .25,C5 1.5,D5 .5|E5 .75,E5 .25,E5 1.5,E5 .5|D5 .5,E5 .5,F5 1,B4 1|D5 1,C5 1,- .5,G5 .5
        |G5 .5,E5 .5,A5 1.5,G5 .5|G5 .5,F5 .5,F5 1.5,F5 .5|F5 .5,D5 .5,G5 1.5,F5 .5|F5 .5,E5 .5,E5 1,- .5,G4 .5
        |C5 .75,C5 .25,C5 1.5,D5 .5|E5 .75,E5 .25,E5 1.5,E5 .5|D5 .5,E5 .5,F5 1,B4 1|D5 1,C5 1.5""",
        chords="C 3|C 2,Am 1|Dm 1,G7 2|G7 1,C 2|C 3|C 2,Am 1|Dm 1,G7 2|G7 1,C 2|C 1,F 1,C 1|G7 3|G7 3|C 3|C 3|C 2,Am 1|Dm 1,G7 2|G7 1,C 2"),
    "kinderlein": dict(bpm=152, bar=4, key=0, up=1, bells=True, tune="""
        G4 1|G4 2,E4 1,G4 1|G4 2,E4 1,G4 1|F4 2,D4 1,F4 1|E4 3,G4 1|G4 2,E4 1,G4 1|G4 2,E4 1,G4 1|F4 2,D4 1,F4 1|E4 3,E4 1
        |D4 2,D4 1,D4 1|F4 2,F4 1,F4 1|E4 2,E4 1,E4 1|A4 3,A4 1|G4 2,G4 1,G4 1|C5 2,G4 1,E4 1|G4 2,F4 1,D4 1|C4 3""",
        chords="C 4|C 4|G7 4|C 4|C 4|C 4|G7 4|C 4|G7 4|G7 4|C 4|F 4|C 4|C 4|G7 4|C 4"),
    "deck_the_halls": dict(bpm=126, bar=4, key=-2, up=0, bells=True, tune="""
        G5 1.5,F5 .5,E5 1,D5 1|C5 1,D5 1,E5 1,C5 1|D5 .5,E5 .5,F5 .5,D5 .5,E5 1.5,D5 .5|C5 1,B4 1,C5 2
        |G5 1.5,F5 .5,E5 1,D5 1|C5 1,D5 1,E5 1,C5 1|D5 .5,E5 .5,F5 .5,D5 .5,E5 1.5,D5 .5|C5 1,B4 1,C5 2
        |D5 1.5,E5 .5,F5 1,D5 1|E5 1.5,F5 .5,G5 1,D5 1|E5 .5,F#5 .5,G5 1,A5 .5,B5 .5,C6 1|B5 1,A5 1,G5 2
        |G5 1.5,F5 .5,E5 1,D5 1|C5 1,D5 1,E5 1,C5 1|A5 .5,A5 .5,A5 .5,A5 .5,G5 1.5,F5 .5|E5 1,D5 1,C5 2""",
        chords="C 4|C 4|G7 2,C 2|C 1,G7 1,C 2|C 4|C 4|G7 2,C 2|C 1,G7 1,C 2|G7 4|C 2,G 2|C 1,G 1,D7 1,G 1|D7 2,G 2|C 4|C 4|F 2,C 2|C 1,G7 1,C 2"),
    "jingle_bells": dict(bpm=138, bar=4, key=-3, up=0, bells=True, tune="""
        G4 1,E5 1,D5 1,C5 1|G4 3,G4 .5,G4 .5|G4 1,E5 1,D5 1,C5 1|A4 4|A4 1,F5 1,E5 1,D5 1|B4 4|G5 1,G5 1,F5 1,D5 1|E5 4
        |G4 1,E5 1,D5 1,C5 1|G4 4|G4 1,E5 1,D5 1,C5 1|A4 3,A4 1|A4 1,F5 1,E5 1,D5 1|G5 1,G5 1,G5 1,G5 1|A5 1,G5 1,F5 1,D5 1|C5 2,G5 2
        |E5 1,E5 1,E5 2|E5 1,E5 1,E5 2|E5 1,G5 1,C5 1.5,D5 .5|E5 4|F5 1,F5 1,F5 1.5,F5 .5|F5 1,E5 1,E5 1,E5 .5,E5 .5|E5 1,D5 1,D5 1,E5 1|D5 2,G5 2
        |E5 1,E5 1,E5 2|E5 1,E5 1,E5 2|E5 1,G5 1,C5 1.5,D5 .5|E5 4|F5 1,F5 1,F5 1.5,F5 .5|F5 1,E5 1,E5 1,E5 .5,E5 .5|G5 1,G5 1,F5 1,D5 1|C5 4""",
        chords="C 4|C 4|C 4|F 4|F 4|G7 4|G7 4|C 4|C 4|C 4|C 4|F 4|F 4|G7 4|G7 4|C 4|C 4|C 4|C 4|C 4|F 4|C 4|D7 4|G7 4|C 4|C 4|C 4|C 4|F 4|C 4|G7 4|C 4"),
}

harp = Instrument(V, "Strings_Harp_*"); glock = Instrument(V, "Percussion_Glock_*", 1)
violins = Instrument(V, "*Violin_Section_susVib_*", 1); violas = Instrument(V, "*Viola_Section_susvib_*", 1)
cellos = Instrument(V, "*Cello_Section_susvib_*v1_1*", 1); pizz = Instrument(V, "*Cello_Section_pizzT_pizzT_[A-G][123]_*", 1)
bell = [trim(load(f"{V}/VSCO_1_Percussion_varMetal_various_sleighbell1_hit_{i}.wav")) for i in (1, 2, 3)]
bell = [fade(b / np.abs(b).max(), .001, .1)[:int(.8 * SR)] for b in bell]


def voicing(root, shape, lo, hi):
    return [n for n in range(lo, hi + 1) if (n - root) % 12 in shape]


def check(name, s):
    """Bars must add up, and strong beats should sit on the chord."""
    t = tune(s["tune"]); c = chords(s["chords"])
    a, b = sum(d for _, d in t) - s["up"], sum(d for *_, d in c)
    assert abs(b - a) in (0, s["up"]), (name, a, b)
    at, hit, all_ = -s["up"], 0, 0
    for n, d in t:
        if n is not None and at >= 0 and at % s["bar"] == 0:
            u = 0
            for r, sh, l in c:
                if u <= at < u + l: hit += (n - r) % 12 in sh; all_ += 1
                u += l
        at += d
    print(f"{name}: {hit}/{all_} bar starts on the chord")


def play(s, verse, buf, start):
    """Verse 0: harp alone. Verse 1: strings underneath, glockenspiel above."""
    u = 60 / s["bpm"]; k = s["key"]; at = -s["up"]; t = tune(s["tune"]); end = sum(d for _, d in t) - s["up"]
    hum = lambda: rng.normal(0, .007)
    slow = lambda x: start + x * u + (max(0, x - (end - s["bar"])) ** 2) * u * .035  # a small ritardando
    for n, d in t:
        if n is not None:
            strong = 1.0 if at % s["bar"] == 0 else .84
            g = strong * rng.uniform(.9, 1.0)
            add(buf, harp.note(n + k, max(d * u, .5) * 1.8, .7), slow(at) + hum(), .62 * g, .08)
            add(buf, harp.note(n + k + 12, 1.2, .6), slow(at) + hum() + .006, .20 * g, .12)
            if verse: add(buf, glock.note(n + k + (12 if n + k < 74 else 0), 1.6, .8), slow(at) + hum(), .085 * g, .3)
        at += d
    at = 0; step = .5 if s["bar"] == 3 else 1
    for r, sh, d in chords(s["chords"]):
        bass = min(voicing((r + k) % 12, (0,), 36, 47)); mid = voicing((r + k) % 12, sh, 50, 65)
        L = d * u
        add(buf, harp.note(bass + 12 if bass < 38 else bass, L * 1.3, .8), slow(at) + hum(), .40, -.25)
        i = 1
        while i * step < d - 1e-6:  # broken chord, up and down
            j = (i - 1) % (2 * len(mid) - 2); j = j if j < len(mid) else 2 * len(mid) - 2 - j
            add(buf, harp.note(mid[j], .9, .7), slow(at + i * step) + hum(), .21 * rng.uniform(.85, 1), -.15 + .06 * j)
            i += 1
        if verse:
            for inst, n, g, p in ((cellos, bass + 12 if bass < 40 else bass, .10, .35), (violas, mid[len(mid) // 2], .07, .1), (violins, voicing((r + k) % 12, sh, 60, 74)[-1], .055, -.35)):
                add(buf, inst.note(n, L + .15, .7, attack=.22), max(0, slow(at) - .06), g, p)
            if s["bells"]:
                for b in range(int(d)):
                    if s["bar"] != 3 or (at + b) % 3 == 0:
                        add(buf, bell[rng.integers(3)], slow(at + b) + hum(), .05 * (1 if (at + b) % 2 == 0 else .6), -.4)
        at += d
    return slow(end) - start


for name, s in SONGS.items():
    check(name, s)
    if len(sys.argv) > 3 and name not in sys.argv[3:]: continue
    u = 60 / s["bpm"]; buf = np.zeros((int(240 * SR), 2)); at = .4 + s["up"] * u
    for verse in (0, 1):
        at += play(s, verse, buf, at) + 1.0 * u + s["up"] * u
    n = int((at + 3.0) * SR); x = room(buf[:n], 2.2, .22, 4500, tail=False)
    x = fade(filt(filt(x, "high", 45), "low", 11000), .01, 2.5)
    save(f"{OUT}/{name}.ogg", x, lufs=-20, q=.45); print("  ", name, round(len(x) / SR, 1), "s")
