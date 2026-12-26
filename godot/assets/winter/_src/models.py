"""Models for the winter lake. Blender z-up; fronts face -Y so they face +Z in Godot.
usage: Blender -b -P models.py -- <build dir> <assets/winter dir> [names...]"""
import bpy, bmesh, sys, math, random
import numpy as np
from mathutils import Vector, Matrix, noise
args = sys.argv[sys.argv.index("--") + 1:]
BUILD, OUT, ONLY = args[0], args[1] + "/models/", args[2:]
JOBS = {}
def job(f): JOBS[f.__name__] = f; return f
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(name):
    return bpy.data.materials.get(name) or bpy.data.materials.new(name)
def obj(name, verts, faces, m, smooth=False):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in verts], [], faces); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); me.materials.append(mat(m))
    if smooth: me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    return o
def mod(o, kind, **kw):
    m = o.modifiers.new(kind, kind)
    for k, v in kw.items(): setattr(m, k, v)
    bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier=m.name); return o
def box(c, s, m, bev=.02, rot=None, seg=2):
    x, y, z = [v / 2 for v in s]
    v = [Vector((a * x, b * y, d * z)) for a in (-1, 1) for b in (-1, 1) for d in (-1, 1)]
    f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    if rot: R = Matrix.Rotation(rot[1], 3, rot[0]); v = [R @ p for p in v]
    o = obj("b", [p + Vector(c) for p in v], f, m)
    if bev: mod(o, "BEVEL", width=min(bev, min(s) * .45), segments=seg); 
    return o
def lathe(prof, m, n=48, c=(0, 0, 0)):
    v = [(r * math.cos(a) + c[0], r * math.sin(a) + c[1], z + c[2]) for r, z in prof for a in [2 * math.pi * i / n for i in range(n)]]
    f = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(len(prof) - 1) for j in range(n)]
    return obj("l", v, f, m, True)
def tube(pts, radii, m, n=10, cap=True):
    pts = [Vector(p) for p in pts]; v = []; up = Vector((0, 0, 1))
    prev = None
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        a = prev if prev is not None else (up.cross(t) if abs(t.z) < .95 else Vector((1, 0, 0)).cross(t))
        a = (a - t * a.dot(t)).normalized(); prev = a; b = t.cross(a)
        r = radii[i] if hasattr(radii, "__len__") else radii
        v += [p + (a * math.cos(k * 2 * math.pi / n) + b * math.sin(k * 2 * math.pi / n)) * r for k in range(n)]
    f = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(len(pts) - 1) for j in range(n)]
    if cap: f += [tuple(range(n - 1, -1, -1)), tuple(range(len(v) - n, len(v)))]
    return obj("t", v, f, m, True)
def bez(p0, p1, p2, p3, n=14):
    P = [Vector(p) for p in (p0, p1, p2, p3)]; o = []
    for i in range(n + 1):
        t = i / n; o.append(P[0] * (1 - t) ** 3 + P[1] * 3 * t * (1 - t) ** 2 + P[2] * 3 * t * t * (1 - t) + P[3] * t ** 3)
    return o
def grid(nu, nv, fn, m, flip=False):
    v = [fn(i / (nu - 1), j / (nv - 1)) for j in range(nv) for i in range(nu)]
    f = [(j * nu + i, j * nu + i + 1, (j + 1) * nu + i + 1, (j + 1) * nu + i) for j in range(nv - 1) for i in range(nu - 1)]
    if flip: f = [q[::-1] for q in f]
    return obj("g", v, f, m, True)
def boxuv(o, scale=2.):
    me = o.data; uv = me.uv_layers.new(name="UVMap") if not me.uv_layers else me.uv_layers[0]
    for p in me.polygons:
        n = p.normal; a = max(range(3), key=lambda k: abs(n[k]))
        for li in p.loop_indices:
            c = me.vertices[me.loops[li].vertex_index].co
            uv.data[li].uv = ((c.y, c.z) if a == 0 else (c.x, c.z) if a == 1 else (c.x, c.y)); uv.data[li].uv = [w / scale for w in uv.data[li].uv]
def join(name, keepuv=False):
    os = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in os:
        if not o.data.uv_layers: boxuv(o)
        o.data.uv_layers[0].name = "UVMap"
        o.select_set(True)
    bpy.context.view_layer.objects.active = os[0]
    if len(os) > 1: bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active; o.name = o.data.name = name
    return o
def export(name, tangents=True, colors=True):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=OUT + name + ".glb", export_format="GLB", use_selection=True, export_materials="EXPORT", export_image_format="NONE",
        export_tangents=tangents, export_colors=colors, export_yup=True, export_animations=False)
    print("EXPORT", name, sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH"))
def n3(x, y, z, s=1.): return noise.noise(Vector((x * s, y * s, z * s)))
def autosmooth(o, deg=40):
    o.data.use_auto_smooth = True; o.data.auto_smooth_angle = math.radians(deg); o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))

