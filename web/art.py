"""Run from web/ with Blender 3.6 -b -P art.py -- /tmp/scene.png 1280 24
Then cwebp -q 90 /tmp/scene.png -o public/sled.webp.
Use the same toy models and lighting as the game covers.
"""
import sys
from pathlib import Path
import runpy
import random
import math
import bpy
from mathutils import Vector

output, width, samples = sys.argv[sys.argv.index('--') + 1:]
sys.argv = ['blender', '--', '.', samples, 'skip']
repo = Path(__file__).resolve().parents[1]
covers = runpy.run_path(str(repo / 'godot/assets/covers/_src/covers.py'))
snow, mat, sph, cone, group, light, lin, glow = (
    covers[k] for k in ('snow', 'mat', 'sph', 'cone', 'group', 'light', 'lin', 'glow')
)
bpy.ops.wm.read_factory_settings(use_empty=True)
s = bpy.context.scene
objects = bpy.context.collection.objects
rnd = random.Random(10)

def toy(name, position, angle, scale):
    before = set(objects)
    covers[name]()
    # Keep the toy, leave the individual cover's snowbank out.
    for obj in set(objects) - before:
        if obj.parent:
            continue
        if obj.type == 'EMPTY':
            obj.location = position
            obj.rotation_euler[1] = math.radians(angle)
            obj.scale = (scale,) * 3
        else:
            bpy.data.objects.remove(obj, do_unlink=True)

toy('schlitteln', (0.16, -0.8, .34), 5, 1.12)
toy('skispringen', (-1.5, 1.50, 2.31), -20, .66)
covers['sheep']((-1.80, .66, .17), 50, .69, scarf='#009c9f')
# An island of fresh snow.
sph((0, 0, -.15), (2.58, 1.78, .48), snow())
for i in range(58):
    a, r = rnd.random() * math.tau, rnd.uniform(.075, .32)
    sph((2.32 * math.cos(a), 1.53 * math.sin(a), -.10), (r*1.4, r*1.2, r), snow())
for i in range(33):
    d = rnd.uniform(.0, 1.)
    sph((-.9 - .89*d, -1.05 + rnd.uniform(-.4,.4), .31 + (.2 + rnd.random() * .62)*d),
        rnd.uniform(.014, .11), snow())

def spruce(x, y, size):
    tree = []
    for i in range(3):
        h = .8 + i * .50
        r = .78 - i * .14
        tree.append(cone((0, 0, h), r, .05, 1.14, mat('#12656a', .6)))
        tree.append(cone((0, 0, h + .17), r * .96, .04, 1.04, snow()))
        for j in range(20):
            a = math.tau * j / 20
            tree.append(sph((.80 * r * math.cos(a), .80 * r * math.sin(a), h - .30), .19 * r, snow()))
            if j % 2 == 1:
                tree.append(sph((.91 * r * math.cos(a), .91 * r * math.sin(a), h - .47), .046, glow('#ffaf45', 2.8)))
    group(tree, (x, y, .03), s=size)

spruce(1.63, .71, 1.18)
spruce(2.12, -.07, .75)
for i in range(66):
    x, z = rnd.uniform(-2.7, 2.7), rnd.uniform(.15, 3.85)
    if abs(x) > 1.15 or z > 2.90:
        sph((x, 2.0, z), rnd.uniform(.008, .033), snow())

light((-4.2, -5.5, 6.5), 4.2, 650, '#fff0dc')
light((4.6, 1.5, 4.8), 2.4, 510, '#ffdaa8')
light((-4, 3, 3), 3, 360, '#bcd4ff')
light((3.5, -6, 1.2), 5, 130, '#dbe6ff')
s.world = bpy.data.worlds.new('w')
s.world.use_nodes = True
s.world.node_tree.nodes['Background'].inputs[0].default_value = lin('#6999db')
s.world.node_tree.nodes['Background'].inputs[1].default_value = .58
c = bpy.data.cameras.new('c')
o = bpy.data.objects.new('c', c)
objects.link(o)
s.camera = o
o.location = (0, -13, 4.9)
o.rotation_euler = (Vector((0, 0, 1.54)) - o.location).to_track_quat('-Z', 'Y').to_euler()
c.type = 'ORTHO'
c.ortho_scale = 5.9
r = s.render
r.engine = 'CYCLES'
r.film_transparent = True
r.resolution_x, r.resolution_y = int(width), int(width) * 5 // 6
r.filepath = output
s.cycles.samples = int(samples)
s.cycles.use_denoising = True
s.view_settings.view_transform = 'Standard'
bpy.ops.render.render(write_still=True)
