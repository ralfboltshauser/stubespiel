"""Render the website's device vignette with the original cover models.
Blender 3.6 -b -P web/setup_art.py -- /tmp/setup.png 1560 32
cwebp -q 89 /tmp/setup.png -o web/public/setup.webp
"""
import math
from pathlib import Path
import random
import runpy
import sys

import bpy
from mathutils import Vector

output, width, samples = sys.argv[sys.argv.index('--') + 1:]
sys.argv = ['blender', '--', '.', samples, 'skip']
repo = Path(__file__).resolve().parents[1]
models = runpy.run_path(str(repo / 'godot/assets/covers/_src/covers.py'))
snow, mat, sph, cone, group, light, lin, glow, box, tube, R = (
    models[k] for k in ('snow','mat','sph','cone','group','light','lin','glow','box','tube','R')
)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
objects = bpy.context.collection.objects
rng = random.Random(126)


def screen(image, w, h, y, radius):
    """Rounded display with an emissive, unlit screenshot and matching UVs."""
    pts = []
    for i, (dx, dz) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
        for j in range(11):
            a = math.pi / 2 * (i + j/10)
            pts.append((dx*(w/2-radius)+radius*math.cos(a),y,dz*(h/2-radius)+radius*math.sin(a)))
    material = bpy.data.materials.new(image)
    material.use_nodes = True
    tree = material.node_tree
    tex = tree.nodes.new('ShaderNodeTexImage')
    tex.image = bpy.data.images.load(str(repo / 'docs/images' / (image+'.webp')))
    emissive = tree.nodes.new('ShaderNodeEmission')
    emissive.inputs[1].default_value = 1.27
    tree.links.new(tex.outputs[0], emissive.inputs[0])
    tree.links.new(emissive.outputs[0], tree.nodes['Material Output'].inputs['Surface'])
    panel = models['new'](image, pts, [tuple(range(len(pts)))], material, False)
    uv = panel.data.uv_layers.new()
    for i, (x, _, z) in enumerate(pts):
        uv.data[i].uv = (x/w+.5, z/h+.5)
    return panel


def spruce(x, y, size):
    tree = []
    for i in range(3):
        h, r = .8+i*.50, .78-i*.14
        tree += [cone((0,0,h), r, .05, 1.14, mat('#12656a',.6)),
                 cone((0,0,h+.17), r*.96, .04, 1.04, snow())]
        for j in range(20):
            a = math.tau*j/20
            tree.append(sph((.8*r*math.cos(a), .8*r*math.sin(a), h-.30), .19*r, snow()))
            if j%2:
                tree.append(sph((.91*r*math.cos(a), .91*r*math.sin(a), h-.47), .05, glow('#ffaf45',3)))
    group(tree, (x,y,.05), s=size)


# The TV sits on splayed feet, with a silver rim around the dark bezel.
rubber, silver = mat('#10182b', .4), mat('#8095b9', .27, .62)
tv = [box((0,0,0), (4.77,.27,2.82), silver, bev=.135),
      box((0,-.053,0), (4.72,.225,2.77), rubber, bev=.102),
      screen('gratwanderung',4.50,2.53,-.168,.063),
      sph((0,-.17,-1.319),(.038,.012,.012),glow('#c4ffff',2))]
for sign in (-1,1):
    tv.append(tube([(sign*1.56,0,-1.34),(sign*1.76,-.21,-1.66)],.061,rubber))
    tv.append(box((sign*1.76,-.20,-1.66),(.56,.44,.081),rubber,bev=.04))
group(tv, (-.17,0,2.10), (R(-7),0,R(-10)))
# Gold phone case, volume buttons and a real player profile.
gold = mat('#ffac21',.32,.18)
phone = [box((0,0,0),(1.29,.27,2.57),gold,bev=.133),
         box((0,-.049,0),(1.235,.215,2.52),rubber,bev=.107),
         screen('phone-profile',1.10,2.36,-.158,.063),
         box((-.64,0,.44),(.045,.10,.34),silver,bev=.02)]
group(phone, (-2.22,-1.01,1.40), (R(-9),R(-11),R(15)))
models['man']((2.02,-1.05,.31),'#ed2837',s=1.12,turn=-23,arms=(18,54),roll=7)
spruce(2.35,1.01,1.25)
spruce(2.99,.31,.72)
spruce(-2.81,.74,.79)
sph((0,0,-.03),(3.47,2.16,.49),snow())
for i in range(46):
    a, r = rng.uniform(0,math.tau), rng.uniform(.13,.33)
    sph((3.13*math.cos(a),1.88*math.sin(a),-.01),(r*1.46,r,r),snow())
for i in range(19):
    x = rng.uniform(-1.85,1.50)
    sph((x,-1.57,.26),rng.uniform(.035,.123),snow())
for i in range(58):
    x, z = rng.uniform(-3.7,3.72),rng.uniform(.5,4.38)
    if abs(x)>2.48 or z>3.48:
        sph((x,1.65,z),rng.uniform(.012,.052),snow())

light((-4,-6,7),4,790,'#fff2df')
light((4,2,5),3,540,'#ffdfaa')
light((-3,3,4),3,540,'#cbe2ff')
light((3,-5,1.5),4,170,'#dbebff')
scene.world = bpy.data.worlds.new('w')
scene.world.use_nodes = True
scene.world.node_tree.nodes['Background'].inputs[0].default_value = lin('#659be8')
scene.world.node_tree.nodes['Background'].inputs[1].default_value = .5
camera = bpy.data.cameras.new('camera')
obj = bpy.data.objects.new('camera', camera)
objects.link(obj)
scene.camera = obj
obj.location = (0,-16,5.35)
obj.rotation_euler = (Vector((0,0,1.83))-obj.location).to_track_quat('-Z','Y').to_euler()
camera.type = 'ORTHO'
camera.ortho_scale = 7.77
render = scene.render
render.engine = 'CYCLES'
render.film_transparent = True
render.resolution_x, render.resolution_y = int(width), int(width)*2//3
render.filepath = output
scene.cycles.samples = int(samples)
scene.cycles.use_denoising = True
scene.view_settings.view_transform = 'Standard'
scene.view_settings.exposure = -.32
bpy.ops.render.render(write_still=True)
