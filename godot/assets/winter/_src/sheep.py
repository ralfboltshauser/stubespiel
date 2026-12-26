"""The sheep of Herdentrieb as a game model (same shape as on the cover).
usage: Blender -b -P sheep.py -- <out.glb>"""
import bpy, sys, math, random
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True); R = math.radians
def mat(n):
    m = bpy.data.materials.get(n) or bpy.data.materials.new(n); return m
def fin(o, m):
    o.data.materials.clear(); o.data.materials.append(mat(m)); o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons)); return o
def sph(at, r, m, rot=(0, 0, 0), seg=28, ring=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=ring, location=at, rotation=rot); o = bpy.context.object
    o.scale = r if isinstance(r, tuple) else (r, r, r); return fin(o, m)
rnd = random.Random(7); sph((0, 0, .92), (.80, .62, .56), "wool")
for i in range(70):
    z = 1 - 2 * (i + .5) / 70; r = math.sqrt(1 - z * z); a = i * 2.39996
    sph((.80 * r * math.cos(a), .62 * r * math.sin(a), .92 + .56 * z), .20 * rnd.uniform(.85, 1.15), "wool", seg=16, ring=10)
for x in (-.42, .42):
    for y in (-.26, .26):
        bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=.095, depth=.5, location=(x, y, .25)); fin(bpy.context.object, "face")
h = Vector((-.62, -.56, 1.16)); sph(h, (.32, .36, .40), "face", (R(14), 0, R(-18)))
for i in range(9): a = i * .7; sph(h + Vector((.17 * math.cos(a), .04 + .13 * math.sin(a), .36 + .05 * (i % 2))), .15, "wool", seg=16, ring=10)
for q in (-1, 1):
    sph(h + Vector((q * .37, .04, .12)), (.20, .06, .10), "face", (0, R(q * 24), 0))
    sph(h + Vector((q * .13 - .08, -.305, .10)), .098, "eye"); sph(h + Vector((q * .13 - .085, -.385, .095)), .046, "pupil")
sph(h + Vector((-.10, -.33, -.15)), (.12, .08, .09), "nose")
bpy.ops.mesh.primitive_torus_add(major_radius=.34, minor_radius=.10, major_segments=40, minor_segments=14, location=h + Vector((.16, .20, -.28)), rotation=(R(24), R(26), 0)); fin(bpy.context.object, "scarf")
bpy.ops.object.select_all(action="SELECT"); bpy.context.view_layer.objects.active = bpy.context.selected_objects[0]; bpy.ops.object.join()
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bpy.ops.export_scene.gltf(filepath=sys.argv[-1], export_format="GLB", use_selection=True, export_materials="EXPORT", export_image_format="NONE", export_yup=True, export_animations=False)
