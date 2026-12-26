"""Every short sound except the untouched BigSoundBank edits: played on recorded instruments or cut from field recordings (all CC0).
usage: uv run --with numpy,scipy,soundfile python sounds.py <dir with VSCO samples> <dir with Freesound <id>.mp3> <repo>"""
import sys
from kit import *
V, F, REPO = sys.argv[1:4]
SFX, ICE, PHONE = REPO + "/godot/assets/sfx", REPO + "/godot/assets/winter/audio", REPO + "/controller/public/sfx"
os.makedirs(PHONE, exist_ok=True)

harp = Instrument(V, "Strings_Harp_*"); glock = Instrument(V, "Percussion_Glock_*", 1); marimba = Instrument(V, "*Marimba*", 1)
pizz = Instrument(V, "*Violin_Section_Pizz_*v1*", 1); low = Instrument(V, "*Cello_Section_pizzT_pizzT_[A-G][123]_*", 1)
horn = Instrument(V, "*Horn_sus_MOHorn_sus_[ACDF]*[234]_v1*", 1); violins = Instrument(V, "*Violin_Section_susVib_*", 1); cellos = Instrument(V, "*Cello_Section_susvib_*v1_1*", 1)


def one(name, lo=0, hi=None):
    x = trim(load(f"{V}/{name}.wav")); x = x / np.abs(x).max()
    return fade(x[int(lo * SR):int(hi * SR) if hi else None], .001, .06)


wood = [one(f"VSCO_1_Percussion_varWood_wood_click_{n}", hi=.35) for n in ("pp_1", "mp", "f")]
sleigh = one("VSCO_1_Percussion_varMetal_various_sleighbell2_hit_loud", hi=1.0); shake = one("VSCO_1_Percussion_varMetal_various_sleighbell1_shake1", hi=1.3)
tri = one("VSCO_1_Percussion_varMetal_triangle_1_triangle1_hit_mp", hi=2.5)
swell = one("VSCO_1_Percussion_varMetal_Cymbals_susp_susp_hit_softmall_roll2_cresc")
timp = one("Percussion_Timpani_Rolls_Timpani2_Roll_v3_rr1_Sum")
snare = [one(f"VSCO_1_Percussion_drums_snare_drum1_snare1_{n}_1", hi=.3) for n in ("ppp", "pp", "p", "mp")]


def level(x, db):
    """Loudest 100 ms, heard roughly like an ear does (little bass), at `db`."""
    m = (filt(x, "high", 250, 1) ** 2).mean(axis=1); w = int(.1 * SR)
    r = np.sqrt(np.convolve(np.pad(m, (w, w)), np.ones(w) / w, "valid").max())
    x = x * 10 ** (db / 20) / r
    top = np.abs(x).max()
    return x if top < .89 else np.tanh(x / top * 1.6) / np.tanh(1.6) * .89


def out(where, name, x, db, phone=None):
    x = level(x, db); quiet = np.flatnonzero(np.abs(x).max(axis=1) > .0006)
    x = fade(x[:quiet[-1] + 1], .0008, .03); save(f"{where}/{name}.ogg", x, peak=np.abs(x).max())
    print(f"{name:10s} {len(x) / SR:5.2f} s  peak {20 * np.log10(np.abs(x).max()):5.1f} dB")
    if phone is not None:
        m = level(filt(x, "high", 160)[:int(phone * SR)], -20); m = fade(m, .001, .08).astype(np.float32)
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-ac", "1", "-b:a", "64k", f"{PHONE}/{name}.mp3"], input=m.tobytes(), check=True)


def score(length, *notes):  # (instrument, note, at, gain[, duration, pan])
    b = np.zeros((int(length * SR), 2))
    for i, n, at, g, *r in notes:
        x = i.note(n, r[0] if r else None) if isinstance(i, Instrument) else i
        add(b, x, at, g, r[1] if len(r) > 1 else 0)
    return b