# ---------------------------------------------------------------- terrain
def terrain(npz, name, keep, uvsize, smooth=True):
    d = np.load(BUILD + "/" + npz); H, c = d["H"], d["c"]; n = len(c)
    idx = -np.ones((n, n), int); mask = np.zeros((n, n), bool)
    Z, X = np.meshgrid(c, c, indexing="ij"); mask = keep(X, Z, H)
    cell = mask[:-1, :-1] & mask[1:, :-1] & mask[:-1, 1:] & mask[1:, 1:]
    used = np.zeros((n, n), bool); used[:-1, :-1] |= cell; used[1:, :-1] |= cell; used[:-1, 1:] |= cell; used[1:, 1:] |= cell
    idx[used] = np.arange(used.sum())
    v = np.stack([X[used], -Z[used], H[used]], 1)
    i, j = np.nonzero(cell); a, b, c1, d1 = idx[i, j], idx[i + 1, j], idx[i + 1, j + 1], idx[i, j + 1]
    f = np.stack([a, b, c1, d1], 1)
    me = bpy.data.meshes.new(name); me.vertices.add(len(v)); me.vertices.foreach_set("co", v.astype(np.float32).ravel())
    me.loops.add(f.size); me.loops.foreach_set("vertex_index", f.ravel().astype(np.int32))
    me.polygons.add(len(f)); me.polygons.foreach_set("loop_start", np.arange(0, f.size, 4, dtype=np.int32)); me.polygons.foreach_set("loop_total", np.full(len(f), 4, np.int32))
    me.update(calc_edges=True); me.validate(); me.polygons.foreach_set("use_smooth", [True] * len(me.polygons)); me.materials.append(mat("terrain"))
    uv = me.uv_layers.new(name="UVMap"); li = np.empty(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", li)
    uvv = np.stack([v[li, 0] / uvsize + .5, 1 - (-v[li, 1] / uvsize + .5)], 1); uv.data.foreach_set("uv", uvv.astype(np.float32).ravel())
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
@job
def mountains():
    terrain("mountains.npz", "mountains", lambda X, Z, H: (np.hypot(X, Z) > 175) & (Z < 700) & (Z > -2500) & (abs(X) < 2500), 5200.); mod(bpy.context.scene.objects[0], "DECIMATE", ratio=.45); export("mountains", False, False)
@job
def valley():
    terrain("valley.npz", "valley", lambda X, Z, H: H > -.9, 480.); mod(bpy.context.scene.objects[0], "DECIMATE", ratio=.30); export("valley", False, False)

# ---------------------------------------------------------------- firs
def fir(name, H, seed, whorls, per, segs, wide, vee, trunk_n):
    R = random.Random(seed); V = []; F = []; UV = []; NO = []; CO = []; M = []
    def add(vs, fs, uvs, nos, cos, m):
        b = len(V); V.extend(vs); UV.extend(uvs); NO.extend(nos); CO.extend(cos); F.extend([tuple(i + b for i in f) for f in fs]); M.extend([m] * len(fs))
    lean = (R.uniform(-.15, .15), R.uniform(-.15, .15))
    axis = lambda z: Vector((lean[0] * (z / H) ** 2, lean[1] * (z / H) ** 2, z))
    vs, fs, uvs, nos, cos = [], [], [], [], []
    rows = 5
    for i in range(rows + 1):
        z = H * .97 * i / rows
        for j in range(trunk_n + 1):
            a = 2 * math.pi * j / trunk_n; r = (.19 * H / 11) * (1 - i / rows) ** .9 + .015
            vs.append(axis(z) + Vector((math.cos(a) * r, math.sin(a) * r, 0))); uvs.append((j / trunk_n * 2, z / 1.4)); nos.append(Vector((math.cos(a), math.sin(a), 0))); cos.append((.55, 0, 0, 1))
    for i in range(rows):
        for j in range(trunk_n): k = i * (trunk_n + 1) + j; fs.append((k, k + 1, k + trunk_n + 2, k + trunk_n + 1))
    add(vs, fs, uvs, nos, cos, 1)
    for w in range(whorls):
        t = (w / (whorls - 1)) ** .92; z0 = H * (.055 + .905 * t)
        L0 = (H * .235) * (1 - t) ** .82 + H * .03
        n = max(3, round(per * (1 - .35 * t))); off = R.uniform(0, 6.28)
        for b in range(n):
            a = off + 2 * math.pi * (b + R.uniform(-.28, .28)) / n; L = L0 * R.uniform(.78, 1.16)
            el = math.radians(-24 + 58 * t ** 1.4 + R.uniform(-7, 7)); z = z0 + R.uniform(-.5, .5) * H / whorls * .8
            d = Vector((math.cos(a), math.sin(a), 0)); s = Vector((-math.sin(a), math.cos(a), 0)); W = (L * .50 + .22) * wide; half = R.random() < .5
            roll = R.uniform(-.22, .22); vs, fs, uvs, nos, cos = [], [], [], [], []
            cols = 3 if vee else 2
            for i in range(segs + 1):
                q = i / segs; dd = L * q; drop = math.sin(el) * dd - (.16 + .10 * (1 - t)) * L * q * q + .10 * L * max(0, q - .6) ** 2 * 6 * (1 - t)
                c = axis(z) + d * (math.cos(el) * dd) + Vector((0, 0, drop))
                for k in range(cols):
                    u = k / (cols - 1); x = (u - .5) * 2
                    p = c + s * (x * W * .5) + Vector((0, 0, -abs(x) * W * vee + x * roll * W * .5)); vs.append(p)
                    uvs.append(((u + (0 if half else 1)) * .5, 1 - (1 - q) if False else q * .985 + .01))
                    out = (d * .55 + Vector((0, 0, .85)) + s * x * .45 * (1 if vee else .3)).normalized(); nos.append(out)
                    ao = min(1, .30 + .75 * q) * (.62 + .38 * t); cos.append((ao, q * q * L / 3, (hash((w, b, seed)) % 97) / 97, 1))
            for i in range(segs):
                for k in range(cols - 1): g = i * cols + k; fs.append((g, g + cols, g + cols + 1, g + 1))
            add(vs, fs, uvs, nos, cos, 0)
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in V], [], F); me.materials.append(mat("fir")); me.materials.append(mat("bark")); me.polygons.foreach_set("material_index", M)
    me.polygons.foreach_set("use_smooth", [True] * len(F))
    uv = me.uv_layers.new(name="UVMap"); ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for i, c in enumerate(CO): ca.data[i].color = c
    for l in me.loops: uv.data[l.index].uv = UV[l.vertex_index]
    me.use_auto_smooth = True; me.normals_split_custom_set_from_vertices([tuple(n) for n in NO])
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); export(name)
@job
def fir_a(): fir("fir_a", 11., 1, 25, 7, 4, 1., .16, 9)
@job
def fir_b(): fir("fir_b", 13., 2, 29, 7, 4, .9, .16, 9)
@job
def fir_c(): fir("fir_c", 7.5, 3, 19, 7, 4, 1.1, .16, 9)
@job
def fir_far(): fir("fir_far", 11.5, 4, 11, 6, 2, 1.55, 0, 3)

