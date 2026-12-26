"""The snowman avatars and reactions: all modelled here, rendered with Cycles, framed automatically.
usage: nice -n 15 Blender -b -t 4 -P faces.py -- <out dir> <size> <samples> [ids...]   (then pack.py makes the final files)
x = right, z = up, the camera looks along +y. S(x, z) is the y of the front of the head there, so parts sit on it."""
import bpy, bmesh, sys, math, random
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
args = sys.argv[sys.argv.index("--") + 1:]
OUT, SIZE, SAMPLES, ONLY = args[0], int(args[1]), int(args[2]), args[3:]
R, V, pi = math.radians, Vector, math.pi
JOBS = {}
def job(f): JOBS[f.__name__] = f; return f

# ---------------------------------------------------------------- materials
def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c) + (1,)
def mat(h, rough=.35, metal=0., coat=.5, sss=0., glow=0.):
    n = f"{h}{rough}{metal}{coat}{sss}{glow}"
    if n in bpy.data.materials: return bpy.data.materials[n]
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"].inputs
    b["Base Color"].default_value = lin(h); b["Roughness"].default_value = rough; b["Metallic"].default_value = metal
    b["Clearcoat"].default_value = coat; b["Clearcoat Roughness"].default_value = .12
    if sss: b["Subsurface"].default_value = sss; b["Subsurface Color"].default_value = lin(h); b["Subsurface Radius"].default_value = (.2, .22, .3)
    if glow: b["Emission"].default_value = lin(h); b["Emission Strength"].default_value = glow
    return m
SNOW = "#e9f1ff"
snow = lambda h=SNOW: mat(h, .5, coat=.25, sss=.25)
felt = lambda h: mat(h, .8, coat=0)
ice = lambda h: mat(h, .08, coat=1, sss=.4, glow=.25)
coal = lambda: mat("#14151c", .18, coat=1)
white = lambda: mat("#ffffff", .18, coat=1)
ORANGE = "#ff7a1c"

# ---------------------------------------------------------------- geometry
def new(v, f, m, smooth=True):
    me = bpy.data.meshes.new("o"); me.from_pydata([tuple(p) for p in v], [], f); me.update()
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("o", me); bpy.context.collection.objects.link(o); me.materials.append(m)
    if smooth: me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    return o
def rings(rs, close=False, caps=True):
    k = len(rs[0]); n = len(rs)
    f = [(i * k + j, i * k + (j + 1) % k, ((i + 1) % n) * k + (j + 1) % k, ((i + 1) % n) * k + j) for i in range(n if close else n - 1) for j in range(k)]
    if caps and not close: f += [tuple(range(k)), tuple(range((n - 1) * k, n * k))]
    return [p for r in rs for p in r], f
def rot3(rot): return Matrix.Rotation(rot[2], 3, "Z") @ Matrix.Rotation(rot[1], 3, "Y") @ Matrix.Rotation(rot[0], 3, "X")
def sph(at, r, m, rot=(0, 0, 0), n=48, fn=None):
    r = r if isinstance(r, tuple) else (r, r, r); M = rot3(rot); k = n // 2; rs = []
    for i in range(k + 1):
        a = pi * min(max(i, .02), k - .02) / k; rs.append([V((math.sin(a) * math.cos(2 * pi * j / n), math.sin(a) * math.sin(2 * pi * j / n), math.cos(a))) for j in range(n)])
    if fn: rs = [[fn(p) for p in q] for q in rs]
    return new(*rings([[V(at) + M @ V((p.x * r[0], p.y * r[1], p.z * r[2])) for p in q] for q in rs]), m)
def cap(c, r, d, ang, m, lip=0, lipm=None):
    """The part of an ellipsoid within ang degrees of the direction d."""
    r = r if isinstance(r, tuple) else (r, r, r); q = V(d).normalized().to_track_quat("Z", "Y"); ang = R(ang); rs = []
    P = lambda a, b: V(c) + V([x * y for x, y in zip(r, q @ V((math.sin(a) * math.cos(b), math.sin(a) * math.sin(b), math.cos(a))))])
    for i in range(25): rs.append([P(max(ang * i / 24, .004), 2 * pi * j / 48) for j in range(48)])
    o = new(*rings(rs), m)
    if lip: loop([P(ang, 2 * pi * j / 40) for j in range(40)], lip, lipm or m)
    return o
def loop(pts, r, m, closed=True):
    c = bpy.data.curves.new("t", "CURVE"); c.dimensions = "3D"; c.bevel_depth = r; c.bevel_resolution = 6; c.use_fill_caps = True; c.resolution_u = 4
    s = c.splines.new("BEZIER"); s.bezier_points.add(len(pts) - 1); s.use_cyclic_u = closed
    for p, q in zip(s.bezier_points, pts): p.co = q; p.handle_left_type = p.handle_right_type = "AUTO"
    o = bpy.data.objects.new("t", c); bpy.context.collection.objects.link(o); c.materials.append(m); return o
def spline(pts, n):
    P = [V(p) for p in pts]; P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]; o = []
    for i in range(n):
        u = (len(pts) - 1) * i / (n - 1); k = min(int(u), len(pts) - 2); t = u - k; a, b, c, d = P[k:k + 4]
        o.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return o
def sweep(pts, r, m, n=60, k=28, flat=1.):
    """A tube through pts with the radius r(t) (or a number: round ends); flat scales its depth."""
    P = spline(pts, n); rs = []; ref = V((0, 1, 0)) if abs((P[-1] - P[0]).normalized().y) < .85 else V((1, 0, 0)); L = sum((b - a).length for a, b in zip(P, P[1:]))
    for i, p in enumerate(P):
        T = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized(); A = T.cross(ref).normalized(); B = A.cross(T); t = i / (n - 1)
        if callable(r): q = r(t)
        else: e = min(t, 1 - t) * L / r; q = r * math.sqrt(max(.0004, 1 - (1 - min(e, 1)) ** 2))
        rs.append([p + A * math.cos(2 * pi * j / k) * q + B * math.sin(2 * pi * j / k) * q * flat for j in range(k)])
    return new(*rings(rs), m)
def lathe(prof, m, at=(0, 0, 0), rot=(0, 0, 0), fn=None, n=96, s=1.):
    P = [(p.x, p.y) for p in spline([(a, b, 0) for a, b in prof], len(prof) * 6)]; M = rot3(rot)
    f = fn or (lambda a, z: 1)
    return new(*rings([[V(at) + M @ (V((max(r, .001) * f(2 * pi * j / n, z) * math.cos(2 * pi * j / n), max(r, .001) * f(2 * pi * j / n, z) * math.sin(2 * pi * j / n), z)) * s) for j in range(n)] for r, z in P], caps=False), m)
def torus(at, Rr, r, m, rot=(0, 0, 0), sc=(1, 1, 1)):
    M = rot3(rot); return new(*rings([[V(at) + M @ V(((Rr + r * math.cos(b)) * math.cos(a) * sc[0], (Rr + r * math.cos(b)) * math.sin(a) * sc[1], r * math.sin(b) * sc[2])) for b in [2 * pi * j / 24 for j in range(24)]] for a in [2 * pi * i / 80 for i in range(80)]], close=True), m)
def extrude(pts, d, m, at=(0, 0, 0), rot=(0, 0, 0), bev=.05):
    n = len(pts); M = rot3(rot); v = [V(at) + M @ V((x, y, z)) for y in (-d / 2, d / 2) for x, z in pts]
    o = new(v, [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)], m, False)
    b = o.modifiers.new("b", "BEVEL"); b.width = bev; b.segments = 5; b.limit_method = "ANGLE"; b.angle_limit = R(35)
    o.data.use_auto_smooth = True; o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons)); return o
def box(at, s, m, rot=(0, 0, 0), bev=.04): return extrude([(-s[0] / 2, -s[2] / 2), (s[0] / 2, -s[2] / 2), (s[0] / 2, s[2] / 2), (-s[0] / 2, s[2] / 2)], s[1], m, at, rot, bev)

# ---------------------------------------------------------------- the head and what sits on it
SURF = []
def surf(o):
    SURF.append(BVHTree.FromPolygons([v.co for v in o.data.vertices], [p.vertices for p in o.data.polygons])); return o
def S(x, z):
    ys = [h[0].y for h in (b.ray_cast(V((x, -9, z)), V((0, 1, 0))) for b in SURF) if h[0]]
    return min(ys) if ys else SURF[0].find_nearest(V((x, -.3, z)))[0].y
def on(x, z, off=0.): return V((x, S(x, z) - off, z))
def head(r=(1, .92, .95), m=None, fn=None): SURF.clear(); return surf(sph((0, 0, 0), r, m or snow(), n=96, fn=fn))
def ell(cx, cz, a, b, rot=0., n=40, wob=0, k=5):
    o = []
    for i in range(n):
        t = 2 * pi * i / n; q = 1 + wob * math.sin(k * t + 1); x, z = a * q * math.cos(t), b * q * math.sin(t); o.append((cx + x * math.cos(R(rot)) - z * math.sin(R(rot)), cz + x * math.sin(R(rot)) + z * math.cos(R(rot))))
    return o