# ---- shared: a warm wooden and bell-like family, all in C major ----
out(SFX, "tick", score(.2, (wood[0], 0, 0, .8)), -25, .2)
out(SFX, "pop", room(score(.4, (marimba, 84, 0, .8, .1), (wood[1], 0, 0, .18)), .5, .08), -23, .4)
out(SFX, "count", room(score(.6, (marimba, 72, 0, .8, .25), (wood[1], 0, 0, .1)), .7, .1), -23)
out(SFX, "submit", room(score(.9, (marimba, 76, 0, .6, .2), (marimba, 83, .075, .7, .3), (harp, 88, .075, .3, .5)), .8, .12), -22, .8)
out(SFX, "join", room(score(1.8, (harp, 67, 0, .6, .6), (harp, 72, .085, .65, .6), (harp, 76, .17, .7, .8), (glock, 91, .17, .13, 1.2), (pizz, 72, .17, .25)), 1.2, .16), -20, 1.3)
gliss = [(harp, n, .034 * i, .30 + .022 * i, .5, -.4 + .055 * i) for i, n in enumerate((60, 62, 64, 67, 69, 72, 74, 76, 79, 81, 84, 86, 88))]
out(SFX, "reveal", room(score(2.6, *gliss, (glock, 91, .45, .30, 1.8), (glock, 96, .45, .22, 1.8, .2), (harp, 60, .45, .5, 1.6), (harp, 84, .45, .5, 1.4), (tri, 0, .45, .05)), 1.8, .2), -20, 1.7)
out(SFX, "correct", room(score(2.2, (glock, 79, 0, .35, .6), (glock, 84, .10, .38, .8), (glock, 88, .20, .42, 1.5), (harp, 60, .20, .5, 1.4), (harp, 67, .20, .4, 1.4), (harp, 76, .20, .4, 1.4), (pizz, 72, .20, .25)), 1.5, .18), -19, 1.4)
out(SFX, "wrong", room(score(1.2, (low, 55, 0, .8, .3), (marimba, 55, 0, .3, .2), (low, 51, .20, .9, .7), (marimba, 51, .20, .35, .4), (pizz, 63, .20, .3)), .9, .14), -21, 1.0)


def brass(long):
    n = []
    for at, d in ((0, .10), (.17, .10), (.34, long)):
        for k, g in ((60, .5), (64, .42), (67, .42)) if at < .3 else ((60, .5), (67, .45), (72, .5), (76, .32)): n.append((horn, k, at, g, d))
        n += [(low, 48 if at < .3 else 36, at, .6), (pizz, 72 if at < .3 else 84, at, .35)]
    n += [(violins, k, .34, .22, long) for k in (72, 76, 79)] + [(cellos, 48, .34, .3, long)]
    return n + [(glock, k, .34 + .07 * i, .26, 1.6) for i, k in enumerate((84, 88, 91, 96))] + [(tri, 0, .34, .06)]


out(SFX, "fanfare", room(score(3.0, *brass(1.0)), 1.9, .22), -17, 2.2)
roll = score(1.8, (timp[int(.4 * SR):], 0, 0, .7)); t = 0.0
while t < 1.76:
    k = t / 1.8; add(roll, snare[min(3, int(k * 4))], t, (.10 + .5 * k ** 1.6) * rng.uniform(.85, 1.1), rng.uniform(-.1, .1)); t += .045 * rng.uniform(.95, 1.05)
e = np.linspace(0, 1, len(roll))[:, None]; add(roll, swell[-int(1.8 * SR):] if len(swell) > 1.8 * SR else swell, 0, .12)
out(SFX, "drumroll", fade(roll * (.12 + .88 * e ** 1.5), .02, .05), -20)

up = [(harp, n, .05 * i, .4, .7, -.2 + .08 * i) for i, n in enumerate((67, 72, 76, 79, 84))]
out(SFX, "lead", room(score(2.2, *up, *[(horn, k, .25, .34, .45) for k in (60, 64, 67)], (glock, 88, .25, .3, 1.2), (glock, 91, .33, .3, 1.4), (sleigh, 0, .25, .2)), 1.5, .18), -20)
drum = timp[int(.4 * SR):int(1.5 * SR)] * np.linspace(.2, 1, int(1.1 * SR))[:, None] ** 1.6
out(SFX, "finale", room(score(3.6, (drum, 0, 0, .8), (sleigh, 0, 1.05, .35), *[(horn, k, 1.05, .45, 1.3) for k in (48, 55, 60, 64, 67)], *[(violins, k, 1.05, .22, 1.3) for k in (72, 76, 79)], (cellos, 48, 1.05, .35, 1.3), (low, 36, 1.05, .7), *[(glock, k, 1.05 + .08 * i, .24, 1.5) for i, k in enumerate((84, 88, 91, 96))]), 2.0, .22), -18)