# ---------------------------------------------------------------- houses
def snowslab(p0, u, v, up, th, seed, nu=34, nv=30, over=.12):
    """thick rounded snow on a roof plane: origin p0, edge vectors u, v"""
    p0, u, v, up = Vector(p0), Vector(u), Vector(v), Vector(up)
    lu, lv = u.length, v.length; du, dv = u / lu, v / lv
    def fn(a, b):
        A = -over + a * (lu + 2 * over); B = -over + b * (lv + 2 * over)
        e = min(A + over, lu + over - A, B + over, lv + over - B); r = .30
        k = math.sqrt(max(0, 1 - (1 - min(e / r, 1)) ** 2))
        n = n3(A, B, seed, .55) * .5 + n3(A, B, seed + 9, 1.7) * .22
        q = p0 + du * (A + .05 * n3(B, seed, 1, 1.3)) + dv * (B + .10 * n3(A, seed, 2, 1.1)) + up * (th * k * (1 + n * .45) - .03)
        if e < 1e-5: q -= Vector((0, 0, .06))
        return q
    # smoother edge distribution
    ease = lambda t: .5 - .5 * math.cos(math.pi * t)
    return grid(nu, nv, lambda a, b: fn(a * .35 + ease(a) * .65, b * .35 + ease(b) * .65), "snow")
def window(x, z, w, h, y, var, shutters="shutter", face=-1, axis="y", snow=True):
    """window in a wall facing -Y (axis y) at wall plane y, or facing +-X (axis x, x=wall, y=pos)"""
    n0 = len(bpy.context.scene.objects); before = set(bpy.context.scene.objects)
    pane = obj("w", [(-w / 2, -.015, -h / 2), (w / 2, -.015, -h / 2), (w / 2, -.015, h / 2), (-w / 2, -.015, h / 2)], [(0, 1, 2, 3)], "window")
    uv = pane.data.uv_layers.new(name="UVMap"); ox, oy = (var % 2) * .5, (var // 2) * .5
    for i, c in enumerate([(0, 0), (1, 0), (1, 1), (0, 1)]): uv.data[i].uv = (ox + .02 + c[0] * .46, oy + .02 + c[1] * .46)
    t = .09
    for c, s in [((0, -.03, h / 2 + t / 2), (w + 2 * t, .12, t)), ((0, -.03, -h / 2 - t / 2), (w + 2 * t, .12, t)), ((-w / 2 - t / 2, -.03, 0), (t, .12, h)), ((w / 2 + t / 2, -.03, 0), (t, .12, h)), ((0, -.03, 0), (.05, .05, h)), ((0, -.03, h * .12), (w, .05, .045))]:
        box(c, s, "trim", .015, seg=1)
    box((0, -.10, -h / 2 - t - .03), (w + .34, .24, .07), "beam", .015, seg=1)
    if snow: box((0, -.11, -h / 2 - t + .06), (w + .28, .20, .11), "snow", .05, seg=3)
    if shutters:
        for s in (-1, 1):
            sx = s * (w / 2 + t + w * .27); box((sx, -.045, 0), (w * .5, .05, h + .12), shutters, .015, seg=1)
            for q in (-.3, .3): box((sx, -.075, q * h), (w * .42, .02, .07), shutters, .008, seg=1)
    M = Matrix.Translation((x, y, z)) if axis == "y" else Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(90) * face, 4, "Z")
    for o in set(bpy.context.scene.objects) - before: o.data.transform(M)