def puff(pts, h, m, off=0., c=None, p=2.):
    """A soft cushion with the outline pts, lying on the head."""
    c = c or (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)); T = [1, .99, .96, .9, .8, .65, .5, .35, .2, .02]
    return new(*rings([[on(c[0] + (x - c[0]) * t, c[1] + (z - c[1]) * t, off + h * max(0, 1 - t ** p) ** .5 - .01) for x, z in pts] for t in T]), m)
def eye(x, z, r, look=(0, 0), pr=.5, lid=None, low=None, lidm=None, iris=None, out=.35, ring="#8ea9d6", shine=True):
    """lid = (k, tilt): covered down to k * r (1 = open, 0 = half); low = the same from below."""
    y = S(x, z); c = V((x, y - r * out, z)); d = V((look[0], -1, look[1])).normalized(); lidm = lidm or snow("#cddcf7")
    if ring: cap(c + V((0, .02, 0)), (r * 1.10, r * .8, r * 1.10), (0, -1, 0), 95, snow(ring))
    sph(c, r, white())
    if iris: cap(c, r * 1.012, d, math.degrees(math.asin(min(.95, pr * 1.55))), mat(iris, .2, coat=1))
    if pr: cap(c, r * 1.025, d, math.degrees(math.asin(pr)), coal())
    if pr and shine: sph(c + (d + V((-.24, 0, .30)) * (pr / .5)).normalized() * r * 1.0, r * .17 * (.5 + pr), mat("#ffffff", .3, glow=1.))
    for q, s in ((lid, 1), (low, -1)):
        if q: cap(c, r * 1.09, (s * math.sin(R(q[1])), -.12, s * math.cos(R(q[1]))), math.degrees(math.acos(max(-1, min(1, q[0])))), lidm, r * .09)
    return c
def line(pts, r, m, off=0.): return sweep([on(x, z, off) for x, z in pts], r, m)
def squeeze(x, z, w, q, r=.07):
    """A tightly shut eye, > or <; the tip points to the nose."""
    for u in (-1, 1): line([(x + q * w, z + u * w * .68), (x, z + u * w * .34), (x - q * w, z)], r, coal(), .05)
def brow(x, z, w, tilt, r=.085, m=None, arch=.08, off=.06):
    a = R(tilt); q = [(-w, -arch), (0, 0), (w, -arch)]
    return line([(x + u * math.cos(a) - v * math.sin(a), z + u * math.sin(a) + v * math.cos(a)) for u, v in q], r, m or coal(), off)
def carrot(x, z, d, L=.75, r=.19, bend=(0, 0, 0), m=None, bite=0):
    a = on(x, z, -.10); d = V(d).normalized(); P = [a, a + d * L * .5 + V(bend) * .35, a + d * L + V(bend)]; m = m or mat(ORANGE, .4, coat=.4)
    if bite: return sweep(P, lambda t: r * (1 - .3 * t) + .010 * math.sin(t * 26), m)
    return sweep(P, lambda t: r * max(.02, (1 - t ** 1.5)) ** .75 * (1 + .05 * math.sin(t * 34)) + .004, m, n=80)
def grin(cx, cz, w, up, dn, tilt=0.):
    """An open smile: the upper edge bends by up, the lower one by dn."""
    X = [-1 + i / 12 for i in range(25)]; p = [(x * w, -up * (1 - x * x)) for x in X] + [(x * w, -up * (1 - x * x) - (dn - up) * (1 - abs(x) ** 2.6)) for x in X[::-1][1:-1]]; a = R(tilt)
    return [(cx + x * math.cos(a) - z * math.sin(a), cz + x * math.sin(a) + z * math.cos(a)) for x, z in p]
def mouth(pts, lip=.05, m=None, lipm=None):
    puff(pts, .015, m or mat("#4a0f1e", .5, coat=.2), .015)
    if lip: loop([on(x, z, .02) for x, z in pts[::2]], lip, lipm or snow("#d5e2fa"))
def tongue(x, z, a, b, rot=0, h=.10, off=.03):
    puff(ell(x, z, a, b, rot), h, mat("#ff5f7e", .3, coat=.8, sss=.2), off)
def tooth(x, z, w, h, m=None, rot=0, off=.05): box(on(x, z, off), (w, .10, h), m or white(), (0, R(rot), 0), min(w, h) * .28)
def cheeks(x, z, r=.17, h="#ff8fa6"):
    for q in (-1, 1): puff(ell(q * x, z, r, r * .8), .035, mat(h, .6, coat=0, sss=.2))
def scarf(h, h2=None, z=-.88, r=.21, tail=1, R0=.66):
    m = felt(h); torus((0, 0, z), R0, r, m, (R(5), 0, 0))
    if h2:
        for i in range(9): a = R(i * 40 + 10); torus((R0 * math.cos(a), R0 * math.sin(a), z + .06 * math.sin(a)), r * 1.0, .05, felt(h2), (R(90), 0, a))
    if tail:
        for q, L in ((0, .42), (.24, .30)): box((tail * (.32 + q), -.80, z - .18 - L / 4), (.26, .14, L), felt(h2) if h2 and q else m, (0, R(-14 * tail), 0), .06)
def run(P, r, m):
    """A thick melting run: wide at the top, a slim neck, a heavy round end."""
    L = sum((V(b) - V(a)).length for a, b in zip(P, P[1:])); e = min(.45, 1.25 * r / L); u = .6 * e
    sweep(P, lambda t: r * (1.25 - 1.0 * t + .95 * t * t) * (1 if t > u else math.sqrt(max(.001, 1 - (1 - t / u) ** 2))) * (1 if t < 1 - e else math.sqrt(max(.001, 1 - ((t - 1 + e) / e) ** 2))), m, n=90)
def drip(x, z0, z1, r, m, off=.03):
    run([on(x, z0 + (z1 - z0) * i / 4, off) for i in range(5)], r, m)
def twig(a, b, s=1., fingers=((-38, .32), (0, .36), (38, .30)), r=.065, bow=(.0, -.03, .07)):
    m = mat("#6b3f22", .6, coat=.1); a, b = V(a), V(b); mid = (a + b) / 2 + V(bow); sweep([a, mid, b], lambda t: r * (1.15 - .3 * t), m); d = (b - mid).normalized()
    for g, L in fingers: e = b + (Matrix.Rotation(R(g), 3, "Y") @ d) * L * s; sweep([b - d * .04, (b + e) / 2 + V((0, 0, .02)), e], r * .72, m)
