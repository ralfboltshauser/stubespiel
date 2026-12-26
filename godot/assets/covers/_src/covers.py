"""The game covers of the menu: small toy scenes, all modelled here, rendered with Cycles.
usage: Blender -b -P covers.py -- <out dir> <samples> [names...]"""
import bpy, bmesh, sys, os, math, random
from mathutils import Vector, Matrix, noise
args = sys.argv[sys.argv.index("--") + 1:]
OUT, SAMPLES, ONLY = args[0], int(args[1]), args[2:]
JOBS = {}
def job(bg):
    def d(f): JOBS[f.__name__] = (f, bg); return f
    return d
def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c) + (1,)
def mat(h, rough=.38, metal=0., coat=.35, sss=0., glass=False):
    n = f"{h}{rough}{metal}{coat}{sss}{glass}"
    if n in bpy.data.materials: return bpy.data.materials[n]
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"].inputs
    b["Base Color"].default_value = lin(h); b["Roughness"].default_value = rough; b["Metallic"].default_value = metal
    b["Clearcoat"].default_value = coat; b["Clearcoat Roughness"].default_value = .15
    if sss: b["Subsurface"].default_value = sss; b["Subsurface Color"].default_value = lin(h); b["Subsurface Radius"].default_value = (.3, .3, .35)
    if glass: b["Transmission"].default_value = 1; b["IOR"].default_value = 1.08
    return m
snow = lambda: mat("#f4f7ff", .75, coat=0, sss=.35)
def fin(o, m, smooth=True):
    o.data.materials.clear(); o.data.materials.append(m)
    if smooth: o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
    return o
def new(name, v, f, m, smooth=True):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(p) for p in v], [], f); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); return fin(o, m, smooth)
def mod(o, kind, **k):
    m = o.modifiers.new(kind, kind)
    for a, b in k.items(): setattr(m, a, b)
    return o
def sph(at, r, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32, location=at, rotation=rot); o = bpy.context.object
    o.scale = r if isinstance(r, tuple) else (r, r, r); return fin(o, m)
def torus(at, R, r, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=96, minor_segments=24, location=at, rotation=rot); return fin(bpy.context.object, m)
def cyl(at, r, h, m, rot=(0, 0, 0), bev=.03, n=64):
    bpy.ops.mesh.primitive_cylinder_add(vertices=n, radius=r, depth=h, location=at, rotation=rot); o = fin(bpy.context.object, m, False)
    mod(o, "BEVEL", width=bev, segments=4, limit_method="ANGLE"); return o
def box(at, s, m, rot=(0, 0, 0), bev=.06):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at, rotation=rot); o = bpy.context.object; o.scale = s
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True); fin(o, m, False)
    return mod(o, "BEVEL", width=bev, segments=6)
def lathe(prof, m, at=(0, 0, 0), n=96):
    v = [(r * math.cos(2 * math.pi * j / n), r * math.sin(2 * math.pi * j / n), z) for r, z in prof for j in range(n)]
    f = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(len(prof) - 1) for j in range(n)]
    o = new("l", v, f, m); o.location = at; return o
def extrude(pts, d, m, at=(0, 0, 0), rot=(0, 0, 0), bev=.07):
    """An outline in x/z, thickness along y."""
    n = len(pts); v = [(x, -d / 2, z) for x, z in pts] + [(x, d / 2, z) for x, z in pts]
    f = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    o = new("e", v, f, m, False); o.location = at; o.rotation_euler = rot
    return mod(o, "BEVEL", width=bev, segments=6, limit_method="ANGLE")
def tube(pts, r, m, res=16):
    c = bpy.data.curves.new("t", "CURVE"); c.dimensions = "3D"; c.bevel_depth = r; c.bevel_resolution = 8; c.use_fill_caps = True; c.resolution_u = res
    s = c.splines.new("BEZIER"); s.bezier_points.add(len(pts) - 1)
    for p, q in zip(s.bezier_points, pts): p.co = q; p.handle_left_type = p.handle_right_type = "AUTO"
    o = bpy.data.objects.new("t", c); bpy.context.collection.objects.link(o); c.materials.append(m); return o
def group(objs, at=(0, 0, 0), rot=(0, 0, 0), s=1.):
    e = bpy.data.objects.new("g", None); bpy.context.collection.objects.link(e)
    for o in objs: o.parent = o.parent or e
    e.location = at; e.rotation_euler = rot; e.scale = (s, s, s); return e
R = math.radians


def stage(bg, ground=True):
    prof = [(-6, 0)] + [(3 + 3 * math.sin(a), 3 - 3 * math.cos(a)) for a in [i * math.pi / 32 for i in range(17)]] + [(6, 14)]
    new("sweep", [(x, y, z - .06) for y, z in prof for x in (-16, 16)], [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(len(prof) - 1)], mat(bg, .8, coat=0))
    if ground:
        n = 90; v = []
        for j in range(n):
            for i in range(n):
                x, y = -4 + 8 * i / (n - 1), -5.4 + 7.6 * j / (n - 1); d = math.hypot(x * .8, y * 1.15 + .2)
                v.append((x, y, .10 * noise.noise(Vector((x * .8, y * .8, 3))) - max(0, d - 1.5) ** 2 * .10 + max(0, -y - 1.6) * .0))
        new("snow", v, [(j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i) for j in range(n - 1) for i in range(n - 1)], snow())
    rnd = random.Random(4)
    for _ in range(46):
        p = (rnd.uniform(-2.2, 2.2), rnd.uniform(-2.5, 2.5), rnd.uniform(.4, 3.6)); r = rnd.uniform(.014, .034)
        if abs(p[0]) > .9 or p[2] > 2.3: sph(p, r, mat("#ffffff", .6, coat=0))
def light(at, size, watt, col, look=(0, 0, 1)):
    l = bpy.data.lights.new("a", "AREA"); l.size = size; l.energy = watt; l.color = lin(col)[:3]
    o = bpy.data.objects.new("a", l); o.location = at; o.rotation_euler = (Vector(look) - Vector(at)).to_track_quat("-Z", "Y").to_euler(); bpy.context.collection.objects.link(o)