def chalet(name, W, D, h1, h2, pitch, seed, balcony=True, upper="planks", base="plaster"):
    R = random.Random(seed); tanp = math.tan(math.radians(pitch)); eave = h1 + h2; apex = eave + W / 2 * tanp; ov = 1.25; ovy = 1.5
    box((0, 0, h1 / 2 - .5), (W, D, h1 + 1), base, .04)
    box((0, 0, h1 * .22 - .5), (W + .14, D + .14, h1 * .3 + 1), "rock", .06)
    # timber storey with gable
    x, y = W / 2 + .08, D / 2 + .08
    v = [(-x, -y, h1), (x, -y, h1), (x, -y, eave), (0, -y, apex + .02), (-x, -y, eave)]; v += [(a, -b, c) for a, b, c in v]
    obj("body", v, [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5), (0, 5, 6, 1), (1, 6, 7, 2), (4, 9, 5, 0)], upper)
    for sx in (-1, 1):                                    # corner logs, crossing
        for sy in (-1, 1):
            for k in range(int(h2 / .24)): box((sx * (x - .10), sy * (y + .10), h1 + .12 + k * .24), (.20, .22, .19), "beam", .04, seg=1)
    box((0, -y - .02, h1 + .05), (2 * x + .3, .16, .2), "beam"); box((0, -y - .02, eave), (2 * x, .13, .18), "beam")
    # roof
    n = Vector((tanp, 0, 1)).normalized(); 
    for s in (-1, 1):
        L = (W / 2 + ov) / math.cos(math.radians(pitch)); up = Vector((s * tanp, 0, 1)).normalized()
        p0 = Vector((0, -D / 2 - ovy, apex + .1)); u = Vector((s * (W / 2 + ov), 0, -(W / 2 + ov) * tanp)); vv = Vector((0, D + 2 * ovy, 0))
        cc = p0 + u / 2 + vv / 2; box(cc, (L, D + 2 * ovy, .16), "beam", .02, rot=("Y", s * math.radians(pitch)))
        sl = snowslab(p0 + up * .08 - u.normalized() * .10, u * 1.012, vv, up, R.uniform(.42, .55), seed * 3 + s)
        if s < 0:
            for p in sl.data.polygons: pass
            sl.data.flip_normals()
        for yy in (-D / 2 - ovy + .06, D / 2 + ovy - .06):   # barge boards
            box(p0 + u / 2 + Vector((0, yy + D / 2 + ovy, -.12)), (L, .08, .30), "trim2", .02, rot=("Y", s * math.radians(pitch)))
        for f in (.18, .55, .92):                           # purlins
            q = p0 + u * f; box((q.x, 0, q.z - .28), (.2, D + 2 * ovy - .4, .24), "beam", .03)
        e = p0 + u                                           # icicles
        yy = -D / 2 - ovy + .2
        while yy < D / 2 + ovy - .2:
            if R.random() < .72:
                l = R.uniform(.12, .55) * (1.2 if R.random() < .2 else .8); tube([(e.x + s * .05, yy, e.z + .1), (e.x + s * .05, yy + .01, e.z - l * .45), (e.x + s * .05, yy, e.z - l)], [.035, .02, .003], "icicle", 6, False)
            yy += R.uniform(.09, .30)
    # openings
    nwin = max(2, int(W / 2.6)); xs = [(-W / 2 + W * (i + .5) / nwin) for i in range(nwin)]; var = seed
    door = nwin // 2 if nwin % 2 else 0
    for i, xx in enumerate(xs):
        var += 1
        if i == door:
            box((xx, -D / 2 - .05, h1 * .47), (1.15, .14, h1 * .86), "trim"); box((xx, -D / 2 - .10, h1 * .46), (.95, .10, h1 * .80), "door", .02); window(xx, h1 * .66, .5, .45, -D / 2 - .15, var, None, snow=False)
        else: window(xx, h1 * .60, .95, 1.05, -D / 2, var)
        window(xx, h1 + h2 * .56, .92, 1.15, -y, var + 2)
    if (apex - eave) > 1.5: window(0, eave + (apex - eave) * .36, .8, .85, -y, var + 1)
    for s in (-1, 1):
        for k in range(max(1, int(D / 3.6))):
            yy = -D / 2 + D * (k + .5) / max(1, int(D / 3.6)); window(s * W / 2, h1 * .6, .85, .95, yy, var + k, face=s, axis="x"); window(s * x, h1 + h2 * .56, .85, 1.0, yy, var + k + 1, face=s, axis="x")
    if balcony:
        by = -y - .62; box((0, by, h1 + .05), (W + .5, 1.25, .12), "beam"); 
        for xx in np.linspace(-W / 2 - .15, W / 2 + .15, 5): box((xx, by - .56, h1 + .55), (.11, .11, 1.05), "beam", .015, seg=1); box((xx, by, h1 - .15), (.13, 1.2, .16), "beam", .02, seg=1)
        for zz in (.32, .98): box((0, by - .56, h1 + zz), (W + .5, .09, .08), "beam", .015, seg=1)
        k = int(W / .19)
        for i in range(k): box((-W / 2 - .1 + (W + .2) * (i + .5) / k, by - .56, h1 + .65), (.105, .035, .66), "planks", .01, seg=1)
        o = grid(60, 7, lambda a, b: (-W / 2 - .25 + a * (W + .5), by - .56 + (b - .5) * .15, h1 + 1.02 + .13 * math.sin(math.pi * b) ** .6 * (.8 + .5 * n3(a * 14, seed, b))), "snow")
    # chimney
    cx, cy = W * .2, D * .15; ztop = apex + .85
    box((cx, cy, ztop - 1.2), (.75, .75, 2.4), "plaster"); box((cx, cy, ztop + .04), (.95, .95, .12), "rock")
    grid(12, 12, lambda a, b: (cx + (a - .5) * .95, cy + (b - .5) * .95, ztop + .1 + .26 * (max(0, math.sin(math.pi * a) * math.sin(math.pi * b))) ** .35), "snow")
    # snow piled against the walls
    def pile(a, b):
        an = a * 2 * math.pi; k = b; rx, ry = W / 2 + .1, D / 2 + .1; c, s = math.cos(an), math.sin(an); m = max(abs(c) / rx, abs(s) / ry); px, py = c / m, s / m
        l = Vector((px, py)).normalized() * (k * 1.9)
        hgt = (.55 + .35 * n3(px * .5, py * .5, seed)) * (1 - k) ** 1.6
        if abs(px - xs[door]) < 1.0 and s < 0: hgt *= .15
        return (px + l.x, py + l.y, hgt - .12 * k)
    grid(96, 9, pile, "snow", True)
    o = join(name); autosmooth(o, 38); export(name, True, False)