def drop(at, r, m=None, rot=(0, 0, 0)): sph(at, (r, r, r * 1.5), m or mat("#4fb8ff", .06, coat=1, sss=.2, glow=.15), rot, fn=lambda p: V((p.x * (1 - max(0, p.z) ** 1.4 * .92), p.y * (1 - max(0, p.z) ** 1.4 * .92), p.z)))
def heart(at, s, m, rot=(0, 0, 0), d=.45):
    p = [(16 * math.sin(t) ** 3 / 16, (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 16) for t in [2 * pi * i / 64 for i in range(64)]]; M = rot3(rot); T = [i / 9 for i in range(10)]
    ring = lambda q, sg: [V(at) + M @ V((x * s * (1 - q), sg * s * d * math.sqrt(1 - (1 - q) ** 2), (z + .1) * s * (1 - q) - .1 * s)) for x, z in p]
    return new(*rings([ring(.98 * (1 - t) ** 1.6, -1) for t in T] + [ring(.98 * t ** 1.6, 1) for t in T[1:]]), m)

# ---------------------------------------------------------------- A) avatars; each returns (pitch, roll, yaw) in degrees
@job
def kuh():
    head((1, .92, .98)); blk = mat("#3a2620", .45, coat=.3); pink = mat("#ff9fb0", .35, coat=.6, sss=.2)
    puff(ell(-.42, .34, .44, .46, 20, wob=.07), .035, blk, .012); puff(ell(.62, .72, .26, .2, -30, wob=.08), .035, blk, .012); puff(ell(.86, -.22, .13, .26, 0, wob=.08), .035, blk, .012)
    for q in (-1, 1):
        sweep([(q * .50, 0, .74), (q * .74, -.02, .98), (q * .70, -.04, 1.32)], lambda t: .17 * (1 - t) ** .6 + .02, mat("#f3dfb4", .3))
        sph((q * 1.16, -.05, .40), (.40, .13, .21), blk if q < 0 else snow(), (0, R(q * 22), 0)); sph((q * 1.17, -.15, .39), (.28, .07, .13), pink, (0, R(q * 22), 0))
    eye(-.36, .30, .31, (.55, -.25), .52); eye(.33, .26, .24, (-.55, -.05), .5)
    surf(sph((0, -.62, -.42), (.66, .46, .36), pink))
    for q in (-1, 1): puff(ell(q * .36, -.27, .09, .07, q * 30), .01, mat("#a13d57", .5), .01)
    carrot(.0, .02, (.35, -1, .1), .62, .15); line([(-.38, -.52), (-.12, -.62), (.16, -.60), (.42, -.46)], .035, mat("#8d2f49", .5), -.005)
    c = V((.80, -1.22, -.40)); sweep([on(.36, -.50, 0), (.6, -1.2, -.52), c], .035, mat("#4d9b3c", .5))
    for i in range(7): a = 2 * pi * i / 7; sph(c + V((.16 * math.cos(a), -.02, .16 * math.sin(a))), (.13, .05, .062), mat("#ffffff", .6, coat=0, glow=.2), (0, -a, 0))
    sph(c + V((0, -.06, 0)), .075, mat("#ffc61a", .5))
    torus((0, 0, -.86), .60, .12, mat("#d8262c", .5)); lathe([(.0, .34), (.12, .33), (.18, .22), (.21, .05), (.29, -.08), (.27, -.10), (.0, -.09)], mat("#ffc12e", .18, .85), (0, -.78, -1.10)); sph((0, -.78, -1.22), .085, mat("#8a5a14", .3, .8))
    return 0, -5, 6
@job
def fondue():
    head((1, .92, .88)); red = mat("#e3262b", .16, coat=1); ch = mat("#ffb300", .2, coat=.8, glow=.12)
    lathe([(0, -.14), (.45, -.12), (.74, .02), (.86, .28), (.84, .52), (.90, .60)], red, (0, 0, .66), (0, R(-6), 0)); sph((.06, 0, 1.22), (.86, .82, .15), ch, (0, R(-6), 0)); torus((-.055, 0, 1.24), .86, .085, ch, (0, R(-6), 0))
    sweep([(.72, -.1, 1.02), (1.1, -.12, 1.03), (1.50, -.12, 1.16)], .115, red); torus((-.0, 0, .92), .865, .03, white(), (0, R(-6), 0))
    for x, z, r in ((-.62, .46, .12), (-.34, -.02, .16), (.02, .62, .13), (.36, .20, .13), (.64, .62, .12)):
        P = [V((x * 1.04, -.86 * math.sqrt(max(0, 1 - x * x)) - .02, 1.25 - .1 * x)), V((x * 1.04, -.92 * math.sqrt(max(0, 1 - x * x)) - .02, 1.0))]
        zz = [.72, (.72 + z) / 2, z]; P += [on(x, min(q, .70), .06) for q in zz] if z < .6 else [on(x, z, .10)]
        run(P, r * 1.05, ch)
    eye(-.38, .16, .27, (.1, .6), .5, lid=(.15, 14), lidm=ch); eye(.34, .10, .33, (-.15, .62), .48)
    carrot(.0, -.12, (.6, -1, -.12), .7, .16); mouth(grin(.05, -.34, .46, .06, .42, 6)); tongue(.30, -.48, .17, .27, -52, .16)
    sweep([(-.25, -.1, 1.2), (-.62, -.12, 1.9)], .04, mat("#d5dbe6", .2, 1.)); sweep([(-.50, -.11, 1.68), (-.70, -.12, 2.05)], .085, mat("#2f8f4f", .3))
    box((.28, -.42, 1.42), (.36, .34, .32), mat("#d08a3e", .7, coat=0), (R(12), R(22), R(25)), .07); return 0, 4, -5
@job
def raclette():
    head((1.02, .94, .92)); ch = mat("#ffc412", .2, coat=.8, glow=.12); rind = mat("#d9782a", .5, coat=.2)
    cap((0, 0, .02), (1.07, 1.0, .97), (.05, .0, 1), 62, ch, .13)
    n = 40; half = [(1.22 * math.cos(pi * i / n), 1.02 * math.sin(pi * i / n)) for i in range(n + 1)]; extrude(half, .74, ch, (-.02, -.02, .60), (0, R(-9), 0), .10)
    loop([V((-.02, -.02, .60)) + rot3((0, R(-9), 0)) @ V((1.20 * math.cos(pi * i / 24), 0, 1.0 * math.sin(pi * i / 24))) for i in range(25)], .05, rind, False)
    extrude([(x * 1.06, z * 1.07) for x, z in half] + [(x * .95, z * .93) for x, z in half[::-1]], .82, rind, (-.02, -.02, .60), (0, R(-9), 0), .05)
    for x, z, r in ((-.78, .05, .11), (-.50, .30, .12), (-.10, .24, .13), (.22, .42, .10), (.55, .12, .13), (.84, -.12, .10)): drip(x, .62 if abs(x) < .7 else .42, z, r * 1.25, ch, .05)
    for q in (-1, 1): line([(q * .40 - .22, .00), (q * .40, .17), (q * .40 + .22, .00)], .055, coal(), .04)
    cheeks(.66, -.24, .19); carrot(.02, -.10, (-.5, -1, -.1), .62, .16)
    mouth(grin(0, -.30, .40, .08, .42)); tongue(.05, -.60, .22, .12); drip(.33, -.42, -.80, .06, mat("#8fd8ff", .06, coat=1), .03); return -3, -7, 5
@job
def steinbock():
    head((.95, .9, 1.0)); h = mat("#8a5a34", .5, coat=.3)
    for q in (-1, 1):
        sweep([(q * .30, .0, .80), (q * .52, -.05, 1.45), (q * 1.05, -.08, 1.86), (q * 1.62, -.10, 1.62), (q * 1.72, -.12, 1.15)], lambda t: (.27 * (1 - t) ** .55 + .02) * (1 + .13 * (abs(math.sin(t * 30)) ** .5 - .5) * (t < .9)), h, n=170)
        sph((q * 1.02, .05, .28), (.30, .10, .15), mat("#b98a5c", .7, coat=0), (0, R(q * 24), 0))
    blk = mat("#0d0e14", .04, coat=1); g = [(-.44, .19), (.40, .21), (.42, .02), (.28, -.22), (-.18, -.24), (-.38, -.06)]
    for q in (-1, 1):
        extrude([(q * x, z) for x, z in g], .12, blk, (q * .45, -.93, .16), (0, R(-4), R(q * 14)), .08); extrude([(-.05, -.14), (.03, -.14), (.13, .14), (.05, .14)], .02, mat("#8fd4ff", .2, glow=.8), (q * .45 - .12, -1.01, .18), (0, 0, R(q * 14)), .005)
    sweep([(-.2, -.97, .30), (.2, -.97, .30)], .055, blk); brow(-.45, .60, .26, 16, .08, h); brow(.45, .52, .24, 4, .08, h)
    carrot(0, -.14, (-.75, -1, -.25), .75, .17); line([(-.36, -.52), (-.05, -.58), (.26, -.48), (.44, -.30)], .05, coal(), .02)
    for x, L in ((-.13, .42), (0, .62), (.13, .44)): sweep([on(x, -.80, .02), (x * 1.3, -.72, -.80 - L * .6), (x * 1.0 + .10, -.66, -.80 - L)], lambda t: .15 * (1 - t) ** .6 + .01, mat("#6e4526", .7, coat=0))
    return 0, 5, 7
@job
def schoggi():
    m = mat("#6b3318", .16, coat=1, sss=.05); o = head((1, .92, 1.0), m); o.data.materials.append(mat("#b0683a", .7, coat=0, sss=.1))
    for i, (c, r) in enumerate((((.40, -.35, 1.02), .33), ((.80, -.35, .80), .34), ((.98, -.35, .42), .28), ((.80, .3, .85), .52))):
        k = sph(c, (r, 1.0, r), m); b = o.modifiers.new("b", "BOOLEAN"); b.object = k; b.solver = "EXACT"; k.hide_render = True
        bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier="b"); bpy.data.objects.remove(k)
    for p in o.data.polygons: q = p.center; p.material_index = 1 if q.x ** 2 + (q.y / .92) ** 2 + q.z ** 2 < .985 else 0; p.use_smooth = True
    SURF.clear(); surf(o)
    eye(-.40, .34, .36, (.62, .52), .34); eye(.26, .28, .28, (.62, .60), .36); brow(-.50, .82, .24, 24, .08, mat("#2c1208", .4)); brow(.10, .68, .16, -14, .07, mat("#2c1208", .4))
    carrot(-.06, .0, (-.7, -1, .1), .66, .16); mouth(ell(.06, -.36, .27, .25), .065, m=mat("#3a0a16", .5), lipm=mat("#a85f35", .25, coat=1)); tongue(.06, -.47, .17, .11, 0, .06)
    for a, b, c in ((1.14, .78, 30), (.86, 1.10, 10), (1.24, .46, 50)): box((a, -.3, b), (.17, .14, .13), mat("#8a4a26", .4), (R(20), R(c), R(30)), .03)
    foil = mat("#c9d4e6", .2, .9); lathe([(.60, -1.0), (.80, -.86), (.98, -.60), (1.14, -.42)], foil, (0, 0, -.24), fn=lambda a, z: 1 + (.03 + .05 * (z > -.7)) * math.sin(11 * a) + .02 * math.sin(23 * a), n=200); lathe([(0, -1.14), (.62, -1.12), (.84, -.92), (.90, -.82)], mat("#d6232e", .2, .4), (0, 0, -.22), fn=lambda a, z: 1 + .025 * math.sin(11 * a), n=200)
    return 0, -6, 0
