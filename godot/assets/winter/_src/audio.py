"""Edits of BigSoundBank recordings for the winter games. The other sounds come from assets/sfx/_src/sounds.py.
usage: uv run --with numpy,scipy,soundfile python audio.py <dir with source oggs> <assets/winter dir>"""
import sys, subprocess, numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, sosfiltfilt, fftconvolve
SRC, OUT = sys.argv[1], sys.argv[2] + "/audio/"; SR = 44100; rng = np.random.default_rng(8)
def load(n): return np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", f"{SRC}/{n}.ogg", "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout, np.float32).astype(float)
def save(n, x, peak=.8, q=5):
    x = x / np.abs(x).max() * peak
    x = x.astype(np.float32)
    with sf.SoundFile(OUT + n + ".ogg", "w", SR, 1, format="OGG", subtype="VORBIS") as f:
        for i in range(0, len(x), 8192): f.write(x[i:i + 8192])
def bp(x, lo, hi, o=2): return sosfilt(butter(o, [lo, hi], "band", fs=SR, output="sos"), x)
def lp(x, f, o=2): return sosfilt(butter(o, f, "low", fs=SR, output="sos"), x)
def hp(x, f, o=2): return sosfilt(butter(o, f, "high", fs=SR, output="sos"), x)
def fade(x, a=.005, b=.05):
    x = x.copy(); a, b = int(a * SR), int(b * SR); x[:a] *= np.linspace(0, 1, a); x[-b:] *= np.linspace(1, 0, b); return x
def loop(x, xf=1.5):
    n = int(xf * SR); t = np.linspace(0, np.pi / 2, n); y = x[:-n].copy(); y[:n] = x[:n] * np.sin(t) + x[-n:] * np.cos(t); return y
def room(x, sec=1.4, wet=.25, bright=3500):
    n = int(sec * SR); ir = rng.normal(size=n) * np.exp(-np.arange(n) / n * 6.5); ir = lp(ir, bright); ir /= np.sqrt((ir ** 2).sum())
    return np.concatenate([x, np.zeros(n)]) + wet * np.pad(fftconvolve(x, ir), (0, 1))[: len(x) + n]
def pitch(x, r): 
    r = np.full(len(x), r) if np.isscalar(r) else r; pos = np.cumsum(r); pos = pos[pos < len(x) - 1]; return np.interp(pos, np.arange(len(x)), x)
t = lambda s: np.arange(int(s * SR)) / SR

# winter air
w = lp(load("0152"), 1100) + .30 * load("0152"); w = hp(w, 60); save("wind", loop(w[2 * SR:44 * SR], 4), .55, 3)
b = load("0135"); b = lp(b, 1900); save("bell", fade(room(b, 3.2, .8, 1500), .01, 1.5), .6, 4)
# applause
ap = np.zeros(int(6 * SR))
for n_, a, off, r in (("0814", 1, 1.0, 1.), ("3521", .9, 2.6, 1.04), ("0816", .8, 1.2, .97), ("0812", .7, 1.4, 1.02)):
    s = load(n_); s = s / np.sqrt((s ** 2).mean()); s = pitch(s, r)[int(off * SR):][: int(5.0 * SR)]; s = fade(s, .25, 1.6); ap[: len(s)] += s * a
save("applause", room(hp(ap, 250), 1.2, .15), .85)
# sweeping, snow, movement
s = load("0163"); env = np.sqrt(lp(s ** 2, 12).clip(0)); on = np.flatnonzero((env[1:] > .012) & (env[:-1] <= .012)); st = []
for i in on:
    if (not st or i - st[-1][0] > .3 * SR) and i + .34 * SR < len(s): st.append((i,))
y = np.zeros(int(2.4 * SR))
for k in range(10):
    i = st[k % len(st)][0]; v = fade(pitch(s[i:i + int(.34 * SR)], 1.15 + .1 * (k % 2)), .02, .1); a = int(k * .24 * SR); y[a:a + len(v)] += v[: len(y) - a]
save("sweep", hp(y, 300), .8)
sn = load("3363"); e = np.sqrt(lp(sn ** 2, 10).clip(0)); i = int(np.argmax(e[: 20 * SR])); save("snow", fade(lp(pitch(sn[max(0, i - int(.15 * SR)): i + int(.6 * SR)], .8), 5000), .01, .3), .9)
wsh = load("1795"); save("whoosh", fade(lp(wsh, 6000), .01, .1), .7)
# ice fishing
def cut(n_, a, b, pk=.85, r=1., out=None, lpf=None):
    v = pitch(load(n_), r)[int(a * SR):int(b * SR)]; v = lp(v, lpf) if lpf else v; save(out, fade(v, .004, .15), pk)
cut("1529", .05, 2.2, out="splash1"); cut("1531", .05, 1.9, out="splash2"); cut("1519", .1, 3.1, out="splash_big"); cut("1530", .05, 1.6, r=1.25, out="plop", lpf=3500)
cut("1436", 2, 5, pk=.6, out="reel"); cut("2205", 0, 1.9, out="crack", r=.7); cut("2207", 0, .85, out="crack2", r=.8)