@job
def chalet_a(): chalet("chalet_a", 8.6, 9., 2.6, 2.7, 24, 1)
@job
def chalet_b(): chalet("chalet_b", 7., 8., 2.5, 2.5, 30, 2, False)
@job
def chalet_c(): chalet("chalet_c", 10.6, 9.5, 2.8, 4.6, 22, 3)
@job
def church():
    T, H = 4.2, 13.
    box((0, 0, H / 2 - .5), (T, T, H + 1), "plaster", .05); box((0, 0, .1), (T + .3, T + .3, 1.6), "rock", .08)
    for z in (4.6, 8.4, H): box((0, 0, z), (T + .24, T + .24, .22), "trim", .04)
    # belfry openings and lit windows
    for a in range(4):
        R = Matrix.Rotation(a * math.pi / 2, 4, "Z"); before = set(bpy.context.scene.objects)
        window(0, 10.4, .9, 1.7, -T / 2 - .02, a, None); window(0, 6.3, .6, 1.2, -T / 2 - .02, a + 1, None)
        lathe([(0, .02), (.78, .02), (.82, .06), (.78, .10), (0, .10)], "trim", 40)          # clock ring
        o = lathe([(0, .06), (.66, .06), (.66, .13), (0, .13)], "clock", 40)
        for q in range(12): box((math.sin(q * math.pi / 6) * .56, math.cos(q * math.pi / 6) * .56, .14), (.05, .05, .02) if q % 3 else (.08, .08, .02), "metal", 0)
        for an, l, wd in ((-.52, .50, .05), (-.04, .34, .075)): box((math.sin(an) * l * .45, math.cos(an) * l * .45, .15), (wd, l, .02), "metal", 0, rot=("Z", -an))

        for q in list(set(bpy.context.scene.objects) - before)[:]:
            if q.name.startswith("l") or (q.name.startswith("b") and q.data.materials[0].name == "metal"): q.data.transform(Matrix.Translation((0, -T / 2, 12.0)) @ Matrix.Rotation(math.radians(90), 4, "X"))
            q.data.transform(R)
        box((0, 0, 0), (.01, .01, .01), "trim", 0)
    # spire: eight-sided, slightly flared, snow held on the lower courses
    SP = 12.5; n = 8; prof = [(T * .78, H + .1), (T * .56, H + 1.1), (T * .40, H + 3.2), (.05, H + SP)]
    def ring(r, z): return [Vector((r * math.cos(math.pi / 8 + k * math.pi / 4), r * math.sin(math.pi / 8 + k * math.pi / 4), z)) for k in range(n)]
    v = [p for r, z in prof for p in ring(r, z)]; f = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(3) for j in range(n)]
    obj("spire", v, f, "slate")
    def sn(a, b):
        an = a * 2 * math.pi; z = H + .06 + b * 8.0; r = np.interp(z, [p[1] for p in prof], [p[0] for p in prof])
        k = math.pi / 8 / (math.pi / 8); oct = math.cos(math.pi / 8) / math.cos((an + math.pi / 8 * 0) % (math.pi / 4) - math.pi / 8) ; w = n3(math.cos(an) * 3, math.sin(an) * 3, z * .55) + n3(math.cos(an) * 8, math.sin(an) * 8, z * 1.5) * .4
        th = .17 - .035 * (z - H) + .22 * w
        return (r * oct * math.cos(an) + math.cos(an) * th, r * oct * math.sin(an) + math.sin(an) * th, z + max(th, 0) * .4)
    grid(120, 60, sn, "snow")
    tube([(0, 0, H + SP - .3), (0, 0, H + SP + 1.5)], .05, "metal"); box((0, 0, H + SP + 1.0), (.75, .06, .08), "metal", 0); lathe([(0, -.2), (.14, -.14), (.2, 0), (.14, .14), (0, .2)], "metal", 20, (0, 0, H + SP + .3))
    # nave behind the tower
    NW, ND, NH, tp = 7.6, 13., 5.2, math.tan(math.radians(46)); y0 = T / 2 - .3; ap = NH + NW / 2 * tp
    v = [(-NW / 2, y0, -1), (NW / 2, y0, -1), (NW / 2, y0, NH), (0, y0, ap), (-NW / 2, y0, NH)]; v += [(a, y0 + ND, c) for a, b, c in v]
    obj("nave", v, [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5), (0, 5, 6, 1), (1, 6, 7, 2), (4, 9, 5, 0)], "plaster")
    for s in (-1, 1):
        u = Vector((s * (NW / 2 + .5), 0, -(NW / 2 + .5) * tp)); up = Vector((s * tp, 0, 1)).normalized(); p0 = Vector((0, y0 - .4, ap + .06)); vv = Vector((0, ND + .8, 0))
        box(p0 + u / 2 + vv / 2, (u.length, ND + .8, .12), "slate", .02, rot=("Y", s * math.radians(46))); sl = snowslab(p0 + up * .06, u, vv, up, .34, 40 + s)
        if s < 0: sl.data.flip_normals()
        for k in range(4): window(s * NW / 2, 3.0, .8, 2.3, y0 + 1.9 + k * 3.1, k, None, face=s, axis="x")
        window(s * 2.95, 3.0, .7, 1.7, y0, 1, None)
    o = join("church"); autosmooth(o, 38); export("church", True, False)

# ---------------------------------------------------------------- rink dressing
@job
def bank():
    """4 m snow bank tile-free segment pair: one 34 m long, inner edge at x=0, bulk towards +x"""
    L = 36.
    def fn(a, b):
        y = -L / 2 + a * L; x = b * 1.7; t = b
        prof = math.sin(math.pi * min(1, (t * 1.02) ** .62)) ** .85 if 0 < t < 1 else 0
        h = .40 * prof * (1 + .55 * n3(y, x, 3, .8) + .30 * n3(y, x, 5, 2.6)) + .035 * n3(y, x, 8, 7) * prof + .02 * n3(y, x, 8, 16) * prof
        e = min(1, (min(y + L / 2, L / 2 - y)) / 1.4); h *= max(0, e) ** .5
        return (x + .06 * n3(y, 1, 2, 1.7) + .03 * n3(y, 4, 2, 6), y, h - .03)
    grid(700, 44, fn, "snow", True); mod(bpy.context.scene.objects[0], "DECIMATE", ratio=.5); export("bank", True, False)