@job
def gipfeli():
    head((.96, .9, .98)); g = mat("#e39a3b", .28, coat=.8); d = mat("#b5651d", .3, coat=.7)
    P = [(-1.45, -.98, .16), (-1.06, -1.05, -.34), (-.5, -1.14, -.50), (0, -1.18, -.40), (.5, -1.14, -.50), (1.06, -1.05, -.34), (1.45, -.98, .16)]
    sweep(P, lambda t: (.36 * math.sin(pi * min(max(t, .01), .99)) ** .62 + .02) * (.86 + .20 * abs(math.sin(t * pi * 4.5 + pi * .25)) ** .6), g, n=200, k=40)
    Q = spline(P, 201)
    for i in (33, 78, 122, 167):
        t = i / 200; r = (.36 * math.sin(pi * t) ** .62 + .02) * .87; T = (Q[i + 1] - Q[i - 1]).normalized(); N = V((-T.z, 0, T.x)); loop([Q[i] + N * r * math.cos(a) + V((0, -r * math.sin(a), 0)) for a in [pi * k / 10 for k in range(11)]], .036, d, False)
    eye(-.34, .34, .25, (.4, -.45), .5, lid=(.25, -14)); eye(.36, .42, .34, (-.15, -.55), .45); brow(-.36, .66, .25, -10, .085, mat("#8a4a1c", .6)); brow(.42, .92, .25, 14, .085, mat("#8a4a1c", .6), .12)
    carrot(.0, .10, (.55, -1, .15), .75, .17); mouth(ell(.02, -.80, .15, .08), .045)
    scarf("#18a8a0", "#fff3d6", -.98, .19, 0); return 0, 6, -5
@job
def samichlaus():
    head((.92, .88, .95)); red = felt("#dd1f2a"); fur = mat("#fff8ea", .9, coat=0, sss=.3); rnd = random.Random(3)
    sweep([(0, .05, .35), (.02, .0, .95), (.30, -.05, 1.52), (.88, -.12, 1.62), (1.22, -.2, 1.12)], lambda t: .92 * (1 - t) ** .75 * (1 + .03 * math.sin(t * 24)) + .06, red, n=90, k=48); sph((1.24, -.24, .98), .24, fur)
    for i in range(20): a = 2 * pi * i / 20; sph((.90 * math.cos(a), .86 * math.sin(a), .50 + .05 * math.cos(a)), .21, fur)
    for i in range(46):
        t = rnd.random(); a = rnd.uniform(-1, 1); w = 1.02 * (1 - t ** 1.8) + .16; sph((a * w, -.62 - .34 * math.sqrt(1 - a * a) + .1 * t, -.18 - 1.25 * t - .10 * (1 - abs(a)) ), .25 * rnd.uniform(.8, 1.1), fur, n=32)
    for a in (-.98, .98): sph((a, -.4, .02), .22, fur); sph((a * 1.04, -.45, -.28), .26, fur)
    for q in (-1, 1): sweep([(q * .04, -1.18, -.22), (q * .40, -1.22, -.20), (q * .74, -1.12, -.36), (q * .92, -1.05, -.16)], lambda t: .19 * math.sin(pi * (t * .8 + .2)) ** .7 + .01, mat("#ffffff", .7, coat=0, sss=.2)); brow(q * .36, .50 if q > 0 else .40, .24, q * 16, .10, fur, .08, .10)
    eye(-.32, .14, .23, (.3, .1), .6, low=(.35, 0)); eye(.33, .17, .29, (-.2, .1), .55, low=(.4, 0)); puff(ell(-.58, -.10, .17, .14), .06, mat("#ff7f8f", .6, coat=0)); puff(ell(.58, -.08, .17, .14), .06, mat("#ff7f8f", .6, coat=0))
    carrot(0, -.04, (-.4, -1, -.05), .8, .18); sweep([(-.17, -1.22, -.50), (0, -1.25, -.56), (.17, -1.22, -.50)], .07, mat("#7a1526", .4)); return 0, -4, 0
@job
def wichtel():
    head((1.02, .92, .88)); gr = felt("#2fa84a")
    sweep([(0, .02, .05), (0, .0, .55), (-.05, .0, 1.15), (.10, .0, 1.62), (-.22, -.05, 1.98), (-.62, -.1, 1.90)], lambda t: 1.10 * (1 - t) ** .95 * (1 + .025 * math.sin(t * 30)) + .05, gr, n=110, k=60); torus((0, 0, .10), .98, .155, felt("#1d7a35"), (R(6), 0, 0), (1.04, 1, 1)); sph((-.72, -.14, 1.84), .18, mat("#ffcf33", .2, .8))
    for q in (-1, 1): sweep([(q * .85, -.05, -.10), (q * 1.22, -.08, .02), (q * 1.62, -.05, .34)], lambda t: .20 * (1 - t ** 1.6) ** .7 + .01, snow("#dbe7fd"), flat=.45); sweep([(q * .98, -.14, -.06), (q * 1.22, -.17, .03), (q * 1.44, -.12, .19)], lambda t: .10 * (1 - t ** 2) ** .7 + .01, mat("#ff9fb0", .5), flat=.4)
    sph((.0, -1.10, -.06), (.30, .30, .27), mat(ORANGE, .3, coat=.8)); g = grin(.0, -.32, .74, .16, .56, 4); mouth(g, .05)
    for i in range(-3, 4):
        if i == 2: continue
        x = i * .175; tooth(x, -.50 + .30 * (x / .74) ** 2 + x * .07, .165, .19 if i else .24, rot=-i * 5)
    tongue(.02, -.76, .26, .09, 4, .05); cheeks(.80, -.22, .13); return 0, 6, -4
@job
def skifahrer():
    head((.98, .9, .95)); org = mat("#ff5a1f", .14, coat=1)
    cap((0, .02, .06), (1.10, 1.04, 1.06), (0, .28, 1), 76, org, .06, mat("#22242c", .5)); 
    for x in (-.30, 0, .30): sweep([(x, -.80 + abs(x) * .3, .72), (x * 1.05, -.45, 1.02), (x, 0, 1.13)], .055, white())
    for q in (-1, 1): sph((q * 1.04, .0, -.10), (.13, .30, .36), mat("#22242c", .6))
    torus((0, 0, .22), 1.02, .10, mat("#22242c", .7, coat=0), (0, 0, 0), (1.03, .95, 1.4))
    G = [(-.80, .24), (-.62, .42), (.62, .42), (.80, .24), (.76, -.02), (.52, -.16), (.16, -.12), (0, .0), (-.16, -.12), (-.52, -.16), (-.76, -.02)]; pu = lambda s, h, m, off: puff([(p.x * s, .13 + (p.y - .13) * s) for p in [V((a.x, a.y, 0)) for a in spline([(x, z, 0) for x, z in G + [G[0]]], 56)[:-1]]], h, m, off, (0, .14), 4)
    pu(1.12, .14, mat("#22242c", .4), .10); pu(.95, .12, mat("#2bb7ff", .05, .55), .20)
    sweep([on(-.55, .10, .335), on(-.36, .33, .335)], .04, mat("#ffffff", .3, glow=1)); sweep([on(-.33, .10, .335), on(-.22, .23, .335)], .028, mat("#ffffff", .3, glow=1))
    carrot(0, -.25, (.55, -1, .0), .78, .17, m=mat("#ff5b3a", .4)); 
    for x, L, r in ((-.09, .62, .085), (.10, .36, .07)): sweep([(x, -1.05, -.26), (x, -1.12, -.26 - L * .5), (x + .02, -1.08, -.26 - L)], lambda t: r * (1 - t ** 1.3) ** .7 * (1 + .08 * math.sin(t * 20)) + .008, ice("#7be8e0"))
    mouth([(x, z - .05) for x, z in ell(0, -.55, .44, .16)], .05)
    for i in range(-3, 4):
        for s in (-1, 1): tooth(i * .115 + (.02 if s > 0 else 0), -.60 + s * .065, .105, .11, rot=i * 3 * s)
    scarf("#ffd23c", None, -.92, .17, 1); return 0, 5, 9