@job("#a8324a")
def wer_isch_s():
    felt, band = mat("#4a3226", .8, coat=0), mat("#f2b13c", .5)
    sph((0, 0, .85), (.98, .92, .9), snow())
    lathe([(0, .98), (.40, .97), (.55, .90), (.60, .78), (.64, .2), (.68, .06), (.95, .0), (1.16, .06), (1.19, .10), (1.15, .13), (.95, .06), (.70, .10), (.0, .1)], felt, (0, 0, 1.42)).rotation_euler = (R(-9), R(5), 0)
    lathe([(.60, .09), (.695, .10), (.675, .30), (.60, .30)], band, (0, 0, 1.42)).rotation_euler = (R(-9), R(5), 0)
    sph((-.36, -.80, 1.06), (.15, .09, .19), mat("#15161c", .12, coat=1)); sph((-.40, -.885, 1.13), .04, mat("#ffffff", .3))
    tube([(-.40, -.93, .60), (-.2, -1.0, .72), (0, -.98, .66), (.2, -1.0, .72), (.40, -.93, .60)], .085, felt)
    bpy.ops.mesh.primitive_cone_add(vertices=48, radius1=.11, radius2=.012, depth=.52, location=(-.02, -1.12, .90), rotation=(R(98), 0, 0)); fin(bpy.context.object, mat("#f07a2e", .5))
    c = Vector((.52, -1.45, 1.02)); gold = mat("#f3b43f", .22, 1.)
    torus(c, .47, .062, gold, (R(84), 0, R(10)))
    sph(c + Vector((0, .05, 0)), (.44, .03, .44), mat("#e8f3ff", .3, coat=1), (0, 0, R(10)))
    sph(c + Vector((-.02, .0, .02)), (.23, .05, .29), mat("#15161c", .1, coat=1), (0, 0, R(10))); sph(c + Vector((-.09, -.06, .13)), (.065, .03, .065), mat("#ffffff", .3))
    d = Vector((.55, -.1, -.83)).normalized(); a = c + d * .52; b = c + d * 1.22
    tube([a, a.lerp(b, .5), b], .085, mat("#7a3f22", .35, coat=.8))


def sheep(at, yaw, s, wool="#fbf6ec", face="#2c2a35", scarf=None):
    rnd = random.Random(7); w = mat(wool, .9, coat=0, sss=.2); k = mat(face, .45); o = [sph((0, 0, .92), (.80, .62, .56), w)]
    for i in range(70):
        z = 1 - 2 * (i + .5) / 70; r = math.sqrt(1 - z * z); a = i * 2.39996
        o.append(sph((.80 * r * math.cos(a), .62 * r * math.sin(a), .92 + .56 * z), .20 * rnd.uniform(.85, 1.15), w))
    for x in (-.42, .42):
        for y in (-.26, .26): o.append(cyl((x, y, .22), .095, .5, k))
    h = Vector((-.62, -.56, 1.16)); o.append(sph(h, (.32, .36, .40), k, (R(14), 0, R(-18))))
    for i in range(9): a = i * .7; o.append(sph(h + Vector((.17 * math.cos(a), .04 + .13 * math.sin(a), .36 + .05 * (i % 2))), .15, w))
    for q in (-1, 1):
        o.append(sph(h + Vector((q * .37, .04, .12)), (.20, .06, .10), k, (0, R(q * 24), 0)))
        o.append(sph(h + Vector((q * .13 - .08, -.305, .10)), .098, mat("#ffffff", .25))); o.append(sph(h + Vector((q * .13 - .085, -.385, .095)), .046, mat("#0c0c12", .1, coat=1)))
    o.append(sph(h + Vector((-.10, -.33, -.15)), (.12, .08, .09), mat("#e99aa5", .5)))
    if scarf: t = torus(h + Vector((.16, .20, -.28)), .34, .10, mat(scarf, .9, coat=0), (R(24), R(26), 0)); o.append(t)
    return group(o, at, (0, 0, R(yaw)), s)
@job("#2f7fc4")
def herdentrieb():
    sheep((.22, -.55, .0), 8, 1.02, scarf="#e8453c"); sheep((-.85, 1.35, .1), -22, .9, scarf="#f2b13c"); sheep((1.25, 1.75, .1), 24, .86, wool="#5a5563", scarf="#57c08a")


@job("#ee8434")
def kritzelpost():
    cream, line = mat("#fff6e3", .7, coat=0), mat("#e7d3b0", .7, coat=0); o = [box((0, 0, 0), (2.05, .16, 1.42), cream)]
    o.append(extrude([(-.98, .70), (.98, .70), (.10, -.10), (-.10, -.10)], .07, mat("#fffaf0", .7, coat=0), (0, -.11, 0), bev=.03))
    for q in (-1, 1): o.append(tube([(q * .97, -.10, -.66), (q * .50, -.10, -.26), (q * .22, -.10, -.03)], .014, line))
    red = mat("#d8312f", .28, coat=.8); o.append(cyl((0, -.17, -.06), .25, .09, red, (R(90), 0, 0), .035))
    o += [sph((q * .062, -.235, -.03), (.085, .04, .085), mat("#ff6a5c", .3, coat=.8)) for q in (-1, 1)] + [extrude([(-.135, .0), (.135, .0), (0, -.155)], .05, mat("#ff6a5c", .3, coat=.8), (0, -.225, -.055), bev=.018)]
    group(o, (-.12, .15, .98), (R(-8), R(-9), R(10)))
    o = [cyl((0, 0, 0), .19, 1.75, mat("#ffc933", .3, coat=.8), bev=.02, n=6), cyl((0, 0, .95), .195, .18, mat("#c9d2de", .2, 1.), bev=.02), cyl((0, 0, 1.14), .18, .26, mat("#ff8fa3", .6), bev=.07)]
    bpy.ops.mesh.primitive_cone_add(vertices=48, radius1=.19, radius2=.05, depth=.40, location=(0, 0, -1.07), rotation=(R(180), 0, 0)); o.append(fin(bpy.context.object, mat("#f3d3a4", .7, coat=0)))
    bpy.ops.mesh.primitive_cone_add(vertices=48, radius1=.055, radius2=.004, depth=.13, location=(0, 0, -1.325), rotation=(R(180), 0, 0)); o.append(fin(bpy.context.object, mat("#2a3553", .4)))
    group(o, (.62, -.85, 1.12), (R(10), R(28), 0), .98)
    tube([(-1.25, -1.25, .10), (-1.0, -1.42, .10), (-.8, -1.2, .10), (-.55, -1.42, .10), (-.32, -1.2, .10), (-.05, -1.38, .09)], .035, mat("#2a3553", .5))


