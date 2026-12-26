"""Heightfields for the lake valley: near terrain, eroded mountains, forest and village layout.
usage: uv run --python 3.12 --with numpy,scipy,pillow,numba python terrain.py <build dir> <assets/winter dir>"""
import sys, numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from numba import njit
from PIL import Image
OUT, ASSETS = sys.argv[1:3]
rng = np.random.default_rng(31)

def noise(n, cells, seed):
    r = np.random.default_rng(seed); g = r.random((cells + 3, cells + 3)) * 2 - 1
    c = np.linspace(0, cells, n) + 1
    y, x = np.meshgrid(c, c, indexing="ij")
    return map_coordinates(g, [y, x], order=3, mode="reflect")

def fbm(n, cells, octaves, seed, gain=.5, ridged=False):
    out = np.zeros((n, n)); a = 1.; w = 1.
    for o in range(octaves):
        c = cells * 2 ** o
        if c > n // 2: break
        v = noise(n, c, seed + o)
        if ridged:
            v = (1 - np.abs(v) * 1.6) ** 2 * np.clip(w, 0, 1); w = v * 1.6
        out += v * a; a *= gain
    return out

@njit(cache=True)
def uplift_erode(h, U, dx, steps, dt, K, m, tan_max):
    """Stream-power landscape evolution (implicit, D8): gives real ridges and drainage."""
    n = h.shape[0]; N = n * n
    rec = np.empty(N, np.int64); dist = np.empty(N)
    for it in range(steps):
        hf = h.ravel()
        for i in range(n):
            for j in range(n):
                k = i * n + j; rec[k] = k; dist[k] = 1.; best = 0.
                if i == 0 or j == 0 or i == n - 1 or j == n - 1: continue
                for a in (-1, 0, 1):
                    for b in (-1, 0, 1):
                        if a == 0 and b == 0: continue
                        q = k + a * n + b; l = dx * (a * a + b * b) ** .5
                        s = (hf[k] - hf[q]) / l
                        if s > best: best = s; rec[k] = q; dist[k] = l
        order = np.argsort(hf)
        A = np.full(N, dx * dx)
        for t in range(N - 1, -1, -1):
            k = order[t]
            if rec[k] != k: A[rec[k]] += A[k]
        for t in range(N):
            k = order[t]; r = rec[k]
            if r == k:
                i = k // n; j = k % n
                if i > 0 and j > 0 and i < n - 1 and j < n - 1 and U.ravel()[k] > .05:
                    mn = 1e9
                    for a in (-1, 0, 1):
                        for b in (-1, 0, 1):
                            if a or b: mn = min(mn, hf[k + a * n + b])
                    hf[k] = mn + .02
                continue
            c = K * dt * A[k] ** m / dist[k]
            v = (hf[k] + U.ravel()[k] * dt + c * hf[r]) / (1 + c)
            hf[k] = min(v, hf[r] + tan_max * dist[k])
        h = hf.reshape(n, n)
    return h