# ---- on the ice ----
fs = lambda n, a, b: load(f"{F}/{n}.mp3")[int(a * SR):int(b * SR)]
unit = lambda x: x / np.abs(x).max()
for i, a in enumerate((.50, 2.86, 5.0)):  # granite under a hammer, slowed down, with a wooden body
    g = trim(filt(fs(719406, a, a + .35), "high", 150)); g = unit(fade(speed(g, .62), .0005, .15))
    body = marimba.note(41 + 2 * i, .07, .12)
    out(ICE, f"clack{i + 1}", room(score(.7, (g, 0, 0, .75), (body, 0, 0, .8), (wood[2], 0, .001, .35)), .9, .14, 3500), -15)
out(ICE, "thud", filt(score(.4, (marimba, 36, 0, .8, .06), (unit(fs(751706, 8.7, 9.0)), 0, 0, .15)), "low", 1400), -22)
g = fs(667729, 64, 73.5); g = filt(filt(g, "low", 1500), "high", 70) + .25 * filt(g, "band", [1500, 3800])  # a board gliding over hard snow
env = np.sqrt(filt((g ** 2).mean(axis=1, keepdims=True), "low", 2).clip(1e-7)); g = g / env.clip(env.mean() * .4)
n = int(1.5 * SR); w = np.linspace(0, np.pi / 2, n)[:, None]; lp = g[SR // 2:-n].copy(); lp[:n] = lp[:n] * np.sin(w) + g[-n:] * np.cos(w)
lp = lp / np.sqrt((lp ** 2).mean()) * .12; save(f"{ICE}/glide.ogg", lp, peak=min(.8, np.abs(lp).max())); print("glide", round(len(lp) / SR, 2))
out(ICE, "ooh", room(fade(fs(870652, .1, 2.2), .02, .3), 1.2, .14), -20)
out(ICE, "wow", room(fade(fs(870652, 3.5, 5.5), .02, .3), 1.2, .14), -19)
a = fade(fs(124996, .05, 1.95), .02, .4); aw = np.zeros((int(2.6 * SR), 2))
for r, at, g, p in ((1, 0, 1, 0), (.93, .05, .7, -.7), (1.08, .09, .6, .7)): add(aw, speed(a, r), at, g, p)
out(ICE, "aww", room(aw, 1.2, .14), -21)
out(ICE, "cheer", room(fade(np.concatenate([fs(752709, .28, 2.85)]), .02, .5), 1.2, .1), -18)
party = np.zeros((int(5 * SR), 2)); add(party, fade(fs(264377, 9.8, 14.6), .15, 2.4), 0, .8); add(party, fade(fs(462362, 0, 4.4), .1, 1.2), .2, .8)
out(ICE, "party", party, -20)
for i, (k, more) in enumerate((((72,), ()), ((76,), (72,)), ((79, 84), (72, 76)), ((84, 88, 91), (60, 72, 79)))):
    out(ICE, f"chime{i + 1}", room(score(2.4, *[(glock, q, .08 * j, .4, 1.4) for j, q in enumerate(k)], *[(harp, q, .08 * (len(k) - 1), .4, 1.4) for q in more], (harp, k[0] - 12, 0, .4, 1.2)), 1.7, .2), -21 + i)
out(ICE, "tick", score(.2, (wood[0], 0, 0, .8)), -25)
out(ICE, "win", room(score(3.6, *brass(1.5), *[(harp, q, .5 + .05 * i, .3, 1.2) for i, q in enumerate((72, 76, 79, 84, 88, 91))]), 2.1, .24), -17)
out(ICE, "ring", room(score(1.6, (sleigh, 0, 0, .7), (shake, 0, .12, .6), (glock, 96, 0, .12, .8), (glock, 96, .16, .12, .8)), .8, .1), -19)
c = unit(fade(speed(fs(342546, 4.1, 4.5), .22), .002, .5)); out(ICE, "iceboom", room(filt(c, "low", 900), 3.0, .9, 900), -26)