@job("#57b7e6")
def eisstock():
    ice = mat("#dff3ff", .12, coat=1)
    for r, h, z in ((3.4, "#dff3ff", 0), (2.15, "#2f6fd6", .012), (1.62, "#eef8ff", .024), (1.12, "#e8413c", .036)): cyl((0, .1, z - .05), r, .1, mat(h, .14, coat=1), bev=.004, n=160)
    g = mat("#59657c", .25, coat=1); lathe([(0, 0), (.62, 0), (.80, .08), (.97, .26), (1.0, .37), (.97, .48), (.80, .64), (.55, .70), (0, .70)], g, (0, -.1, .05))
    lathe([(.985, -.075), (1.013, -.06), (1.013, .06), (.985, .075)], mat("#f7f3ea", .3), (0, -.1, .42))
    red = mat("#ee4438", .22, coat=1); cyl((0, -.1, .78), .40, .12, red, bev=.05)
    tube([(.0, -.1, .8), (.0, -.1, 1.10), (-.14, -.12, 1.27), (-.42, -.2, 1.30), (-.72, -.3, 1.27)], .115, red)


@job("#159a9c")
def eisfischen():
    torus((0, -.2, .02), 1.02, .20, snow()); cyl((0, -.2, .02), 1.0, .05, mat("#0b4a6e", .05, coat=1)); torus((0, -.2, .05), .55, .025, mat("#bfeaff", .1)); torus((0, -.2, .05), .78, .018, mat("#7fcdf0", .1))
    org, pale, fins = mat("#ff8a2b", .22, coat=1), mat("#ffe2ae", .3, coat=.6), mat("#f4572f", .3, coat=.6)
    n, k = 60, 48; v = []
    for i in range(n):
        t = i / (n - 1); r = .47 * math.sin(math.pi * min(1, t * .93 + .035)) ** .72 * (1 - .52 * t ** 2.2); a = 1.05 - t * 1.75; x = -.95 + 1.9 * t; z = -.9 * (t - .42) ** 2
        for j in range(k): b = 2 * math.pi * j / k; v.append((x, r * .60 * math.cos(b), z + r * math.sin(b)))
    o = [new("fish", v, [(i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j) for i in range(n - 1) for j in range(k)] + [tuple(range(k)), tuple(range((n - 1) * k, n * k))], org)]
    o[0].data.materials.append(pale)
    for p in o[0].data.polygons: p.material_index = 1 if p.normal.z < -.45 and p.center.x < .62 else 0
    o += [extrude([(0, .07), (.30, .42), (.52, .50), (.40, .04), (.50, -.42), (.28, -.36), (0, -.07)], .09, fins, (.88, 0, -.26), (0, R(22), 0), .04), extrude([(-.34, 0), (-.10, .33), (.22, .30), (.36, 0)], .08, fins, (-.02, 0, .34), (0, R(6), 0), .035)]
    for q in (-1, 1): o += [sph((-.60, q * .20, .03), .118, mat("#ffffff", .2)), sph((-.625, q * .295, .035), .062, mat("#0c0c12", .08, coat=1)), extrude([(0, .1), (.36, -.06), (.30, -.26), (0, -.1)], .05, fins, (-.18, q * .29, -.14), (R(q * -24), 0, 0), .02)]
    o.append(sph((-.93, 0, -.17), (.05, .10, .05), mat("#b63a1e", .5))); group(o, (-.02, -.25, 1.32), (0, R(38), R(14)), 1.06)
    rnd = random.Random(2)
    for i in range(26): a = rnd.uniform(0, 6.28); d = rnd.uniform(.3, .95); sph((d * math.cos(a), -.2 + d * math.sin(a), rnd.uniform(.1, .75) * (1.2 - d)), rnd.uniform(.025, .07), mat("#cdeeff", .05, coat=1))
    b = Vector((1.12, -1.25, .30)); sph(b, .27, mat("#f7f3ea", .25, coat=1)); sph(b + Vector((0, 0, .012)), (.274, .274, .27), mat("#ea3f36", .2, coat=1)).data.transform(Matrix.Translation((0, 0, 0)))
    c = bpy.context.object; me = c.data
    for p in reversed(me.vertices): p.co.z = max(p.co.z, .0)
    cyl(b + Vector((0, 0, .36)), .035, .25, mat("#ea3f36", .3), bev=.015)


@job("#2f9e6b")
def hoeher_tiefer():
    A = [(-.30, -.95), (.30, -.95), (.30, .10), (.70, .10), (0, .98), (-.70, .10), (-.30, .10)]
    extrude(A, .52, mat("#ffcb3a", .22, coat=1), (-.55, .25, 1.35), (R(-4), R(-5), R(20)), .11)
    extrude([(x, -z) for x, z in A][::-1], .52, mat("#ff5d4b", .22, coat=1), (.72, -.55, .84), (R(-4), R(6), R(-14)), .11).scale = (.82, .82, .82)