# --- mountains: 5.2 km square, 2048 px -------------------------------------------------
N, SIZE = 2048, 5200.
c = (np.arange(N) / (N - 1) - .5) * SIZE
Z, X = np.meshgrid(c, c, indexing="ij")
R = np.hypot(X, Z); ang = np.arctan2(X, -Z)
hero = 1.25 * np.exp(-((ang + .20) / .24) ** 2) + .75 * np.exp(-((ang - .62) / .22) ** 2) + .5 * np.exp(-((ang + .85) / .3) ** 2)
def rs(a, n): return map_coordinates(a, np.meshgrid(np.linspace(0, a.shape[0] - 1, n), np.linspace(0, a.shape[0] - 1, n), indexing="ij"), order=1)
ring = np.clip((R - 380) / 700, 0, 1); ring = ring * ring * (3 - 2 * ring); ring *= np.clip((2700 - R) / 700, .25, 1)
U = ring * (.55 + .75 * hero) * (1 + .7 * fbm(N, 8, 4, 100))
U = np.where(ring > .02, U, 0)
lo = 512
sink = np.minimum(np.clip(R - 380, 0, None), np.clip(SIZE / 2 - np.maximum(abs(X), abs(Z)), 0, None))
h = rs(sink * .06 + fbm(N, 20, 6, 300) * 14, lo)
h = uplift_erode(h, rs(U, lo), SIZE / lo, 260, 8., .011, .45, 1.1)
h = rs(gaussian_filter(h, .6), 1024) + rs(fbm(N, 160, 3, 500), 1024) * 3
h = uplift_erode(h, rs(U, 1024), SIZE / 1024, 40, 6., .012, .45, 1.3)
ii, jj = np.meshgrid(np.linspace(0, 1023, N), np.linspace(0, 1023, N), indexing="ij")
h = map_coordinates(h, [ii + fbm(N, 14, 3, 71) * 14, jj + fbm(N, 14, 3, 72) * 14], order=1, mode="nearest")  # hides the D8 grid
h = gaussian_filter(h, .8)
print("raw height", h.max())
H = h * 760. / h.max() + fbm(N, 200, 3, 640, .5) * 4 * ring - 12
edge = np.clip((SIZE / 2 - np.maximum(abs(X), abs(Z))) / 300, 0, 1); H *= edge
gz, gx = np.gradient(H, SIZE / (N - 1))
nrm = np.stack([-gx, np.ones_like(H), -gz], -1); nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
cav = np.clip((gaussian_filter(H, 7) - H) / 14 * .5 + .5, 0, 1)
Image.fromarray((np.clip(nrm * .5 + .5, 0, 1) * 255).astype(np.uint8)).save(ASSETS + "/tex/mountain_normal.png")
Image.fromarray((cav * 255).astype(np.uint8)).save(ASSETS + "/tex/mountain_cavity.png")
np.savez(OUT + "/mountains.npz", H=H[::4, ::4].astype(np.float32), c=c[::4].astype(np.float32))

# --- valley: 480 m square, 1 m ---------------------------------------------------------
M, S = 481, 480.
c2 = (np.arange(M) / (M - 1) - .5) * S
z2, x2 = np.meshgrid(c2, c2, indexing="ij")
th = np.arctan2(z2 - 14, x2); rad = np.hypot(x2 / 1.25, z2 - 14)
wob = 5 * np.sin(3 * th + .6) + 3 * np.sin(5 * th + 2) + 1.5 * np.sin(9 * th)
d = rad - (52 + wob)                       # signed distance to the shore, roughly metres
f = fbm(M, 8, 6, 700) ; g = fbm(M, 40, 3, 800)
bank = 1.5 * (1 - np.exp(-np.clip(d, 0, None) / 3.2))
vill = np.exp(-((x2 + 4) / 62) ** 2) * np.clip((-z2 - 30) / 12, 0, 1)
hill = np.clip(d - 6, 0, None) * .11 + np.clip(d - 34, 0, None) ** 1.25 * .055
flat = np.clip(d - 6, 0, None) * .075 + np.clip(d - 52, 0, None) ** 1.2 * .03
hh = hill * (1 - vill) + flat * vill
hv = np.where(d > 0, bank + hh + (f * 2.2 * np.clip(d / 40, 0, 1) + g * .22 * np.clip(d / 3, 0, 1)), np.clip(d, -6, 0) * .25 - .05)
np.savez(OUT + "/valley.npz", H=hv.astype(np.float32), c=c2.astype(np.float32))
def height(x, z): return map_coordinates(hv, [[(z / S + .5) * (M - 1)], [(x / S + .5) * (M - 1)]], order=1)[0]
def dist(x, z): return map_coordinates(d, [[(z / S + .5) * (M - 1)], [(x / S + .5) * (M - 1)]], order=1)[0]