@job
def bergfuehrer():
    head((.98, .9, .95)); f = felt("#6f7a4a"); r = (R(-4), R(9), 0); gi = mat("#8a4218", .7, coat=.1)
    lathe([(0, .74), (.22, .68), (.42, .78), (.60, .66), (.70, .2), (.78, .04), (1.10, -.05), (1.34, .08), (1.35, .13), (1.10, .02), (.76, .12)], f, (0, 0, .58), r); lathe([(.735, .08), (.79, .14), (.765, .24), (.71, .26)], felt("#c22b2b"), (0, 0, .58), r)
    sweep([(.62, -.55, .72), (.92, -.52, 1.2), (.98, -.45, 1.75), (.66, -.40, 2.12)], lambda t: .19 * math.sin(pi * min(.98, t * .9 + .06)) ** .8 + .01, mat("#ffffff", .6, coat=0), flat=.3, n=80); sweep([(.62, -.62, .70), (.92, -.60, 1.2), (.97, -.52, 1.7)], .025, mat("#c22b2b", .5)); sph((.66, -.72, .74), .11, mat("#ffc12e", .2, .9))
    eye(-.36, .14, .26, (.2, .1), .5, lid=(.5, -12)); line([(.16, .17), (.38, .11), (.58, .20)], .055, coal(), .04); line([(.52, .02), (.66, -.02)], .03, mat("#9fb4da", .5)); brow(-.38, .46, .27, 14, .11, gi, .1, .08); brow(.36, .34, .27, 14, .11, gi, .05, .10)
    for q in (-1, 1): sweep([(q * .02, -1.02, -.28), (q * .42, -1.10, -.34), (q * .86, -.98, -.60), (q * 1.22, -.85, -.42), (q * 1.24, -.82, -.16)], lambda t: .27 * (1 - t) ** .5 * (1 + .05 * math.sin(t * 40)) + .02, gi, n=100)
    carrot(0, -.06, (-.55, -1, .12), .85, .19); cheeks(.68, -.12, .14); mouth(grin(.04, -.62, .24, .03, .20), .04); tooth(.02, -.67, .13, .09)
    for i, z in enumerate((-.92, -1.06)): torus((0, 0, z), .68 + .04 * i, .10, mat("#1f9be0", .6)); 
    return 0, 4, -6
@job
def grosi():
    head((1, .9, .92)); h = mat("#b9a3d8", .55, coat=.2); p = lambda r: (r, r)
    cap((0, .06, .04), (1.10, 1.02, 1.0), (0, .55, 1), 80, h)
    for i in range(9): a = R(18 + i * 18); sph((1.0 * math.cos(a), -.42 - .22 * math.sin(a), .10 + .72 * math.sin(a)), .20, h)
    sph((.05, .05, 1.24), (.50, .46, .42), h); 
    for i in range(3): torus((.05, .05, 1.06 + i * .16), .44 - .05 * abs(i - 1), .06, mat("#a68cca", .55), (R(12), R(8), 0))
    for q, c in ((-1, "#ff4f8b"), (1, "#2cc5b5")): sweep([(q * -.62, -.36, .92), (q * .72, -.30, 1.70)], .042, mat(c, .3)); sph((q * .75, -.30, 1.73), .115, mat(c, .3))
    eye(-.38, .20, .30, (.25, -.55), .45, lid=(.55, -8), lidm=snow("#d8c8f0")); eye(.36, .22, .34, (-.2, -.55), .45, lid=(.6, 10), lidm=snow("#d8c8f0")); brow(-.40, .58, .20, -8, .055, h); brow(.42, .66, .20, 12, .055, h)
    carrot(0, -.06, (.1, -1, -.25), .62, .19); g = mat("#ffb52b", .15, 1.)
    for q in (-1, 1): torus((q * .23, -1.36, -.14), .17, .035, g, (R(90), 0, 0)); sph((q * .23, -1.36, -.14), (.16, .02, .16), mat("#dff4ff", .05, coat=1)); sweep([(q * .40, -1.36, -.12), (q * .8, -.85, .06)], .025, g)
    sweep([(-.07, -1.38, -.12), (0, -1.40, -.09), (.07, -1.38, -.12)], .03, g)
    for q in (-1, 1): sph(on(q * .085, -.51, .02), (.13, .08, .09), mat("#e0245a", .2, coat=1), (0, R(q * 24), 0)); sph(on(q * .05, -.60, .02), (.12, .08, .07), mat("#e0245a", .2, coat=1), (0, R(q * -14), 0)); [line([(q * .30, -.44 - k * .1), (q * .40, -.42 - k * .13)], .02, mat("#9fb4da", .5)) for k in (0, 1)]
    cheeks(.66, -.26, .19); scarf("#ff5f9a", "#ffd9e6", -.90, .22, 0); return 4, -5, 0
@job
def koch():
    head((.96, .9, .92)); w = mat("#ffffff", .6, coat=.1, sss=.2)
    lathe([(.76, -.06), (.80, .0), (.80, .48), (.74, .52), (0, .52)], w, (0, 0, .52), (0, R(7), 0)); M = rot3((0, R(7), 0)); sph(V((0, 0, .52)) + M @ V((0, 0, .85)), (.88, .8, .42), w)
    for i in range(9): a = 2 * pi * i / 9 + .3; sph(V((0, 0, .52)) + M @ V((.70 * math.cos(a), .60 * math.sin(a), .86 + .05 * (i % 2))), .40, w)
    for i in range(3): sph(V((0, 0, .52)) + M @ V((.34 * (i - 1), -.1, 1.16)), .32, w)
    torus((0.03, 0, .58), .80, .05, mat("#2f7df0", .5), (0, R(7), 0))
    eye(-.29, .16, .29, (.95, -.62), .36); eye(.29, .20, .35, (-.80, -.62), .34); brow(-.40, .44, .17, 26, .07); brow(.46, .50, .15, -28, .07)
    a = on(0, -.12, -.1); d = V((.42, -1, -.12)).normalized(); carrot(0, -.12, d, .50, .29, bite=1); e = a + d * .50; o_ = mat(ORANGE, .4, coat=.4)
    cap(e - d * .02, (.205, .205, .205), d, 88, mat("#ffc27a", .6, coat=0)).data.transform(Matrix.Translation(e) @ Matrix.Scale(.12, 4, d) @ Matrix.Translation(-e))
    cap(e, (.10, .10, .10), d, 88, mat("#ff8f2e", .6, coat=0)).data.transform(Matrix.Translation(e) @ Matrix.Scale(.40, 4, d) @ Matrix.Translation(-e))
    for x, y, z, k in ((.62, -1.5, -.42, .06), (.78, -1.4, -.20, .045), (.50, -1.5, -.66, .04)): sph((x, y, z), k, o_)
    for q in (-1, 1): sweep([(q * .03, -.98, -.36), (q * .28, -.98, -.42), (q * .52, -.86, -.32), (q * .54, -.84, -.12), (q * .42, -.90, -.10)], lambda t: .085 * (1 - t) ** .5 + .02, coal())
    P = [(.36 * math.cos(t), -.64 + .13 * math.sin(t) + .05 * math.cos(3 * t)) for t in [2 * pi * i / 40 for i in range(40)]]; mouth(P, .045); [tooth(x, -.57, .12, .09) for x in (-.13, 0, .13)]
    torus((0, 0, -.88), .62, .16, felt("#1fae5b"), (R(5), 0, 0)); [sph((q * .22, -.84, -1.0), (.24, .10, .13), felt("#1fae5b"), (0, R(q * 28), 0)) for q in (-1, 1)]; sph((0, -.90, -.94), .10, felt("#178a47"))
    drop((.98, -.35, .42), .11, rot=(0, R(-20), 0)); return 0, 3, 0
@job
def punk():
    head((1, .92, .93))
    for i, (a, L, c) in enumerate(((-52, .55, "#ff2fa0"), (-32, .85, "#ff2fa0"), (-12, 1.08, "#d02bff"), (8, 1.18, "#ff2fa0"), (28, 1.05, "#d02bff"), (48, .80, "#ff2fa0"), (66, .5, "#d02bff"))):
        d = V((math.sin(R(a)), 0, math.cos(R(a)))); b = V((d.x * .84, -.12, d.z * .80)); sweep([b, b + d * L * .5, b + d * L + V((.10, 0, 0))], lambda t: .21 * (1 - t) ** .75 * (1 + .07 * math.sin(t * 22)) + .012, ice(c))
    for q in (-1, 1): puff(ell(q * .70, .42, .2, .24, q * 30), .02, snow("#c9d6f2"))
    eye(-.38, .22, .36, (-.2, .15), .28, iris="#5fe04a"); squeeze(.42, .20, .24, 1); brow(-.40, .64, .28, -20, .09); brow(.44, .50, .26, 24, .09)
    carrot(0, -.06, (.65, -1, .18), .72, .18); torus((.10, -1.12, -.22), .11, .03, mat("#ffc12e", .15, 1.), (R(90), 0, 0)); mouth(grin(-.02, -.30, .56, .04, .44, -5))
    [tooth(x, -.385 - x * .06, .15, .12) for x in (-.33, -.17, .33)]
    sweep([on(.02, -.52, .02), (.04, -1.12, -.66), (.10, -1.14, -.98), (.14, -1.04, -1.22)], lambda t: .235 * (1 if t < .75 else math.sqrt(max(.003, 1 - ((t - .75) / .25) ** 2))), mat("#ff4f74", .22, coat=1, sss=.2), flat=.42); sweep([(.04, -1.10, -.58), (.05, -1.225, -.72), (.09, -1.24, -.96)], .018, mat("#c22a50", .4))
    torus((0, 0, -.88), .62, .14, mat("#1b1c24", .3)); 
    for i in range(11): a = R(200 + i * 14); d = V((math.cos(a), math.sin(a), 0)); b = V((0, 0, -.90)) + d * .73; sweep([b, b + d * .24], lambda t: .075 * (1 - t) + .005, mat("#dfe6f2", .15, 1.), n=12)
    sph((-1.0, -.1, -.12), .07, mat("#ffc12e", .15, 1.)); return 0, -8, 6