@job
def kerb():
    """sawn timber along the rink, 4 m, with a thin broken line of snow on top"""
    box((0, 0, .075), (.13, 3.97, .19), "planks", .012)
    for y in (-1.8, 1.8): tube([(-.068, y, .10), (-.075, y, .10)], .016, "metal", 10)
    o = bpy.context.scene.objects[0]
    def fn(a, b):
        y = -1.985 + a * 3.97; k = max(0, .55 + 1.5 * n3(y, 3, 1, 1.1) + .5 * n3(y, 3, 7, 5)); return ((b - .5) * .13 * min(1, .3 + k), y, .166 + .045 * min(k, 1.2) * math.sin(math.pi * b) ** .6)
    grid(120, 9, fn, "snow", True); join("kerb"); autosmooth(bpy.context.view_layer.objects.active, 40); export("kerb", True, False)
@job
def post():
    """lantern post: rough timber, wrought iron arm, snow cap. Lantern hangs at (0.42, 0, 1.56) towards +X"""
    R = random.Random(4); pts = [(.012 * n3(z, 1, 1), .012 * n3(z, 2, 1), z) for z in np.linspace(-.3, 2.15, 14)]
    tube(pts, [.062 - .006 * i / 13 for i in range(14)], "bark", 14)
    tube(bez((.0, 0, 1.98), (.22, 0, 2.05), (.42, 0, 2.02), (.42, 0, 1.90)), .011, "metal", 8); tube(bez((.02, 0, 1.68), (.14, 0, 1.72), (.24, 0, 1.86), (.27, 0, 2.01)), .008, "metal", 8)
    lathe([(.062, 2.10), (.085, 2.14), (.092, 2.19), (.078, 2.25), (.045, 2.285), (0, 2.295)], "snow", 24)
    def heap(a, b): r = b * .55; an = a * 2 * math.pi; return (r * math.cos(an), r * math.sin(an), .20 * (1 - b) ** 1.3 * (1 + .5 * n3(math.cos(an) * 2, math.sin(an) * 2, 1)) - .03)
    grid(28, 10, heap, "snow", True); join("post"); autosmooth(bpy.context.view_layer.objects.active, 45); export("post", True, False)
@job
def stone():
    """curling stone, 0.2 m radius, running surface at z=0"""
    def arc(c, r, a0, a1, n): return [(c[0] + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), c[1] + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]
    low = [(.085, .0), (.095, .0)] + [(.10, .002)] + [(.10 + .083 * math.sin(math.radians(t)) , .002 + .046 * (1 - math.cos(math.radians(t)))) for t in np.linspace(10, 90, 12)] + [(.1925, .058)]
    lathe(low, "granite", 96)
    lathe([(.1925, .058), (.1945, .0605), (.198, .064), (.1995, .070), (.2, .079), (.1995, .088), (.198, .094), (.1945, .0975), (.1925, .1)], "band", 96)
    lathe([(.1925, .1)] + [(.10 + .083 * math.cos(math.radians(t)) + .0095 * math.cos(math.radians(t)), .1 + .050 * math.sin(math.radians(t))) for t in np.linspace(4, 90, 12)] + [(.0, .150)], "granite", 96)
    lathe([(.118, .1495), (.122, .152), (.121, .157), (.112, .1605), (.06, .1625), (.03, .163), (0, .163)], "handle", 96)
    lathe([(.090, .1610), (.092, .1632), (.098, .1632), (.100, .1612)], "metal", 96)
    # gooseneck handle
    P = bez((.062, 0, .158), (.070, 0, .215), (.060, 0, .232), (.018, 0, .232), 12) + bez((.018, 0, .232), (-.03, 0, .232), (-.075, 0, .234), (-.108, 0, .222), 12)[1:]
    rad = [.021 - .004 * min(1, i / 8) for i in range(len(P))]; rad[-1] = .004; rad[-2] = .013
    t = tube(P, rad, "handle", 20)
    for v in t.data.vertices: v.co.y *= 1.25
    lathe([(.030, .160), (.031, .166), (.026, .171), (.021, .180)], "handle", 32, (.062, 0, 0))
    join("stone"); autosmooth(bpy.context.view_layer.objects.active, 50); export("stone", True, False)