def mask(h, happy, at, rot, s):
    n, k = 72, 60; v = []; m = mat(h, .2, coat=1)
    for j in range(k):
        for i in range(n):
            x = -1 + 2 * i / (n - 1); z = -1 + 2 * j / (k - 1); w = .86 * (1 - .20 * max(0, -z) ** 2.2 - .04 * z * z); ux = x * math.sqrt(max(0, 1 - .5 * z * z)); uz = z * math.sqrt(max(0, 1 - .5 * x * x))
            y = -.62 * math.sqrt(max(0, 1 - .80 * (ux * ux + uz * uz))) - .16 * math.exp(-((x / .15) ** 2 + ((z + .02) / .26) ** 2)); v.append((ux * w, y, uz * 1.08))
    o = new("mask", v, [(j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i) for j in range(k - 1) for i in range(n - 1)], m)
    mod(o, "SOLIDIFY", thickness=.09, offset=1); mod(o, "SUBSURF", levels=1, render_levels=1); cut = []
    q = 1 if happy else -1
    for e in (-1, 1):
        pts = [(e * .36 + .21 * math.cos(a), .24 + (.17 * math.sin(a) if q * math.sin(a) > 0 else .02 * math.sin(a)) + (0 if happy else .10 - .28 * abs(e * .36 + .21 * math.cos(a)) + .06)) for a in [2 * math.pi * i / 28 for i in range(28)]]; cut.append(extrude(pts, 2, m, (0, -.6, 0), bev=0.001))
    top = [(-.46 + .92 * i / 20) for i in range(21)]; f = lambda x, d: (-.34 if happy else -.62) + q * (d * (x / .46) ** 2)
    cut.append(extrude([(x, f(x, .16)) for x in top] + [(x, f(x, .16) - q * .27 * (1 - (x / .47) ** 2) - .002) for x in top[::-1]], 2, m, (0, -.6, 0), bev=0.001))
    for c in cut:
        bm = bmesh.new(); bm.from_mesh(c.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(c.data); bm.free()
        c.modifiers.clear(); c.hide_render = True; c.display_type = "WIRE"; b = o.modifiers.new("b", "BOOLEAN"); b.object = c; b.operation = "DIFFERENCE"; b.solver = "EXACT"
    ck = [sph((e * .50, -.50, -.13), (.13, .05, .10), mat("#ff8d7a" if happy else "#8fb8ff", .4), (0, 0, R(e * 34))) for e in (-1, 1)]
    back = sph((0, .06, 0), (.70, .30, .9), mat("#22143a", .9, coat=0)); return group([o, back] + cut + ck, at, rot, s)
@job("#7a45c9")
def bluff():
    mask("#5b8df0", False, (.66, .55, 1.50), (R(-8), R(13), R(-16)), .86); mask("#ffd23e", True, (-.38, -.55, 1.05), (R(-8), R(-9), R(12)), .97)


@job("#33418f")
def schwindler():
    sph((0, 0, .85), (.98, .92, .9), snow())
    dark, red = mat("#1d1f33", .3, coat=1), mat("#e8413c", .7, coat=0)
    # the mask of a thief, tied at the back
    lathe([(.985, -.20), (1.02, -.17), (1.03, 0), (1.02, .17), (.985, .20)], dark, (0, 0, 1.10)).scale = (.97, .93, 1)
    for q in (-1, 1): sph((q * .36, -.90, 1.11), (.20, .10, .15), mat("#ffffff", .25, coat=.6)); sph((q * .36 + .10, -.985, 1.11), (.085, .05, .10), mat("#101018", .1, coat=1))
    bpy.ops.mesh.primitive_cone_add(vertices=48, radius1=.12, radius2=.012, depth=.60, location=(.0, -1.18, .84), rotation=(R(97), 0, 0)); fin(bpy.context.object, mat("#f07a2e", .5))
    tube([(-.34, -.90, .50), (-.10, -.97, .44), (.16, -.96, .47), (.42, -.86, .62)], .045, mat("#2a2430", .4))
    cap = [(1.02 * math.cos(a), .62 * math.sin(a)) for a in [i * math.pi / 40 for i in range(21)]]
    lathe(cap, red, (0, .02, 1.36)).rotation_euler = (R(-7), R(8), 0); torus((0, .02, 1.38), .96, .13, snow(), (R(-7), R(8), 0)); sph((.10, .02, 2.08), .20, snow())


@job("#e2a92f")
def schoggi():
    cup, choc = mat("#e8413c", .22, coat=1), mat("#5a2c18", .16, coat=1); g = []
    g.append(lathe([(0, 0), (.62, 0), (.74, .06), (.86, .40), (.90, 1.12), (.93, 1.20), (.88, 1.22), (.83, 1.14), (.80, .5), (.0, .4)], cup)); g.append(cyl((0, 0, 1.06), .835, .05, choc))
    g.append(tube([(.84, 0, .98), (1.18, 0, 1.0), (1.30, 0, .66), (1.12, 0, .34), (.80, 0, .32)], .105, cup))
    w = mat("#fffaf2", .7, coat=0, sss=.3)
    for x, y, r in ((-.28, -.30, 20), (.22, -.42, -28), (.05, .10, 50), (-.42, .20, 8)): g.append(cyl((x, y, 1.17), .185, .24, w, (R(16), R(r * .4), R(r)), .06))
    for i in range(5): a = i * 2 * math.pi / 5; g.append(sph((.16 * math.cos(a) - .02, -.885, .60 + .16 * math.sin(a)), (.085, .04, .085), snow()))
    g.append(sph((-.02, -.89, .60), (.10, .05, .10), mat("#ffcb3a", .4)))
    # the wave that jumps over the rim
    g.append(tube([(-.58, -.35, 1.05), (-.76, -.48, 1.46), (-1.02, -.58, 1.52), (-1.16, -.64, 1.22)], .155, choc))
    for x, z, r in ((-1.16, .92, .13), (-1.02, 1.86, .10), (-1.34, 1.62, .08), (-.70, 1.92, .07)): g.append(sph((x, -.66, z), (r, r, r * 1.25), choc))
    group(g, (.26, -.35, .12), (R(3), R(-13), R(-10)), 1.0)
    cyl((-.92, -1.15, .07), .34, .05, choc, bev=.02).scale = (1.2, .8, 1)


@job("#d4527f")
def rueckwaerts():
    # an alphorn that ends where it began, and notes flying into it
    wood, band = mat("#b9743a", .35, coat=.8), mat("#f3b43f", .25, 1.)
    n, k = 90, 40; v = []; path = []
    for i in range(n): t = i / (n - 1); a = R(205 - 330 * t); path.append((Vector((.92 * math.cos(a), -.25 - .55 * t, 1.18 + .82 * math.sin(a))), .075 + .10 * t + .40 * max(0, t - .72) ** 1.55 * 3.1))
    for i, (p, r) in enumerate(path):
        d = (path[min(n - 1, i + 1)][0] - path[max(0, i - 1)][0]).normalized(); q = d.to_track_quat("Z", "Y")
        for j in range(k): b = 2 * math.pi * j / k; v.append(p + q @ Vector((r * math.cos(b), r * math.sin(b), 0)))
    h = new("horn", v, [(i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j) for i in range(n - 1) for j in range(k)], wood); mod(h, "SOLIDIFY", thickness=.045, offset=0)
    for i in (3, 30, 52): p, r = path[i]; d = (path[i + 1][0] - path[i - 1][0]).normalized(); torus(p, r + .012, .035, band, d.to_track_quat("Z", "Y").to_euler())
    def note(at, h, s, rot): m = mat(h, .22, coat=1); group([sph((0, 0, 0), (.20, .13, .155), m, (0, R(-20), 0)), cyl((.165, 0, .36), .035, .72, m, bev=.01), tube([(.165, 0, .70), (.32, 0, .60), (.40, 0, .40)], .045, m)], at, (0, R(rot), 0), s)
    note((-1.22, -.9, 1.35), "#ffcb3a", 1.05, -14); note((-.05, -.6, 1.02), "#e8413c", .95, 12); note((1.18, -.6, 1.95), "#f7f3ea", .85, 16)


@job("#1f86ad")
def schlitteln():
    # a snowman on a sledge, going downhill to the right at full speed
    red, wood, iron, coal = mat("#e8413c", .6, coat=.1), mat("#c4803f", .4, coat=.6), mat("#4a5266", .25, 1.), mat("#1d1f33", .3)
    g = []
    for q in (-1, 1):
        g.append(tube([(-1.15, q * .42, .10), (.75, q * .42, .10), (1.12, q * .42, .20), (1.30, q * .42, .52), (1.20, q * .42, .80)], .055, iron))
        for x in (-.75, .0, .7): g.append(box((x, q * .42, .27), (.10, .09, .34), wood, bev=.02))
    for i in range(5): g.append(box((-.12, -.44 + i * .22, .47), (2.0, .17, .08), red if i % 2 else wood, bev=.025))
    g += [sph((-.25, 0, .98), (.60, .58, .54), snow()), sph((-.12, 0, 1.74), (.44, .43, .42), snow())]
    g.append(torus((-.16, 0, 1.38), .36, .115, red, (0, R(8), 0)))
    g.append(tube([(-.45, -.22, 1.42), (-.90, -.30, 1.62), (-1.25, -.26, 1.50), (-1.62, -.30, 1.74)], .10, red))
    cap = [(.445 * math.cos(a), .40 * math.sin(a)) for a in [i * math.pi / 40 for i in range(21)]]
    g.append(lathe(cap, red, (-.17, 0, 1.90))); g[-1].rotation_euler = (0, R(-14), 0); g.append(torus((-.17, 0, 1.91), .425, .075, snow(), (0, R(-14), 0))); g.append(sph((-.30, 0, 2.36), .13, snow()))
    for x, y in ((.12, -.36), (.27, -.16)): g.append(sph((x, y, 1.82), (.055, .05, .07), coal))
    bpy.ops.mesh.primitive_cone_add(vertices=48, radius1=.085, radius2=.01, depth=.46, location=(.42, -.34, 1.70), rotation=(R(90), 0, R(52))); fin(bpy.context.object, mat("#f07a2e", .5)); g.append(bpy.context.object)
    g.append(tube([(.02, -.41, 1.58), (.14, -.41, 1.53), (.25, -.31, 1.57)], .026, coal))
    for q in (-1, 1): g.append(tube([(.12, q * .46, 1.12), (.55, q * .56, 1.40), (.86, q * .60, 1.86)], .045, mat("#6b4427", .7)))
    group(g, (.02, -.2, .22), (0, R(17), R(-24)), .84)
    # the snow it throws up
    for x, z, r in ((-1.30, .34, .30), (-1.62, .62, .20), (-1.05, .20, .24), (-1.50, .22, .22), (-1.80, .98, .12), (-1.42, .98, .10), (1.50, .16, .20), (1.30, .12, .16)): sph((x, -.75, z), r, snow())
    sph((-.2, .2, -2.72), (6.0, 3.4, 2.9), snow())


@job("#28407f")
def skispringen():
    # a snowman in full flight over its skis
    red, ski, coal = mat("#ffb52e", .6, coat=.1), mat("#e8413c", .2, coat=1), mat("#1d1f33", .3)
    g = []
    for q in (-1, 1):
        g.append(box((.05, q * .34, 0), (2.9, .20, .05), ski, (0, 0, R(q * 9)), .02))
        g.append(tube([(1.42, q * .56, 0), (1.62, q * .59, .05), (1.76, q * .61, .20)], .07, ski))
    g += [sph((-.25, 0, .50), (.58, .52, .50), snow()), sph((.42, 0, .98), (.42, .41, .40), snow())]
    g.append(torus((.12, 0, .76), .35, .11, red, (0, R(48), 0)))
    g.append(tube([(-.10, -.30, .98), (-.55, -.34, 1.30), (-.92, -.30, 1.24), (-1.32, -.34, 1.50)], .10, red))
    cap = [(.43 * math.cos(a), .40 * math.sin(a)) for a in [i * math.pi / 40 for i in range(21)]]
    g.append(lathe(cap, red, (.38, 0, 1.12))); g[-1].rotation_euler = (0, R(-10), 0); g.append(torus((.38, 0, 1.13), .41, .075, snow(), (0, R(-10), 0))); g.append(sph((.27, 0, 1.58), .13, snow()))
    for x, y in ((.66, -.34), (.79, -.14)): g.append(sph((x, y, 1.04), (.055, .05, .07), coal))
    bpy.ops.mesh.primitive_cone_add(vertices=48, radius1=.085, radius2=.01, depth=.46, location=(.93, -.32, .92), rotation=(R(90), 0, R(52))); fin(bpy.context.object, mat("#f07a2e", .5)); g.append(bpy.context.object)
    g.append(tube([(.55, -.39, .82), (.67, -.38, .77), (.78, -.28, .81)], .026, coal))
    for q in (-1, 1): g.append(tube([(-.25, q * .46, .62), (-.70, q * .72, .66), (-1.12, q * .86, .82)], .045, mat("#6b4427", .7)))
    group(g, (-.02, -.3, 1.02), (0, R(-16), R(-24)), .86)
    sph((-.2, .6, -2.95), (6.0, 3.4, 2.9), snow())
    for x, z, r in ((-1.45, .12, .22), (-1.15, .06, .15), (1.35, .08, .18)): sph((x, -.9, z), r, snow())


@job("#a8372f")
def chilbi():
    # a tower of tins and the snowball that hits it
    tin = mat("#dfe6ee", .22, 1.); cols = ["#e8413c", "#ffcb3a", "#2f8f5b", "#3f8de8", "#f7f3ea", "#d4527f"]
    def can(at, i, rot=(0, 0, 0)):
        c = [cyl((0, 0, .0), .30, .60, mat(cols[i % 6], .3, coat=1), bev=.02), cyl((0, 0, .305), .305, .05, tin, bev=.02), cyl((0, 0, -.305), .305, .05, tin, bev=.02), torus((0, 0, .33), .265, .022, tin)]
        c.append(sph((0, -.29, 0), (.13, .035, .13), snow())); group(c, at, tuple(R(a) for a in rot), 1.)
    box((0, 0, .16), (3.6, 1.1, .20), mat("#8a5527", .5, coat=.4)); box((0, -.02, .30), (3.66, 1.16, .09), snow(), bev=.04)
    for i, x in enumerate((-.96, -.32, .32, .96)): can((x, 0, .67), i, (0, 0, i * 7))
    for i, x in enumerate((-.66, -.02)): can((x, 0, 1.34), i + 4, (0, 0, -8 + i * 9))
    can((.82, -.15, 1.52), 2, (0, 38, 0)); can((.42, -.2, 2.28), 3, (10, -52, 0)); can((1.28, -.3, 2.24), 1, (0, 70, 20))
    sph((.02, -.75, 1.80), .33, snow())
    for a in range(9): b = a * .7; sph((.02 + .52 * math.cos(b) * (1 + .2 * (a % 3)), -.8, 1.80 + .48 * math.sin(b) * (1 + .15 * (a % 2))), .05 + .025 * (a % 3), snow())


def cone(at, r1, r2, h, m, rot=(0, 0, 0), n=48):
    bpy.ops.mesh.primitive_cone_add(vertices=n, radius1=r1, radius2=r2, depth=h, location=at, rotation=rot); return fin(bpy.context.object, m)
def man(at, col, s=1., turn=0, lean=0, face="smile", arms=(20, 20), roll=0):
    """The snowman of the TV games, feet at `at`, looking at us."""
    red, coal, wood = mat(col, .6, coat=.1), mat("#1d1f33", .3), mat("#6b4427", .7)
    g = [sph((0, 0, .50), (.56, .54, .52), snow()), sph((0, 0, 1.16), (.41, .40, .40), snow()), torus((0, 0, .90), .33, .10, red), tube([(.18, -.30, .90), (.26, -.50, .66), (.22, -.55, .42)], .095, red)]
    g += [lathe([(.42 * math.cos(a), .40 * math.sin(a)) for a in [i * math.pi / 40 for i in range(21)]], red, (0, 0, 1.30)), torus((0, 0, 1.31), .40, .075, snow()), sph((0, 0, 1.75), .12, snow())]
    for q in (-1, 1): g.append(sph((q * .15, -.37, 1.20), (.05, .035, .062) if face != "wow" else (.075, .04, .085), coal))
    g.append(cone((.02, -.58, 1.09), .075, .01, .42, mat("#f07a2e", .5), (R(90), 0, R(6))))
    if face == "smile": g.append(tube([(-.15, -.375, 1.02), (0, -.40, .965), (.15, -.375, 1.02)], .024, coal))
    else: g.append(sph((0, -.375, .97), (.07, .03, .085), coal))
    for q, a in zip((-1, 1), arms): g.append(tube([(q * .48, 0, .62), (q * (.48 + .30 * math.cos(R(a))), -.05, .62 + .30 * math.sin(R(a))), (q * (.48 + .62 * math.cos(R(a + 12))), -.10, .62 + .62 * math.sin(R(a + 12)))], .042, wood))
    for z in (.72, .50): g.append(sph((0, -.53, z), .045, coal))
    return group(g, at, (R(lean), R(roll), R(turn)), s)
def glow(h, k=4.):
    m = mat(h, .5, coat=0); b = m.node_tree.nodes["Principled BSDF"].inputs; b["Emission"].default_value = lin(h); b["Emission Strength"].default_value = k; return m
def flakes(c, rad, n, seed=3):
    r = random.Random(seed)
    for i in range(n): a = r.random() * 6.28; k = rad * (.75 + .5 * r.random()); sph((c[0] + k * math.cos(a), c[1] - .1, c[2] + k * math.sin(a)), .03 + .05 * r.random(), snow())


@job("#1b5f8f")
def schollenkampf():
    water = mat("#0d3f63", .05, coat=1); cyl((0, .4, -.02), 7, .05, water, bev=.004)
    o = [(1.55 * (1 + .09 * math.sin(3 * a + 1) + .05 * math.sin(7 * a)) * math.cos(a), 1.2 * (1 + .09 * math.sin(3 * a + 1) + .05 * math.sin(7 * a)) * math.sin(a)) for a in [i * math.tau / 40 for i in range(40)]]
    f = extrude(o, .34, mat("#8fdcf5", .15, coat=1, sss=.3), (-.1, .2, .16), (R(90), 0, 0), .06); f = extrude(o, .10, snow(), (-.1, .2, .36), (R(90), 0, 0), .05)
    man((-.42, .0, .40), "#3f8de8", .86, 26, 0, "smile", (-8, 60), -12); man((.80, -.35, .52), "#ef4a3c", .86, -14, 0, "wow", (55, 62), 34)
    torus((1.42, -.75, .04), .34, .05, mat("#dff3ff", .1)); flakes((1.4, -.8, .30), .38, 14)


@job("#3a4d9c")
def gratwanderung():
    ice = mat("#a8e4fb", .10, coat=1, sss=.2)
    v = []
    for i in range(30):
        y = -3 + i * .28; w = .52 * max(.12, 1 - i / 26); x = .35 * math.sin(i * .16)
        v += [(x - w, y, .42), (x + w, y, .42), (x + w * .3, y, -1.6), (x - w * .3, y, -1.6)]
    f = [(4 * i + a, 4 * i + (a + 1) % 4, 4 * i + 4 + (a + 1) % 4, 4 * i + 4 + a) for i in range(29) for a in range(4)]; new("ridge", v, f, ice, False)
    g = man((0, 0, .22), "#e8413c", .92, 12, 0, "wow", (38, 6))
    b = [box((.0, 0, .05), (.12, .62, .10), mat("#5b3a22", .5)), box((.0, -.04, -.07), (.035, .82, .13), mat("#dfe6ee", .15, 1.), bev=.012)]; h = group(b, (0, 0, .10), (0, 0, 0), 1.)
    group([g, h], (.02, -.9, .46), (0, R(17), R(-10)), .98)
    for x, y, r in ((-2.4, 3.2, 1.1), (2.3, 3.6, 1.3), (-1.0, 5.0, 1.0)): cone((x, y, r * .3 - .5), r, .02, r * 2.2, mat("#7f93d6", .8, coat=0), (0, 0, .4), 6); cone((x, y, r * .3 - .5 + r * .75), r * .33, .02, r * .72, snow(), (0, 0, .4), 6)


@job("#1f4a3a")
def samichlaus():
    red, skin, beard, coal = mat("#c8202a", .55, coat=.1), mat("#f3c39e", .5, sss=.2), mat("#f7f4ee", .8, coat=0, sss=.2), mat("#1d1f33", .3)
    sph((0, .1, .10), (1.28, .95, .85), red); sph((0, -.05, 1.24), (.60, .55, .58), skin)
    for x, z, r in ((0, .70, .52), (-.32, .86, .36), (.32, .86, .36), (-.48, 1.10, .22), (.48, 1.10, .22), (0, .36, .34)): sph((x, -.34 - .1 * (r > .3), z), (r, r * .6, r), beard)
    for q in (-1, 1):
        sph((q * .17, -.63, 1.06), (.22, .12, .10), beard); tube([(q * .10, -.60, 1.36), (q * .21, -.63, 1.33), (q * .32, -.58, 1.36)], .026, coal); sph((q * .22, -.55, 1.51), (.14, .07, .05), beard); sph((q * .34, -.50, 1.18), (.11, .06, .10), mat("#ee8b7a", .6))
    sph((0, -.68, 1.21), (.12, .12, .11), mat("#e88572", .4)); torus((0, -.02, 1.62), .50, .13, beard, (R(-8), 0, 0))
    lathe([(.50, 0), (.47, .22), (.36, .46), (.20, .62), (0, .66)], red, (0, 0, 1.66)); tube([(.05, 0, 2.24), (.42, -.05, 2.34), (.74, -.15, 2.02), (.82, -.2, 1.74)], .13, red); sph((.83, -.22, 1.62), .15, beard)
    for x, z, s in ((-.92, 2.0, .20), (-1.20, 2.32, .28)):
        for a, b in (((-.5, .5), (.5, .5)), ((.5, .5), (-.5, -.5)), ((-.5, -.5), (.5, -.5))): tube([(x + a[0] * s, -.2, z + a[1] * s), (x + (a[0] + b[0]) * s / 2, -.2, z + (a[1] + b[1]) * s / 2), (x + b[0] * s, -.2, z + b[1] * s)], .03, mat("#ffe9b8", .5))


@job("#2c8f86")
def wackelfloss():
    cyl((0, .4, -.02), 7, .05, mat("#0f5a66", .05, coat=1), bev=.004); wood = mat("#a8692f", .5, coat=.3); g = []
    for i in range(6): g.append(cyl((0, -.65 + i * .26, .12), .13, 2.5, wood, (0, R(90), 0), .03))
    for x in (-.8, .8): g.append(box((x, 0, .27), (.14, 1.6, .06), mat("#7d4a1f", .6)))
    white, black, pink = mat("#f7f4ee", .5), mat("#2a2a33", .5), mat("#f2a79c", .5)
    c = [sph((0, 0, .72), (.66, .40, .40), white), sph((.70, -.10, 1.02), (.27, .24, .30), white), sph((.88, -.20, .92), (.19, .19, .15), pink), sph((.05, -.33, .84), (.22, .10, .17), black), sph((-.42, -.30, .72), (.17, .10, .20), black), sph((-.1, .1, 1.05), (.2, .2, .09), black)]
    for x in (-.42, -.28, .30, .44): c.append(cyl((x, -.18 if x in (-.42, .30) else .16, .26), .085, .42, white, bev=.03))
    for q in (-1, 1): c += [sph((.64, -.10 + q * .24, 1.16), (.06, .15, .07), black), cone((.68, -.10 + q * .12, 1.36), .05, .012, .18, mat("#e8d6b0", .5)), sph((.93, -.12 + q * .10 - .12, 1.08), (.035, .04, .05), black)]
    c.append(torus((.50, -.05, .80), .24, .05, mat("#d8312f", .5), (0, R(62), 0))); c.append(sph((.60, -.30, .60), .09, mat("#ffc933", .2, 1.)))
    g.append(group(c, (-.35, 0, .22), (0, 0, 0), .92))
    w = [cyl((0, 0, 0), .36, .24, mat("#ffc845", .4, coat=.4), (R(90), 0, 0), .04)] + [sph((x, -.12, z), r, mat("#e09a1e", .6)) for x, z, r in ((.1, .1, .07), (-.12, .02, .05), (.03, -.16, .06), (-.08, .2, .04))]; g.append(group(w, (.88, -.05, .62), (0, R(12), 0)))
    s = [box((0, 0, .18), (.9, .42, .22), mat("#b8374f", .8)), box((0, .18, .42), (.9, .14, .40), mat("#b8374f", .8)), box((-.44, 0, .32), (.14, .44, .34), mat("#9c2b42", .8)), box((.44, 0, .32), (.14, .44, .34), mat("#9c2b42", .8))]; g.append(group(s, (-.36, .02, 1.23), (0, R(-14), R(8)), .74))
    group(g, (0, .1, .12), (0, R(9), R(-10)), .94)
    torus((1.25, -.5, .02), .30, .03, mat("#bfeaff", .1)); torus((-1.35, -.4, .02), .20, .02, mat("#bfeaff", .1))


@job("#4d8a3c")
def murmeli():
    fur, pale, coal = mat("#b5793f", .85, coat=0), mat("#efd3a4", .85, coat=0), mat("#1d1f33", .2, coat=1)
    torus((0, -.2, .10), .82, .26, snow()); cyl((0, -.2, .04), .8, .05, mat("#3b2616", .9), bev=.004)
    g = [sph((0, 0, .55), (.60, .50, .72), fur), sph((0, -.26, .45), (.40, .32, .55), pale), sph((0, -.04, 1.22), (.52, .46, .46), fur), sph((0, -.40, 1.08), (.28, .18, .20), pale), sph((0, -.57, 1.16), (.085, .06, .06), coal)]
    for q in (-1, 1): g += [sph((q * .43, .02, 1.56), (.13, .08, .13), fur), sph((q * .43, -.04, 1.56), (.075, .05, .075), pale), sph((q * .21, -.41, 1.32), (.07, .05, .085), coal), sph((q * .19, -.455, 1.35), .02, snow()), sph((q * .34, -.38, .78), (.12, .22, .11), fur)]
    for q in (-.045, .045): g.append(box((q, -.545, .955), (.08, .04, .14), mat("#fffdf5", .3), bev=.015))
    g += [cone((0, -.62, .74), .15, .02, .66, mat("#f5822a", .4, coat=.4), (0, R(74), 0))] + [tube([(-.32, -.62, .83), (-.52, -.62, .90 + q * .10), (-.72, -.62, .92 + q * .24)], .04, mat("#4fae4a", .6)) for q in (-1, 0, 1)]
    group(g, (.0, -.1, .06), (0, 0, R(-10)), .95)
    h = [cyl((0, 0, 0), .34, .82, mat("#d8a05a", .5, coat=.3), (0, R(90), 0), .06), cyl((-.32, 0, 0), .355, .09, mat("#d8312f", .4), (0, R(90), 0)), cyl((.32, 0, 0), .355, .09, mat("#d8312f", .4), (0, R(90), 0)), cyl((0, 0, -.72), .065, 1.1, mat("#7d4a1f", .6))]
    group(h, (.72, -.1, 2.12), (0, R(52), 0), .82)


@job("#2456a6")
def tschutte():
    cyl((0, .4, -.02), 7, .05, mat("#cfeefd", .12, coat=1), bev=.004)
    b = [sph((0, 0, 0), .80, snow())]
    for lat, k, off in ((0, 5, 0), (52, 5, 36), (-52, 5, 36), (90, 1, 0)):
        for i in range(k):
            a, e = R(i * 360 / 5 + off - 90), R(lat); d = Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e)))
            o = cyl(tuple(d * .775), .235, .07, mat("#2b3350", .6), bev=.03, n=5); o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    b += [o for o in bpy.context.collection.objects if o.type == "MESH" and o not in b and o.name.startswith("Cylinder") and len(o.data.vertices) == 10]
    group(b, (.05, -.55, .80), (R(14), R(18), R(10)))
    man((-1.10, .75, 0), "#ef4a3c", .92, 32, 0, "smile", (30, 50), 8); man((1.18, .75, 0), "#3f8de8", .92, -32, 0, "wow", (50, 30), -8)