@job
def pirat():
    head((1, .92, .95)); b = felt("#7a35d0"); cap((0, .02, .03), (1.07, 1.0, 1.0), (-.10, .32, 1), 70, b, .075); 
    for x, z in ((-.62, .56), (-.22, .56), (.18, .60), (.55, .52), (-.42, .82), (.02, .86), (.42, .80)): sph((x, -.98 * math.sqrt(max(0, 1 - (x / 1.06) ** 2 - ((z - .03) / .99) ** 2)), z), (.085, .05, .085), mat("#ffffff", .7, coat=0), (R(-50 * z), 0, R(x * 55)))
    sph((1.06, .0, .36), .17, b); sweep([(1.08, .0, .36), (1.42, -.02, .44), (1.68, 0, .20)], lambda t: .06 + .13 * t, b, flat=.4); sweep([(1.06, .0, .32), (1.30, -.04, .10), (1.42, 0, -.22)], lambda t: .06 + .12 * t, b, flat=.4)
    blk = mat("#15151b", .4); puff([(x, z) for x, z in ell(.36, .12, .33, .30)], .10, blk, .03); line([(-.86, .18), (-.4, .42), (.1, .32), (.36, .22)], .04, blk, .04); line([(.5, .2), (.80, .30), (.93, .28)], .04, blk, .04)
    eye(-.38, .10, .32, (.35, .0), .42, lid=(.55, 16)); brow(-.40, .46, .27, -16, .09); carrot(-.02, -.12, (-.7, -1, .22), .72, .18)
    mouth(grin(.04, -.32, .58, .10, .50, 6)); c = coal(); [tooth(x, -.44 + .22 * x * x + x * .1, .15, .16, m, rot) for x, m, rot in ((-.34, c, -8), (-.17, c, 4), (.03, mat("#ffc12e", .12, 1.), -3), (.36, c, 9))]; [tooth(x, -.68 + .2 * x * x + x * .1, .14, .13, c, r) for x, r in ((-.12, 5), (.16, -8))]
    rnd = random.Random(5); [sph(on(x, z), .022, c, n=12) for x, z in ((-.62, -.42), (-.52, -.58), (-.36, -.74), (.70, -.38), (.60, -.56), (.44, -.72), (-.72, -.28), (-.12, -.88), (.16, -.88))]
    torus((-1.02, -.1, -.26), .17, .04, mat("#ffc12e", .12, 1.), (R(90), 0, R(20))); return 0, -6, 7
@job
def taucher():
    head((1, .92, .95), snow("#cfe4ff")); [surf(sph((q * .62, -.42, -.36), (.52, .50, .44), snow("#cfe4ff"))) for q in (-1, 1)]; cheeks(.72, -.40, .22, "#ff9db8"); bl = mat("#1479ff", .15, coat=1)
    G = [(-.74, .30), (-.60, .54), (.60, .54), (.74, .30), (.66, .02), (.36, -.06), (.16, .10), (0, .16), (-.16, .10), (-.36, -.06), (-.66, .02)]; o = [(a.x, a.y) for a in spline([(x, z, 0) for x, z in G + [G[0]]], 57)[:-1]]
    puff([(x * 1.16, .27 + (z - .27) * 1.2) for x, z in o], .16, bl, .06, (0, .27), 5); puff(o, .05, mat("#c4f3ff", .05, coat=1), .20, (0, .27), 5)
    for q, r, l in ((-1, .22, (.6, -.3)), (1, .27, (-.6, -.3))):
        cc = on(q * .36, .26, .23); cap(cc + V((0, .12, 0)), (r, .2, r), (0, -1, 0), 90, white()); sph(cc + V((l[0] * r * .8, -.08, l[1] * r * .8)), (r * .5, .05, r * .5), coal()); sph(cc + V((l[0] * r * .8 - .04, -.13, l[1] * r * .8 + .05)), .035, mat("#ffffff", .3, glow=1))
    torus((0, 0, .30), 1.0, .075, mat("#0d4fb0", .5), (0, 0, 0), (1.0, .94, 1.6)); 
    carrot(0, -.06, (.1, -1, .25), .6, .15); org = mat("#ff8a14", .2, coat=1)
    torus(on(0, -.48, .02), .11, .065, mat("#ff6f8a", .3), (R(90), 0, 0))
    sweep([(.02, -1.08, -.48), (.55, -1.18, -.62), (1.10, -.80, -.38), (1.26, -.45, .30), (1.24, -.35, 1.05), (1.20, -.35, 1.46)], .115, org, n=90); torus((1.21, -.35, 1.38), .10, .075, mat("#e0202e", .3)); torus((1.25, -.40, .72), .10, .06, white())
    for x, z, r in ((-.92, .98, .13), (-1.16, .66, .09), (-.72, 1.24, .08), (1.12, 1.74, .10)): sph((x, -.3, z), r, mat("#8fdcff", .05, coat=1, glow=.2))
    return 0, -4, 5
@job
def geschmolzen():
    def f(p): t = (1 - p.z) / 2; w = .78 + .10 * math.sin(p.z * 4) + 1.0 * max(0, t - .62) ** 1.3 * 2.2; return V((p.x * w + .10 * math.sin(p.z * 2.5), p.y * w, p.z if p.z > -.72 else -.72 + (p.z + .72) * .35))
    ic = snow("#aee6f5"); head((1.05, .9, 1.12), ic, f); wa = mat("#4cc7ee", .05, coat=1, glow=.1)
    sph((0, -.05, -.88), (1.62, 1.0, .16), wa); [sph((x, y, -.90), (r, r * .8, .13), wa) for x, y, r in ((-1.35, -.5, .42), (1.40, -.45, .36), (.5, -.95, .4))]
    for x, a, b, r in ((-.60, .20, -.30, .12), (-.44, .0, -.56, .10), (.14, .62, .34, .10), (.62, -.40, -.68, .12), (.40, .70, .42, .09)): drip(x, a, b, r, ic, .03)
    eye(-.34, .42, .30, (.1, -.6), .42, lid=(.15, 18), lidm=ic); eye(.46, -.12, .36, (-.1, .55), .40, lid=(.45, -24), lidm=ic); brow(-.40, .80, .24, 28, .085); brow(.52, .38, .22, -34, .085)
    a = on(.02, .16, -.08); sweep([a, a + V((.02, -.35, .02)), a + V((.06, -.52, -.22)), a + V((.02, -.55, -.62))], lambda t: .18 * (1 - t ** 1.5) ** .75 + .012, mat(ORANGE, .4))
    mouth([(x, z) for x, z in [(-.52 + .042 * i, -.50 + .07 * math.sin(i * .75) + .03) for i in range(21)] + [(.32 - .042 * i, -.64 + .07 * math.sin((20 - i) * .75)) for i in range(21)]], .04); drip(.18, -.60, -.80, .09, mat("#ff5f7e", .3, coat=.8), .06)
    bu = mat("#ff4f9a", .2, coat=1); lathe([(0, .52), (.36, .52), (.40, .48), (.50, .02), (.54, .0), (.50, -.02)], bu, (.30, -.05, .98), (0, R(26), 0)); sweep([(-.1, -.5, 1.16), (.38, -.78, .72), (.86, -.45, .66)], .03, mat("#d9e2f0", .2, 1.))
    return 0, 0, 0
@job
def verkehrt():
    head((1, .92, .95)); lime, or_ = felt("#a6d92b"), felt("#ff7a3c")
    cap((0, .03, -.20), (1.06, 1.0, 1.22), (.0, .1, -1), 70, lime); 
    for i in range(26): a = 2 * pi * i / 26; sph((.92 * math.cos(a), .88 * math.sin(a), -.56 - .05 * math.cos(a) - .12 * math.sin(a) * -1), (.14, .14, .19), or_, n=24)
    for i in range(14): a = i * 2.4; z = 1 - 2 * (i + .5) / 14; r = math.sqrt(1 - z * z); sph((.06 + .17 * r * math.cos(a), -.1 + .17 * r * math.sin(a), -1.52 + .17 * z), .13, or_, n=24)
    eye(-.40, -.10, .28, (.4, -.4), .42, low=(.45, 14)); eye(.38, -.04, .37, (-.45, .45), .36)
    P = [(-.42, .52), (-.24, .62), (-.06, .50), (.12, .62), (.30, .52), (.44, .64)]; line(P, .065, coal(), .02); tongue(.36, .73, .12, .17, -10, .12, .04)
    a = V((-.05, -.62, .80)); sweep([a, a + V((-.06, -.2, .42)), a + V((.12, -.25, .92))], lambda t: .25 * (1 - t ** 1.5) ** .75 * (1 + .05 * math.sin(t * 34)) + .01, mat(ORANGE, .4), n=80)
    cheeks(.76, .22, .14)
    m = mat("#ffd93b", .3, glow=.3); [box((x, -.2, z), (.10, .08, .22), m, (0, R(r), 0), .03) for x, z, r in ((1.12, .92, 40), (.86, 1.18, 20), (-1.12, .92, -40), (-.86, 1.18, -20))]
    return 0, 9, -6