@job
def snowman():
    """1.55 m, faces -Y (towards +Z in Godot)"""
    for r, z, sq in ((.43, .36, .88), (.315, .90, .93), (.225, 1.32, .97)):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=32, radius=r, location=(0, 0, z)); bpy.context.object.scale.z = sq; bpy.ops.object.transform_apply(location=True, scale=True)
    bpy.ops.object.select_all(action="SELECT"); bpy.context.view_layer.objects.active = bpy.context.selected_objects[0]; bpy.ops.object.join(); o = bpy.context.object
    mod(o, "REMESH", mode="VOXEL", voxel_size=.022); mod(o, "SMOOTH", factor=.6, iterations=9)
    for v in o.data.vertices:
        c = v.co; k = .030 * n3(c.x, c.y, c.z, 3.2) + .012 * n3(c.x, c.y, c.z + 7, 9) + .004 * n3(c.x, c.y, c.z, 30); v.co += v.normal * k
        if c.z < .06: v.co.x *= 1.05; v.co.y *= 1.05
    mod(o, "DECIMATE", ratio=.45); o.data.materials.clear(); o.data.materials.append(mat("snow")); o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
    def surf(x, z, zc, r, sq): q = max(0, 1 - ((z - zc) / (r * sq)) ** 2 - (x / r) ** 2); return -r * math.sqrt(q)
    def coal(x, y, z, r, s):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=r, location=(x, y, z)); q = bpy.context.object
        for v in q.data.vertices: v.co *= 1 + .35 * n3(v.co.x * 60 + s, v.co.y * 60, v.co.z * 60)
        bpy.ops.object.transform_apply(location=True); q.data.materials.append(mat("coal")); q.data.polygons.foreach_set("use_smooth", [True] * len(q.data.polygons))
    for s in (-1, 1): coal(s * .078, surf(.078, 1.385, 1.32, .225, .97) - .004, 1.385, .024, s)
    for i in range(7): a = (i - 3) / 3; x = a * .105; z = 1.235 + .042 * a * a - .008; coal(x, surf(x, z, 1.32, .225, .97) - .001, z, .0125, i)
    for i in range(3): z = 1.02 - i * .13; coal(0, surf(0, z, .90, .315, .93) - .006, z, .024, 20 + i)
    P = [(.0, -.19, 1.325), (.004, -.26, 1.323), (.008, -.33, 1.316), (.006, -.40, 1.305), (0, -.45, 1.292)]; tube([Vector(P[0]).lerp(Vector(P[-1]), t) + Vector((.006 * math.sin(t * 5), 0, .008 * math.sin(t * 3))) for t in np.linspace(0, 1, 18)], [(.033 * (1 - t) ** .8 + .004) * (1 + .06 * math.sin(t * 55)) for t in np.linspace(0, 1, 18)], "carrot", 14)
    for s in (-1, 1):                                       # stick arms
        a = bez((s * .25, -.03, .98), (s * .42, -.06, 1.02), (s * .55, -.12, 1.10), (s * .66, -.16, 1.26), 10); tube([p + Vector((0, 0, .012 * n3(p.x * 9, s, 0))) for p in a], [.017 - .0008 * i for i in range(11)], "bark", 8)
        e = a[-1]
        for d in ((.09, -.02, .10), (.02, -.06, .13), (-.05, -.01, .11)): tube([e, e + Vector((s * d[0] * .5, d[1] * .5, d[2] * .55)), e + Vector((s * d[0], d[1], d[2]))], [.008, .006, .003], "bark", 6)
    # scarf: flattened wrap and two hanging ends with folds
    n, m = 90, 16
    def wrap(a, b):
        an = a * 2 * math.pi; ph = b * 2 * math.pi; R0 = .232 + .012 * math.sin(an * 3 + 1); z = 1.135 + .018 * math.sin(an * 2) - .02 * math.cos(an - 1.5 * math.pi)
        fold = 1 + .16 * math.sin(ph * 3 + an * 2); r = .040 * math.cos(ph) * fold; h = .062 * math.sin(ph) * fold; return ((R0 + r) * math.cos(an), (R0 + r) * math.sin(an), z + h)
    grid(n, m, wrap, "scarf")
    for k, (x0, l, tw) in enumerate(((.085, .40, .10), (.145, .30, -.12))):
        def tail(a, b, x0=x0, l=l, tw=tw):
            t = b; w = .125 * (1 + .1 * t); x = x0 + (a - .5) * w + tw * t * .4; z = 1.12 - t * l; zc, r, sq = (.90, .315, .93)
            y = surf(x, max(z, .75), zc, r, sq) - .030 - .016 * math.cos((a - .5) * 9) - .01 * math.sin(t * 9 + a * 3); y = min(y, -.24 + .02 * t); return (x, y - (.02 if k == 0 else .0), z)
        g = grid(10, 26, tail, "scarf", True); mod(g, "SOLIDIFY", thickness=.022, offset=0)
        for i in range(9): x = x0 + (i / 8 - .5) * .13 + tw * .4; p = Vector(tail(i / 8, 1)); tube([p, p + Vector((.004, -.004, -.03)), p + Vector((0, 0, -.062))], [.0075, .007, .004], "scarf", 6)
    # beanie with a turned-up cuff and pompom
    c = (0, .01, 1.45); lathe([(.198, -.035), (.214, -.03), (.220, .0), (.214, .032), (.198, .038)], "hatband", 72, c); lathe([(.200, .02), (.198, .06), (.180, .115), (.145, .165), (.095, .20), (.04, .216), (0, .218)], "hat", 72, c)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=5, radius=.066, location=(0, .01, 1.715)); q = bpy.context.object
    for v in q.data.vertices: d = v.co.normalized(); v.co *= 1 + .20 * n3(d.x * 9, d.y * 9, d.z * 9) + .10 * n3(d.x * 24, d.y * 24, d.z * 24)
    bpy.ops.object.transform_apply(location=True); q.data.materials.append(mat("hatband")); q.data.polygons.foreach_set("use_smooth", [True] * len(q.data.polygons))
    def heap(a, b): r = .34 + b * .42; an = a * 2 * math.pi; return (r * math.cos(an), r * math.sin(an), .13 * (1 - b) ** 1.2 * (1 + .5 * n3(math.cos(an) * 2, math.sin(an) * 2, 1)) - .015)
    grid(40, 8, heap, "snow", True)
    join("snowman"); export("snowman", True, False)

def ph(name, ratio, first=False):
    """a Poly Haven model, joined and thinned out for real-time use"""
    bpy.ops.import_scene.gltf(filepath=args[2 - 1] + "/ph/%s/%s.gltf" % (name, name)); os = sorted([o for o in bpy.context.scene.objects if o.type == "MESH"], key=lambda o: o.name)
    print("PARTS", [o.name for o in os])
    if first: os = os[:1]
    bpy.ops.object.select_all(action="DESELECT")
    for o in os: o.select_set(True)
    bpy.context.view_layer.objects.active = os[0]
    if len(os) > 1: bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); mod(o, "DECIMATE", ratio=ratio)
    for i, m in enumerate(o.data.materials): m.name = name + "_%d" % i
    for q in list(bpy.context.scene.objects):
        if q != o: bpy.data.objects.remove(q)
    return o
@job
def lantern(): ph("Lantern_01", .22); export("lantern", True, False)
@job
def broom(): ph("wooden_broom", .45); export("broom", True, False)