# --- village --------------------------------------------------------------------------
houses = []  # x, z, yaw toward the lake, kind
spots = [(-35, -47, .5, 1), (-24, -52, .25, 0), (-13.5, -46.5, .1, 2), (-2, -53, -.05, 1), (9.5, -47.5, -.15, 0), (20, -53, -.3, 2), (31, -48, -.55, 1),
         (-30, -66, .3, 2), (-18, -68, .1, 1), (12, -66, -.1, 1), (24, -69, -.25, 0), (-43, -60, .6, 0), (40, -62, -.5, 2), (2, -84, 0, 2), (-22, -86, .15, 0), (21, -88, -.2, 1)]
for x, z, yaw, k in spots: houses.append((x, height(x, z) - .02, z, yaw, k))
church = (-6.5, height(-6.5, -70) - .05, -70, .12, 3); houses.append(church)
for hx, _, hz, _, k in houses:                      # level pads, so plinths do not stick out of the slope
    r = np.hypot(x2 - hx, z2 - hz); w = np.clip((14 - r) / 6, 0, 1); w = w * w * (3 - 2 * w)
    hv += w * (height(hx, hz) + .05 - hv)
np.savez(OUT + "/valley.npz", H=hv.astype(np.float32), c=c2.astype(np.float32))
# --- forest ---------------------------------------------------------------------------
near, far = [], []
dens = fbm(M, 14, 4, 900)
tries = 0
P = []
grid = {}
while tries < 60000:
    tries += 1
    x, z = rng.uniform(-225, 225, 2)
    dd = dist(x, z)
    if dd < 4: continue
    if min(np.hypot(x - q[0], z - q[2]) for q in houses) < 8.0: continue
    corridor = abs(x) < 44 and -84 < z < -34          # keep the village readable
    if corridor and rng.random() > .05: continue
    if z < -84 and abs(x) < 10 and z > -100: continue
    den = map_coordinates(dens, [[(z / S + .5) * (M - 1)], [(x / S + .5) * (M - 1)]], order=1)[0]
    if den < -.15 and dd < 70: continue
    if z > 40: continue
    if dd > 60 and rng.random() < .55: continue      # mostly hidden behind the front rows
    if dd > 110 and rng.random() < .6: continue
    key = (int(x // 4), int(z // 4)); mn = 3.0 if dd > 20 else 3.6
    if any(np.hypot(x - a, z - b) < mn for i in (-1, 0, 1) for j in (-1, 0, 1) for a, b in grid.get((key[0] + i, key[1] + j), [])): continue
    grid.setdefault(key, []).append((x, z))
    s = rng.uniform(.65, 1.25) * (0.8 if dd < 12 else 1.0) * (1.25 if dd > 90 else 1.0)
    row = (x, height(x, z) - .15, z, s, rng.uniform(0, 6.28))
    (near if np.hypot(x, z - 10) < 92 else far).append(row)
print("near trees", len(near), "far trees", len(far))
fmt = lambda rows: ", ".join("%.2f" % v for r in rows for v in r)
with open(ASSETS + "/layout.gd", "w") as fo:
    fo.write("## Generated by _src/terrain.py. Do not edit.\nextends RefCounted\n\n")
    fo.write("## x, y, z, yaw, kind\nconst HOUSES: Array[float] = [%s]\n" % fmt(houses))
    fo.write("## x, y, z, scale, yaw\nconst TREES_NEAR: Array[float] = [%s]\n" % fmt(near))
    fo.write("const TREES_FAR: Array[float] = [%s]\n" % fmt(far))
print('H max', H.max())
sh = np.clip(np.array(Image.fromarray(((nrm @ np.array([.7, .35, .3])).clip(0, 1) * 255).astype(np.uint8))), 0, 255)
Image.fromarray(sh).resize((1024, 1024)).save(OUT + "/mountain_shade.png")
# shore mask for the ice shader: 0 on open ice, 1 at the bank
Image.fromarray((np.clip(1 + d / 26, 0, 1) * 255).astype(np.uint8)).save(ASSETS + "/tex/shore.png")