@job
def eule():
    head((1.04, .92, .90)); b = felt("#2747b8"); y = mat("#ffd84a", .4, glow=.15)
    sweep([(0, .05, .30), (-.02, .0, .92), (.36, -.05, 1.42), (.98, -.15, 1.30), (1.34, -.3, .72), (1.40, -.35, .10)], lambda t: .98 * (1 - t) ** .8 * (1 + .02 * math.sin(t * 26)) + .06, b, n=100, k=52); sph((1.40, -.38, -.06), .22, y)
    torus((0, 0, .50), .90, .16, felt("#dfe8ff"), (R(-4), R(3), 0), (1.02, 1, 1))
    for x, yy, z in ((-.52, -.68, .86), (.02, -.80, .98), (.44, -.62, 1.16), (-.12, -.42, 1.34), (.86, -.55, 1.34)): sph((x, yy, z), (.09, .06, .09), y)
    v = snow("#b99be0"); [puff(ell(q * .42, -.22, .38, .22 if q < 0 else .19), .16, v, .0) for q in (-1, 1)]; None
    eye(-.42, .10, .37, (.1, -.35), .42, lid=(.02, -8), lidm=snow("#a9bdf0")); eye(.42, .12, .33, (-.05, -.5), .42, lid=(-.45, 8), lidm=snow("#a9bdf0")); 
    carrot(0, -.20, (-.35, -1, -.35), .62, .17); mouth(ell(.10, -.60, .27, .21, -8), .06); tongue(.10, -.70, .18, .09, 0, .05); [sph((-.72 - i * .24, -.75 + i * .1, -.62 - i * .12), .0 + .085 + .035 * i, mat("#a8e4ff", .05, coat=1, glow=.2)) for i in range(2)]
    scarf("#6f8cf5", None, -.88, .19, 0); return 5, 9, 0
@job
def koenigin():
    head((.94, .88, 1.0)); ic = ice("#8fe9ff"); r = R(-5)
    for i in range(12): a = 2 * pi * i / 12 + .26; f = i % 2; d = V((math.cos(a), math.sin(a) * .95, 0)); b = d * .70 + V((0, 0, .66)); h = (.95 if f else .55) * (1.0 if math.sin(a) > -.2 else 1.0); sweep([b, b + d * .12 + V((0, 0, h * .5)), b + d * .26 + V((0, 0, h))], lambda t: .185 * (1 - t) ** .8 + .012, ic, k=6); f and sph(b + d * .27 + V((0, 0, h + .02)), .085, mat("#ffffff", .1, glow=.4))
    torus((0, 0, .68), .73, .11, mat("#ffc93c", .15, .9), (0, 0, 0), (1, .96, 1.2)); [sph((.78 * math.sin(R(a)), -.80 * math.cos(R(a)), .68), (.10, .07, .11), mat(c, .05, coat=1, glow=.2), (0, 0, R(a))) for a, c in ((-44, "#ff3f8e"), (0, "#a02bff"), (44, "#ff3f8e"))]
    L = snow("#c48bea")
    for q, z, k in ((-1, .10, .08), (1, .16, .22)):
        c = eye(q * .38, z, .28, (.35, -.45), .48, iris="#3fa7ff", lid=(k, q * -10), lidm=L)
        for j in range(4): a = R(28 + j * 22); e = c + V((q * .30 * math.cos(a), -.12, .06 + .10 * k + .16 * math.sin(a))); sweep([e, e + V((q * .15 * math.cos(a) + q * .04, -.04, .10 * math.sin(a))), e + V((q * .28 * math.cos(a) + q * .04, -.05, .26 * math.sin(a) + .05))], lambda t: .038 * (1 - t) + .008, coal())
    brow(-.42, .50, .20, 6, .05, None, .12); brow(.44, .60, .20, -4, .05, None, .14)
    carrot(0, -.12, (.45, -1, .55), .58, .15); re = mat("#e3123f", .12, coat=1); [sph(on(q * .08 + .03, -.52, .02), (.13, .08, .075), re, (0, R(q * 26), 0)) for q in (-1, 1)]; sph(on(.03, -.61, .02), (.15, .08, .075), re); sph(on(.40, -.44, .0), .038, coal()); cheeks(.62, -.26, .15)
    fur = mat("#ffffff", .8, coat=0); [sph((.78 * math.cos(a), .70 * math.sin(a), -.95), (.24, .24, .22), fur) for a in [2 * pi * i / 14 for i in range(14)]]; [sph((.80 * math.cos(a), .74 * math.sin(a) - .16, -.95), (.045, .06, .08), coal()) for a in [R(200 + 28 * i) for i in range(6)]]; torus((0, 0, -1.17), .84, .17, felt("#b3178f")); return -6, -7, -10
@job
def kaminfeger():
    s = mat("#34353f", .75, coat=.1); head((1, .92, .93), s); h = mat("#23242d", .35, coat=.6); r = (R(-5), R(-10), 0); at = (-.06, 0, .60)
    lathe([(0, 1.10), (.60, 1.10), (.70, 1.06), (.66, .85), (.62, .5), (.66, .1), (.72, .03), (1.08, .0), (1.20, .08), (1.20, .13), (1.06, .06), (.68, .1)], h, at, r); lathe([(.67, .06), (.715, .10), (.69, .30), (.62, .32)], felt("#ff3b30"), at, r)
    eye(-.38, .14, .36, (.15, .05), .30, ring=None); eye(.38, .18, .29, (-.1, .1), .30, ring=None); carrot(0, -.12, (.6, -1, .1), .65, .17, m=mat("#4c4d5a", .6))
    g = grin(0, -.28, .64, .10, .48); mouth(g, .04, mat("#0a0a0e", .5), mat("#24252d", .6)); 
    for i in range(-3, 4): x = i * .165; abs(i) < 3 and tooth(x, -.425 + .27 * (x / .62) ** 2, .155, .15); abs(i) < 3 and tooth(x, -.60 + .36 * (x / .62) ** 2, .155, .15)
    st = mat("#8a5a30", .5); sweep([(1.02, .25, -1.0), (1.30, .1, .30), (1.40, .05, .85)], .05, st); c = V((1.44, 0, 1.12))
    for i in range(22): a = 2 * pi * i / 22; sweep([c, c + V((.38 * math.cos(a), -.03 * (i % 2), .38 * math.sin(a)))], .035, mat("#5a5c6b", .6), n=10)
    sph(c, (.12, .10, .12), mat("#ff3b30", .3)); scarf("#ff3b30", None, -.86, .19, -1); [sph((x, -.4, z), q, s) for x, z, q in ((-1.18, .52, .07), (-1.02, .78, .045), (-1.22, .16, .05))]; return 0, -4, 5

# ---------------------------------------------------------------- B) reactions
@job
def r_lachen():
    head((1.06, .92, .93)); w = mat("#2ea4ff", .05, coat=1, glow=.2)
    for q in (-1, 1):
        squeeze(q * .46, .36, .24, q, .075)
        for x, z, r, a in ((.98, .52, .13, 62), (1.24, .34, .19, 86), (1.36, -.08, .25, 158), (1.02, .84, .09, 40)): drop((q * x, -.62, z), r, w, (0, R(q * (a - 180 if a > 90 else a - 180)), 0))
    mouth(grin(0, .0, .72, .06, .88), .055); [tooth(x, -.12 + .10 * x * x, .20, .15) for x in (-.42, -.21, 0, .21, .42)]; tongue(0, -.64, .40, .20, 0, .14); carrot(0, .16, (.5, -1, .35), .66, .17); cheeks(.84, -.06, .14); return -8, -13, 0
@job
def r_klatschen():
    head((1.0, .92, .95)); re = felt("#e8252f")
    for q in (-1, 1): line([(q * .40 - .23, .20), (q * .40, .42), (q * .40 + .23, .20)], .07, coal(), .04)
    carrot(0, .08, (-.55, -1, .2), .62, .16); mouth(grin(0, -.06, .58, .04, .46)); [tooth(x, -.14 + .1 * x * x, .19, .12) for x in (-.29, -.1, .1, .29)]; cheeks(.76, .0, .17)
    for q in (-1, 1):
        a = q * 13; M = rot3((0, R(a), 0)); c = V((q * .27, -1.5, -.76)); P = lambda x, z: c + M @ V((q * x, 0, z))
        sweep([P(0, -.34), P(0, -.05), P(0, .22), P(-.01, .46)], .23, re); sweep([P(.10, -.20), P(.30, -.02), P(.36, .20)], .115, re); torus(P(0, -.38), .16, .085, mat("#ffffff", .8, coat=0), (0, R(a), 0))
        sweep([(q * .92, -.2, -.45), (q * 1.22, -.8, -.82), (q * .92, -1.3, -1.30), P(0, -.42)], .075, mat("#6b3f22", .6))
    y = mat("#ffc51f", .3, glow=.35); [box((q * x, -1.5, z), (.11, .10, .30), y, (0, R(q * a), 0), .045) for q in (-1, 1) for x, z, a in ((1.22, -.18, 52), (1.40, -.50, 78), (1.02, .08, 0) if 0 else (1.38, -.84, 104))]; return 0, 6, 0