@job
def boot(): ph("rubber_boots", .5, True); export("boot", True, False)
@job
def duck(): ph("rubber_duck_toy", 1.); export("duck", True, False)
@job
def can(): ph("can_rusted", 1.); export("can", True, False)
@job
def clock(): ph("alarm_clock_01", .5); export("clock", True, False)
@job
def bucket(): ph("wooden_bucket_01", .8); export("bucket", True, False)
def fish(name, H, belly, snout, tail, dorsal):
    """1 m long, swims towards +X, back is +Z. H height, belly 0..1 position of the deepest point"""
    n, m = 60, 36
    def prof(t):
        a = (t / belly) ** snout if t < belly else 1 - ((t - belly) / (1 - belly)) ** 1.75 * .80
        return max(.004, H * .5 * math.sin(math.pi / 2 * min(1, a)) if t < belly else H * .5 * a)
    def body(a, b):
        an = a * 2 * math.pi; t = b * .86; r = prof(t / .86); w = r * (.52 + .10 * (1 - t)); c, s_ = math.cos(an), math.sin(an)
        return (.5 - t, w * c * (1 - .25 * max(0, -s_)), r * s_ * (1.0 if s_ > 0 else 1.06))
    grid(m, n, body, "fish_body", True)
    def fin(p, q, m_="fish_fin", seg=14):       # p, q: curves t->point (root, edge); slight wave for thickness
        def f(a, b): u = Vector(p(a)); v = Vector(q(a)); r = u.lerp(v, b); r.y += .006 * math.sin(a * 22) * b; return r
        g = grid(seg * 2, 8, f, m_); mod(g, "SOLIDIFY", thickness=.004, offset=0)
    r_ = prof(1)
    fin(lambda t: (-.345 - .01 * t, 0, r_ * (1 - 2 * t)), lambda t: (-.50 + .07 * math.sin(math.pi * t) ** 1.5, 0, tail * (1 - 2 * t)))
    for x0, x1, h in dorsal:
        fin(lambda t: (x0 + (x1 - x0) * t, 0, prof((.5 - (x0 + (x1 - x0) * t)) / .86) * .96), lambda t: (x0 + (x1 - x0) * t - .05 - .02 * t, 0, prof((.5 - (x0 + (x1 - x0) * t)) / .86) + h * math.sin(math.pi * (.12 + .80 * t)) ** .7))
    fin(lambda t: (-.16 - .11 * t, 0, -prof((.66 + .11 * t) / .86) * .96), lambda t: (-.20 - .12 * t, 0, -prof((.66 + .11 * t) / .86) - .09 * math.sin(math.pi * (.2 + .7 * t))))
    for s in (-1, 1):
        r = prof(.26 / .86); fin(lambda t: (.24 - .02 * t, s * r * .54, -r * (.25 + .20 * t)), lambda t: (.12 - .05 * t, s * (r * .54 + .05), -r * (.35 + .9 * t)))
        r2 = prof(.44 / .86); fin(lambda t: (.06 - .04 * t, s * r2 * .22, -r2 * .97), lambda t: (-.02 - .05 * t, s * (r2 * .22 + .035), -r2 * 1.0 - .055 * (1 - .4 * t)))
        t = .095; r3 = prof(t / .86); 
        for rad, mm in ((.021, "fish_eye"), (.0135, "coal")):
            bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=rad, location=(.5 - t, s * (r3 * .52 + (0 if mm == "fish_eye" else .010)), r3 * .28)); q = bpy.context.object; bpy.ops.object.transform_apply(location=True); q.data.materials.append(mat(mm)); q.data.polygons.foreach_set("use_smooth", [True] * len(q.data.polygons))
    join(name); export(name, True, False)
@job
def fish_trout(): fish("fish_trout", .22, .36, .62, .115, [(.03, -.10, .075), (-.24, -.27, .025)])
@job
def fish_perch(): fish("fish_perch", .32, .34, .70, .12, [(.17, -.04, .11), (-.08, -.23, .07)])
@job
def fish_pike(): fish("fish_pike", .15, .50, .42, .11, [(-.18, -.30, .085)])
@job
def hole():
    """ice hole, radius 0.42: glassy wall and a rim of slush and ice chips"""
    def wall(a, b): an = a * 2 * math.pi; r = .42 * (1 + .025 * math.sin(an * 5) + .015 * math.sin(an * 11)) + .012 * n3(math.cos(an) * 6, math.sin(an) * 6, b * 5); return (r * math.cos(an), r * math.sin(an), .012 - b * .42)
    grid(90, 12, wall, "icewall")
    def rim(a, b):
        an = a * 2 * math.pi; c, s = math.cos(an), math.sin(an); r = .405 + b * .40; k = math.sin(math.pi * min(1, b * 1.0) ** .55) if 0 < b < 1 else 0
        z = .085 * k * (1 + .7 * n3(c * 2, s * 2, 3) + .55 * n3(c * r * 9, s * r * 9, 1) + .3 * n3(c * r * 24, s * r * 24, 1)); return (r * c, r * s, max(-.01, z) - (.02 if b in (0., 1.) else 0))
    grid(150, 22, rim, "snow", True)
    R = random.Random(3)
    for i in range(26):
        a = R.uniform(0, 6.28); r = .47 + abs(R.gauss(0, .16)); s = R.uniform(.015, .05); o = box((r * math.cos(a), r * math.sin(a), .045 + s * .3), (s * 2, s * 1.3, s), "icicle", s * .2, rot=("Z", R.uniform(0, 3)), seg=1)
        for v in o.data.vertices: v.co += Vector((n3(v.co.x * 40, v.co.y * 40, i), n3(v.co.y * 40, i, v.co.x * 40), 0)) * s * .7
    join("hole"); export("hole", True, False)

for k, f in JOBS.items():
    if ONLY and k not in ONLY: continue
    reset(); f()
