"""Derives game textures from the CC0 downloads.
usage: uv run --with numpy,scipy,pillow python textures.py <downloads dir> <assets/winter dir>"""
import sys, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, zoom
SRC, OUT = sys.argv[1], sys.argv[2] + "/tex/"
rng = np.random.default_rng(5)
A = lambda p, m="RGB": np.asarray(Image.open(p).convert(m)).astype(np.float32) / 255
def save(a, name, size=None, q=92):
    im = Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8))
    if size: im = im.resize((size, size), Image.LANCZOS)
    im.save(OUT + name, **({"quality": q} if name.endswith("jpg") else {}))
def tnoise(n, cells, seed):
    """tileable smooth noise 0..1"""
    r = np.random.default_rng(seed).random((n, n)); f = np.fft.fft2(r); k = np.fft.fftfreq(n) * n
    kk = np.hypot(*np.meshgrid(k, k)); f *= np.exp(-((kk - cells) / (cells * .5)) ** 2); v = np.fft.ifft2(f).real
    v = (v - v.mean()) / v.std(); return np.clip(v * .22 + .5, 0, 1)

# --- fir branch atlas: two composed branches, needles + settled snow -------------------
dif, alp, nor = A(SRC + "/t/twigs_diff"), A(SRC + "/t/twigs_alpha", "L"), A(SRC + "/t/twigs_nor_gl")
n0 = dif.shape[0]
crops = [(.305, .395, .635, .795), (.635, .445, .965, .835), (.645, .035, .945, .375), (.185, .035, .43, .32)]
def crop(b):
    x0, y0, x1, y1 = [int(v * n0) for v in b]
    return np.dstack([dif[y0:y1, x0:x1], nor[y0:y1, x0:x1], alp[y0:y1, x0:x1, None]])
