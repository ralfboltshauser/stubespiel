"""Small sampler over the VSCO 2 Community Edition recordings (CC0)."""
import glob, os, re, subprocess, numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, fftconvolve, resample_poly
SR = 44100
rng = np.random.default_rng(24)
SEMI = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi(name):  # "C#5" -> 73
    m = re.fullmatch(r"([A-G])([#b]?)(-?\d)", name)
    return SEMI[m[1]] + {"#": 1, "b": -1, "": 0}[m[2]] + 12 * (int(m[3]) + 1)


def filt(x, kind, f, o=2):
    return sosfilt(butter(o, f, kind, fs=SR, output="sos"), x, axis=0)


def load(path):
    """Stereo float, any format, starting right at the attack."""
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "2", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).astype(float)


def trim(x, floor=.02, pre=.002):
    e = np.abs(x).max(axis=1)
    i = int(np.argmax(e > floor * e.max()))
    return x[max(0, i - int(pre * SR)):]


def f0(x, near):
    """Fundamental close to `near` Hz: strongest sum of the first partials."""
    m = x.mean(axis=1)[int(.06 * SR):int(1.2 * SR)]
    n = 1 << 18
    s = np.abs(np.fft.rfft(m * np.hanning(len(m)), n))
    cand = near * 2 ** (np.arange(-100, 101) / 1200)
    score = sum(np.interp(cand * h, np.arange(len(s)) * SR / n, s) / h for h in (1, 2, 3))
    return cand[int(np.argmax(score))]


def fade(x, a=.002, b=.05):
    x = x.copy(); a, b = max(1, int(a * SR)), max(1, int(b * SR))
    x[:a] *= np.linspace(0, 1, a)[:, None]; x[-b:] *= np.linspace(1, 0, b)[:, None]
    return x


def speed(x, r):
    pos = np.arange(0, len(x) - 1, r)
    return np.stack([np.interp(pos, np.arange(len(x)), x[:, c]) for c in (0, 1)], 1)


class Instrument:
    def __init__(self, src, pattern, octave=0, tune=True):
        self.z = {}
        for p in sorted(glob.glob(os.path.join(src, pattern))):
            m = re.search(r"_([A-G][#_]?\d)[_.]", os.path.basename(p))
            k = midi(m[1].replace("_", "#")) + 12 * octave
            x = trim(load(p)); x /= np.abs(x).max()
            hz = 440 * 2 ** ((k - 69) / 12)
            self.z[k] = (x, f0(x, hz) / hz if tune else 1.0)
        assert self.z, pattern

    def note(self, n, dur=None, release=.25, attack=.002):
        k = min(self.z, key=lambda q: (abs(q - n), q))
        x, off = self.z[k]
        y = speed(x, 2 ** ((n - k) / 12) / off)
        if dur: y = y[:int((dur + release) * SR)]
        return fade(y, attack, min(release, len(y) / SR / 2))


def add(buf, x, at, gain=1.0, pan=0.0):
    i = int(at * SR); x = x[:max(0, len(buf) - i)]
    buf[i:i + len(x)] += x * gain * np.array([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)]) * 1.414


def room(x, sec=1.6, wet=.2, bright=5000, tail=True):
    n = int(sec * SR)
    ir = rng.normal(size=(n, 2)) * np.exp(-np.arange(n) / n * 6.9)[:, None]
    ir = filt(filt(ir, "low", bright), "high", 180); ir /= np.sqrt((ir ** 2).sum(axis=0))
    y = np.concatenate([x, np.zeros((n, 2))])
    w = np.stack([fftconvolve(x[:, c], ir[:, c]) for c in (0, 1)], 1)
    y[:len(w)] += wet * w
    return y if tail else y[:len(x)]


def loudness(x):
    p = subprocess.run(["ffmpeg", "-hide_banner", "-nostdin", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-af", "ebur128", "-f", "null", "-"], input=np.concatenate([x, np.zeros((max(0, SR // 2 - len(x)), 2))]).astype(np.float32).tobytes(), capture_output=True)
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", p.stderr.decode())[-1])


def save(path, x, peak=None, lufs=None, q=.5):
    if lufs is not None:
        x = x * 10 ** ((lufs - loudness(x)) / 20)
        top = np.abs(x).max()
        if top > .9: x = np.tanh(x / top * 1.2) / np.tanh(1.2) * .9
    else: x = x / np.abs(x).max() * peak
    with sf.SoundFile(path, "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=1 - q) as f:
        for i in range(0, len(x), 8192): f.write(x[i:i + 8192].astype(np.float32))