@job("#3c6ea8")
def schneeballschlacht():
    man((-.92, .2, 0), "#ffb52e", .98, 24, 0, "smile", (-10, 70), -6); man((1.02, .75, 0), "#8d55d8", .92, -22, 0, "wow", (60, 60), 10)
    sph((.18, -.7, 1.62), .30, snow()); flakes((.18, -.7, 1.62), .42, 12); sph((.95, -.05, 1.22), (.30, .16, .26), snow()); flakes((.98, -.2, 1.22), .42, 12, 8)
    for i, (x, z) in enumerate(((-1.45, .16), (-.97, .16), (-.49, .16), (-1.22, .46), (-.74, .46))): box((x, -.85, z), (.46, .40, .29), snow(), (0, R((i % 3 - 1) * 2), R(i * 3 - 5)), .09)
    for x, z in ((.62, .13), (.90, .13), (.76, .34)): sph((x, -.95, z), .16, snow())


@job("#7d2f78")
def spaltpilz():
    cap, stem, dots = mat("#e8352f", .22, coat=1), mat("#f7ecd6", .6, coat=0, sss=.2), mat("#fff8ec", .5)
    for q in (-1, 1):
        n = 40; v = []; pr = [(0, 1.02), (.25, .99), (.52, .88), (.76, .68), (.93, .40), (.97, .20), (.90, .10), (.60, .13), (.26, .16), (.24, .0), (.27, -.4), (.34, -.74), (.28, -.86), (0, -.88)]
        for r, z in pr: v += [(q * r * math.sin(math.pi * j / n), -r * math.cos(math.pi * j / n), z) for j in range(n + 1)]
        k = n + 1; f = [(i * k + j, i * k + j + 1, (i + 1) * k + j + 1, (i + 1) * k + j) if q > 0 else (i * k + j, (i + 1) * k + j, (i + 1) * k + j + 1, i * k + j + 1) for i in range(len(pr) - 1) for j in range(n)]
        o = new("half", v, f, cap); o.data.materials.append(stem); o.data.polygons.foreach_set("material_index", [0 if i // n < 5 else 1 for i in range(len(f))])
        face = [(q * 0.002, -r, z) for r, z in pr] + [(q * 0.002, r, z) for r, z in reversed(pr)]; o2 = new("cut", face, [tuple(range(len(face)))], stem, False)
        g = [o, o2]
        for a, z, r in ((28, .84, .15), (62, .56, .13), (12, .42, .14), (40, .30, .09), (100, .70, .14)):
            rr = .97 * math.sqrt(max(0, 1 - (z / 1.03) ** 2)) + .03; g.append(sph((q * rr * math.sin(R(a)), -rr * math.cos(R(a)), z), (r, r, r * .8), dots))
        g.append(sph((q * .13, -.31 if q else 0, -.36), (.045, .03, .065), mat("#1d1f33", .3))); g.append(tube([(q * .06, -.31, -.55), (q * .13, -.32, -.55 - q * .05), (q * .19, -.29, -.55 + q * .02 - q * .05)], .02, mat("#1d1f33", .3)))
        group(g, (q * .20, -.3, .98), (0, R(q * 13), R(q * 8)), 1.02)
    tube([(0, -1.1, 2.35), (.10, -1.1, 1.75), (-.08, -1.1, 1.35), (.05, -1.1, .85), (-.02, -1.1, .15)], .022, glow("#ffe08a", 8.))


for name, (f, bg) in JOBS.items():
    if ONLY and name not in ONLY: continue
    bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene
    stage(bg, name != "eisstock"); f()
    light((-4.2, -5.5, 6.5), 4.2, 620, "#fff0dc"); light((4.6, 1.5, 4.8), 2.4, 520, "#ffd9a8"); light((-4, 3, 3), 3, 180, "#bcd4ff"); light((3.5, -6, 1.2), 5, 90, "#dbe6ff")
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = lin(bg); w.node_tree.nodes["Background"].inputs[1].default_value = .55
    c = bpy.data.cameras.new("c"); o = bpy.data.objects.new("c", c); bpy.context.collection.objects.link(o); s.camera = o; o.location = (0, -10.5, 3.0)
    o.rotation_euler = (Vector((0, 0, .72)) - o.location).to_track_quat("-Z", "Y").to_euler(); c.sensor_fit = "VERTICAL"; c.angle = R(20.5)
    r = s.render; r.engine = "CYCLES"; r.resolution_x, r.resolution_y = 560, 640; r.filepath = f"{OUT}/{name}.png"; s.cycles.samples = SAMPLES; s.cycles.use_denoising = True
    try:
        if os.environ.get("CPU"): raise RuntimeError("asked for")
        p = bpy.context.preferences.addons["cycles"].preferences; p.compute_device_type = "METAL"; p.get_devices()
        for d in p.devices: d.use = True
        s.cycles.device = "GPU"
    except Exception as e: print("CPU", e)
    s.view_settings.view_transform = "Standard"
    bpy.ops.render.render(write_still=True)