@job
def r_schock():
    head((.92, .86, 1.28), fn=lambda p: V((p.x * (1 - .12 * p.z * (p.z < 0)) * (.98 if p.z > 0 else 1.05), p.y, p.z)))
    for q, x, z, r in ((-1, -.46, .92, .43), (1, .46, .80, .35)): a = on(x * .8, z - .22, -.05); e = V((x * 1.18, -1.45, z + .12)); sweep([a, (a + e) / 2 + V((0, 0, -.06)), e], .11, snow("#ff9db0")); surf_y = e.y; sph(e, r, white()); cap(e, r * 1.025, (-q * .15, -1, -.05), 17, coal()); torus(e + V((0, .06, 0)), r * .98, .02, snow("#8ea9d6"), (R(90), 0, 0))
    brow(-.42, 1.18, .02, 0, .01); [sweep([(q * .34, -.3, 1.50), (q * .56, -.32, 1.60 if q < 0 else 1.46), (q * .80, -.3, 1.46 if q < 0 else 1.30)], .075, coal()) for q in (-1, 1)]
    mouth(ell(0, -.62, .50, .58), .07); [tooth(x, -.15 - .3 * x * x, .20, .14) for x in (-.21, 0, .21)]; tongue(0, -.98, .33, .24, 0, .12); carrot(0, .16, (.55, -1, .1), .66, .17)
    for q in (-1, 1): twig((q * .86, -.1, -.98), (q * 1.10, -.62, -.12), .95, ((-34, .34), (0, .42), (34, .34)), .08, (q * .42, 0, -.10))
    return 0, 3, 0
@job
def r_feuer():
    head((1, .92, .92)); L = lambda c, g: mat(c, .4, coat=.2, glow=g)
    for c, g, k, y in (("#ff2a0a", .4, 1., .12), ("#ff7a0a", .5, .74, -.22), ("#ffc21a", .45, .46, -.50)):
        for x, h, w, b in ((-.72, .85, .30, -.16), (-.36, 1.25, .36, .10), (.06, 1.62, .42, -.12), (.46, 1.22, .36, .12), (.78, .80, .28, .18)): z = .30 + .42 * math.sqrt(1 - min(.98, x * x)); sweep([(x * (.75 + .25 * k), y, z), (x * (.8 + .2 * k) + b * .9, y, z + h * k * .5), (x * (.8 + .2 * k) - b * .4, y, z + h * k)], lambda t: w * (.70 + .3 * k) * math.sin(pi * min(1, t * .72 + .30)) ** .9 * (1 - t ** 4) + .012, L(c, g), flat=.6)
    eye(-.40, .16, .35, (.1, .1), .55, iris="#ff9a1a"); eye(.40, .18, .29, (-.1, .1), .55, iris="#ff9a1a"); brow(-.44, .50, .24, -20, .09); brow(.44, .48, .24, 22, .09)
    carrot(0, -.08, (.55, -1, .2), .66, .17); mouth(grin(0, -.26, .66, .06, .54)); [tooth(x, -.36 + .12 * x * x, .19, .13) for x in (-.38, -.19, 0, .19, .38)]; tongue(0, -.62, .28, .12); [twig((q * .95, .0, -.42), (q * 1.38, -.1, .10), .9, r=.075) for q in (-1, 1)]; return 0, -4, 0
@job
def r_herz():
    head((1.02, .92, .92)); re = mat("#ff1f4b", .12, coat=1, glow=.12)
    for q, s in ((-1, .47), (1, .40)): heart(on(q * .44, .26, .20), s, re, (R(8), R(q * 10), R(q * 14)), .5); sph(on(q * .44 - .17, .40, .42), (.07, .03, .10), mat("#ffffff", .3, glow=1.), (0, R(40), 0))
    carrot(0, -.10, (-.5, -1, .1), .62, .16); mouth(grin(.0, -.30, .50, .05, .44)); tongue(.12, -.62, .20, .24, 14, .16, .05); cheeks(.76, -.26, .20)
    for x, z, s, r in ((-.92, 1.04, .22, -18), (.98, .98, .28, 16), (.12, 1.24, .17, -8)): heart((x, -.2, z), s, mat("#ff5f9a", .15, coat=1, glow=.1), (0, R(r), 0))
    [twig((q * .90, -.1, -.35), (q * 1.36, -.3, .16), .95, r=.08, bow=(q * .08, 0, -.12)) for q in (-1, 1)]; return 0, 8, 0
@job
def r_chaes():
    head((1.0, .92, .95)); [surf(sph((x, -.36, -.30), (.46, .50, .44), snow())) for x in (-.62, .55)]; cheeks(.80, -.20, .17)
    eye(-.40, .34, .36, (.42, -.42), .40); eye(.32, .36, .28, (.30, -.55), .42); brow(-.46, .80, .24, -16, .085); brow(.40, .74, .22, 16, .085); carrot(-.06, .06, (-.5, -1, .5), .60, .16)
    mouth(ell(.02, -.42, .50, .40), .07); [tooth(x, -.13, .17, .13) for x in (-.18, .0, .18)]; ch, ho = mat("#ffbf0a", .25, coat=.6, glow=.1), mat("#c97708", .5, coat=.1); M = rot3((0, R(16), 0)); O = V((-.20, -1.30, -.38))
    extrude([(0, .06), (1.30, .60), (1.30, -.54), (0, -.10)], .56, ch, O, (0, R(16), R(0)), .06); extrude([(1.26, .63), (1.42, .60), (1.42, -.54), (1.26, -.57)], .62, mat("#e2572b", .4), O, (0, R(16), 0), .06)
    for x, z, r in ((.50, .02, .11), (.80, -.14, .14), (.84, .22, .10), (1.10, .36, .11), (1.12, .04, .09), (1.10, -.32, .11)): c = O + M @ V((x, -.28, z)); sph(c, (r, .02, r), ho); torus(c, r, .024, ch, (R(90), 0, 0))
    twig((.50, -.5, -.88), (.62, -1.62, -1.02), .8, ((-30, .34), (4, .40), (38, .34)), .08, (.1, 0, -.12)); twig((-.86, -.1, -.45), (-1.30, -.3, -.02), .9, r=.08, bow=(-.08, 0, -.08))
    [sph((x, -1.3, z), r, ch) for x, z, r in ((-.62, -.72, .07), (-.36, -.98, .05), (-.10, -.92, .06), (-.78, -.98, .045))]; return 0, -6, 0
# ---------------------------------------------------------------- render
def light(at, size, watt, col):
    l = bpy.data.lights.new("a", "AREA"); l.size = size; l.energy = watt; l.color = lin(col)[:3]; o = bpy.data.objects.new("a", l); o.location = at; o.rotation_euler = (-V(at)).to_track_quat("-Z", "Y").to_euler(); bpy.context.collection.objects.link(o)
for name in ONLY or JOBS:
    bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene; pitch, roll, yaw = JOBS[name](); g = bpy.data.objects.new("g", None); bpy.context.collection.objects.link(g)
    for o in list(bpy.data.objects):
        if o != g: o.parent = g
    g.rotation_mode = "XYZ"; g.rotation_euler = (R(pitch), R(roll), R(yaw)); bpy.context.view_layer.update()
    c = bpy.data.cameras.new("c"); cam = bpy.data.objects.new("c", c); bpy.context.collection.objects.link(cam); s.camera = cam; c.type = "ORTHO"; el = R(5); cam.rotation_euler = (R(90) - el, 0, 0); bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get(); X = V((1, 0, 0)); U = V((0, math.sin(el), math.cos(el))); xs, zs = [], []
    for o in bpy.data.objects:
        if o.type in ("MESH", "CURVE"):
            e = o.evaluated_get(dg); me = e.to_mesh(); M = o.matrix_world
            for v in me.vertices: p = M @ v.co; xs.append(p.dot(X)); zs.append(p.dot(U))
            e.to_mesh_clear()
    w, h = max(xs) - min(xs), max(zs) - min(zs); c.ortho_scale = max(w, h) / .93; cam.location = X * (max(xs) + min(xs)) / 2 + U * (max(zs) + min(zs)) / 2 + V((0, -math.cos(el), math.sin(el))) * 12
    light((-3.6, -6, 5.5), 3.6, 560, "#ffe9cf"); light((4.8, 2.6, 3.0), 2.6, 620, "#8fbcff"); light((-4.6, 3.2, 1.6), 2.6, 380, "#a8c8ff"); light((4, -6.5, -.5), 5, 110, "#d6e3ff")
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = lin("#b9cdf5"); w.node_tree.nodes["Background"].inputs[1].default_value = .42
    r = s.render; r.engine = "CYCLES"; r.film_transparent = True; r.resolution_x = r.resolution_y = SIZE; r.image_settings.color_mode = "RGBA"; r.filepath = f"{OUT}/{name}.png"; s.cycles.samples = SAMPLES; s.cycles.use_denoising = True; s.cycles.max_bounces = 6
    s.cycles.device = "CPU"  # stays off the GPU, a game may be running; start with nice -n 15 and -t 4
    s.view_settings.view_transform = "Standard"; bpy.ops.render.render(write_still=True)