twigs = [crop(b) for b in crops]
CW, CH = 1024, 2048
def layer(canvas, tw, ang, size, px, py, flip):
    t = tw[:, ::-1].copy() if flip else tw.copy()
    if flip: t[..., 3] = 1 - t[..., 3]
    hh = int(size); ww = int(size * t.shape[1] / t.shape[0]); D = int(np.hypot(hh, ww) * 2) + 4
    out = np.zeros((D, D, 7), np.float32)
    for ch in range(7):
        im = Image.fromarray(t[..., ch]).resize((ww, hh), Image.LANCZOS)
        sheet = Image.new("F", (D, D), 0.); sheet.paste(im, (D // 2 - ww // 2, D // 2 - hh))   # pivot = twig base
        out[..., ch] = np.asarray(sheet.rotate(ang, Image.BICUBIC))
    a = np.clip(out[..., 6:7], 0, 1); a = np.clip((a - .25) * 1.8, 0, 1)
    r = np.deg2rad(ang); nx, ny = out[..., 3] * 2 - 1, out[..., 4] * 2 - 1
    out[..., 3] = (nx * np.cos(r) - ny * np.sin(r)) * .5 + .5; out[..., 4] = (nx * np.sin(r) + ny * np.cos(r)) * .5 + .5
    x0, y0 = int(px - D / 2), int(py - D / 2)
    cx0, cy0, cx1, cy1 = max(x0, 0), max(y0, 0), min(x0 + D, CW), min(y0 + D, CH)
    s = np.s_[cy0 - y0:cy1 - y0, cx0 - x0:cx1 - x0]
    c = canvas[cy0:cy1, cx0:cx1]; aa = a[s]
    shade = rng.uniform(.75, 1.1)
    src = out[s].copy(); src[..., :3] *= shade
    c[..., :6] = c[..., :6] * (1 - aa) + src[..., :6] * aa; c[..., 6:7] = np.maximum(c[..., 6:7], aa)
atlas = np.zeros((CH, CW * 2, 4), np.float32); natl = np.zeros((CH, CW * 2, 3), np.float32)
for k in range(2):
    c = np.zeros((CH, CW, 7), np.float32); c[..., 3:5] = .5; c[..., 5] = 1
    c[..., :3] = [.16, .20, .09]
    n = 15
    for i in range(n):                                    # from base (bottom) to tip
        t = i / (n - 1); y = CH * (.985 - .80 * t); w = (1 - t) ** .8 * .80 + .20
        x = CW / 2 + np.sin(t * 5 + k * 2) * 18
        for side in (-1, 1):
            layer(c, twigs[rng.integers(0, 3)], side * -rng.uniform(46, 66) * (1 - .25 * t), CH * .30 * w * rng.uniform(.85, 1.12), x, y + rng.uniform(-20, 20), side < 0)
        layer(c, twigs[rng.integers(0, 4)], rng.uniform(-14, 14), CH * .20 * (w + .15), x, y, rng.random() < .5)
    layer(c, twigs[0], 0, CH * .19, CW / 2, CH * .195, False)
    yy = np.linspace(1, 0, CH)[:, None]; xx = np.linspace(-1, 1, CW)[None]
    a = c[..., 6]
    dens = gaussian_filter(a, 20)
    nz = np.asarray(Image.fromarray((tnoise(512, 14, 40 + k) * 255).astype(np.uint8)).resize((CW, CH), Image.BICUBIC)) / 255.
    n2 = np.asarray(Image.fromarray((tnoise(512, 60, 50 + k) * 255).astype(np.uint8)).resize((CW, CH), Image.BICUBIC)) / 255.
    s = np.clip((dens * 1.15 + (nz - .5) * .9 + (n2 - .5) * .35 - .62) * 7, 0, 1)
    s = np.clip(gaussian_filter(s, 2.0) * 1.7 - .3, 0, 1)
    sh = gaussian_filter(s, 7); gy, gx = np.gradient(sh); 
    sn = np.dstack([-gx * 26, gy * 26, np.ones_like(sh)]); sn += np.dstack([(n2 - .5) * .5, (nz - .5) * .3, 0 * nz]); sn /= np.linalg.norm(sn, axis=-1, keepdims=True)
    col = c[..., :3] * 1.0
    snow = np.array([.90, .94, 1.0]) * (.78 + .22 * np.clip(sh, 0, 1))[..., None]
    s3 = s[..., None]
    fa = np.maximum(a, s); fade = np.clip((CW / 2 - np.abs(np.arange(CW) - CW / 2)) / 30, 0, 1)[None] * np.clip(np.arange(CH) / 30, 0, 1)[:, None]
    atlas[:, k * CW:(k + 1) * CW] = np.dstack([col * (1 - s3) + snow * s3, fa * fade])
    natl[:, k * CW:(k + 1) * CW] = c[..., 3:6] * (1 - s3) + (sn * .5 + .5) * s3
# bleed colour outward so mipmaps do not darken the edges
m = (atlas[..., 3:] > .3).astype(np.float32); bl = atlas[..., :3] * m; acc = bl.copy(); wt = m.copy()
for sig in (4, 16, 64):
    b = np.dstack([gaussian_filter(bl[..., i], sig) for i in range(3)]); w = gaussian_filter(m[..., 0], sig)[..., None]
    f = (wt < .5) & (w > .01); acc = np.where(f, b / np.maximum(w, 1e-4), acc); wt = np.where(f, 1, wt)
atlas[..., :3] = np.where(wt > .5, acc, np.array([.4, .45, .45]))
save(atlas, "fir_branch.png"); save(natl, "fir_branch_n.png")

# --- ice: r = white veins and clouding, g = fine scratches, b = trapped bubbles ---------
i3, i4 = A(SRC + "/z/Ice003/Ice003_2K-JPG_Color.jpg", "L"), A(SRC + "/z/Ice004/Ice004_2K-JPG_Color.jpg", "L")
nrm = lambda v: np.clip((v - np.percentile(v, 2)) / (np.percentile(v, 99.3) - np.percentile(v, 2)), 0, 1)
hp = lambda v, s: v - gaussian_filter(v, s, mode="wrap")
bub = np.zeros((2048, 2048), np.float32); yy, xx = np.mgrid[0:2048, 0:2048]
cl = tnoise(2048, 5, 9)
for _ in range(5200):
    x, y = rng.integers(0, 2048, 2)
    if cl[y, x] < rng.uniform(.45, .8): continue
    r = rng.exponential(2.4) + 1.6; R = int(r + 3); gx, gy = np.meshgrid(np.arange(-R, R + 1), np.arange(-R, R + 1)); dd = np.hypot(gx, gy)
    v = np.clip(r - dd + .7, 0, 1) * (.35 + .65 * np.clip(dd / r, 0, 1) ** 2) * rng.uniform(.5, 1)
    ix = (x + gx) % 2048; iy = (y + gy) % 2048; bub[iy, ix] = np.maximum(bub[iy, ix], v)
save(np.dstack([nrm(i3) ** 1.2, nrm(i4) ** 1.3, bub]), "ice_layers.jpg", q=94)
def scratch(n, count, seed, lw):
    from PIL import ImageDraw
    r = np.random.default_rng(seed); im = Image.new("L", (n, n), 0); dr = ImageDraw.Draw(im)
    for _ in range(count):
        x, y, a, l, c = r.uniform(0, n), r.uniform(0, n), r.uniform(0, 6.28), r.exponential(n * .16) + 20, r.uniform(-1, 1) * .0035
        v = int(r.uniform(40, 255)); p = []
        for t in range(24): p.append((x, y)); x += np.cos(a) * l / 24; y += np.sin(a) * l / 24; a += c * l / 24
        for ox in (-n, 0, n):
            for oy in (-n, 0, n): dr.line([(u + ox, w + oy) for u, w in p], fill=v, width=int(r.integers(1, lw + 1)))
    return np.asarray(im).astype(np.float32) / 255
sc = scratch(4096, 900, 3, 4); sc = np.asarray(Image.fromarray((sc * 255).astype(np.uint8)).resize((2048, 2048), Image.LANCZOS)) / 255.
g2, g1 = np.gradient(gaussian_filter(sc, .7, mode="wrap")); base = A(SRC + "/z/Ice003/Ice003_2K-JPG_NormalGL.jpg") * 2 - 1
nn = np.dstack([base[..., 0] * .8 - g1 * 1.6, base[..., 1] * .8 + g2 * 1.6, np.ones((2048, 2048))]); nn /= np.linalg.norm(nn, axis=-1, keepdims=True)
save(np.dstack([nn[..., :2] * .5 + .5, sc]), "ice_surface.png")
# --- shared noise (r broad, g mid, b fine, a sparkle) ------------------------------------
def fb(c, s): 
    v = sum((tnoise(1024, c * 2 ** o, s + o) - .5) * .62 ** o for o in range(5)); return np.clip(v / v.std() * .17 + .5, 0, 1)
save(np.dstack([fb(3, 1), fb(12, 11), fb(48, 21)]), "noise.png")
# --- plain PBR sets ----------------------------------------------------------------------
def pbr(src, dst, size=1024):
    save(A(f"{SRC}/t/{src}_diffuse.jpg"), dst + "_a.jpg", size); save(A(f"{SRC}/t/{src}_nor_gl.jpg"), dst + "_n.jpg", size, 94); save(A(f"{SRC}/t/{src}_arm.jpg"), dst + "_r.jpg", size)
pbr("snow_02", "snow", 2048); pbr("weathered_brown_planks", "planks"); pbr("dark_wooden_planks", "beam"); pbr("white_plaster_rough_01", "plaster"); pbr("rock_face_03", "rock"); pbr("pine_bark", "bark", 512)
# window: warm room behind curtains, 4 variants
w = np.zeros((512, 512, 3), np.float32)
for i in range(4):
    r = np.random.default_rng(60 + i); yy, xx = np.mgrid[0:256, 0:256] / 255.
    lx, ly = r.uniform(.3, .7), r.uniform(.25, .4)
    g = .25 + .95 * np.exp(-((xx - lx) ** 2 + (yy - ly) ** 2) * 5)
    fold = .82 + .18 * np.sin(xx * 95 + np.sin(yy * 4) * 1.5); cur = np.clip((np.abs(xx - .5) - (.24 + .13 * yy ** 2)) * 30, 0, 1)
    c = g[..., None] * np.array([1., .60, .24]); c = c * (1 - cur[..., None]) + (g * .55 * fold)[..., None] * np.array([1., .50, .22]) * cur[..., None]
    sill = np.clip((yy - .80 + .05 * np.sin(xx * 17 + i) ** 2) * 40, 0, 1) * (1 - cur); c *= (1 - .75 * sill)[..., None]
    w[(i // 2) * 256:(i // 2 + 1) * 256, (i % 2) * 256:(i % 2 + 1) * 256] = c
save(w, "window.png")
