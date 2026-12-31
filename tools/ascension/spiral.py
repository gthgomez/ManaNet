"""Bake Spiral's static district underlay with Blender 4.3.2 and AGES.
AGES_ROOT=<path> blender -b -t 4 --factory-startup --python-exit-code 1 -P spiral.py
Run from output directory. Use QUICK=1 for a small proof.
AGES revision 5b7ca98f1698698d5ee64a1fef1cf6db00ea50be supplies ages_blender/world.py.
The output spans Rect2(-350, -60, 1600, 720) in district coordinates.
The 900 x 600 play area is centered inside the landscape bleed. The mesh,
gates, units and all gameplay decisions remain in Godot.
"""
import os, sys, math, random

from pathlib import Path
sys.path.insert(0, os.environ["AGES_ROOT"])
sys.dont_write_bytecode = True
import bpy
from mathutils import Vector
from ages_blender import world
rnd = random.Random(3763)
pick = rnd.choice
quick = os.getenv('QUICK')
q = 0.625 if quick else 1.25
s = world.studio(round(1600*q), round(720*q), (0, -16, 24), (0, 0, 0), 16)
s.render.film_transparent = False
s.camera.data.type = "PERSP"
s.camera.data.lens = math.sqrt(16**2+24**2)*36/16
s.world.color = (.082, .141, .233)
s.cycles.samples = 4 if quick else 18
s.cycles.max_bounces = 2
s.cycles.diffuse_bounces = 1
s.cycles.glossy_bounces = 2
s.cycles.sample_clamp_indirect = 2.8
s.cycles.use_denoising = False
s.cycles.use_light_tree = False
s.view_settings.view_transform = 'AgX'
s.view_settings.look = 'AgX - Medium High Contrast'
sun = bpy.context.object.data
sun.energy = 1.45
sun.color = (.4, .6, 1.)
sun.angle = .42
# Screen-space x,y. Keep building heights and y on the ground plane distinct.
tilt = math.atan(2/3)
cy = math.cos(tilt)


def point(x, y, z):
    return ((x-450)/100, (300-y)/100/cy, z/100)


def cloth(col, rough=.36, metal=.4, lum=0):
    m = world.material(col)
    m.use_nodes = True
    shader = m.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value = m.diffuse_color
    shader.inputs['Metallic'].default_value = metal
    shader.inputs['Roughness'].default_value = rough
    if lum:
        shader.inputs['Emission Color'].default_value = m.diffuse_color
        shader.inputs['Emission Strength'].default_value = lum
        # Broad light shapes are added separately. Avoid thousands of point emitters.
        m.cycles.emission_sampling = 'NONE'
    return shader


for c in ['122238', '102032', '182b44', '243b53', '18273e', '36506a', '39495c', '607a94', '142843', '102a45', '4c6d88', '28384c', '516378', '080e19', '0c1829', '22364e', '354961', '192538', '577494', '8596a5']:
    cloth(c, .47, .23, .17)
for c, n in [('ffba68', 4), ('ffdcab', 3.6), ('fd8b49', 5), ('70cdfd', 2.2), ('3cc2ff', 4), ('65eeff', 5), ('a2c7ec', .64), ('4072a2', .4), ('214366', .33), ('fc546a', 8), ('298ff3', 1.4)]:
    cloth(c, .29, .14, n*.41)


def light(name, x, y, z, size, color, energy, toward=None):
    d = bpy.data.lights.new(name, 'AREA')
    d.energy = energy
    d.color = color
    d.shape = 'DISK'
    d.size = size/100.
    o = bpy.data.objects.new(name, d)
    s.collection.objects.link(o)
    o.location = point(x, y, z)
    if toward:
        o.rotation_euler = (Vector(point(*toward))-o.location).to_track_quat('-Z', 'Y').to_euler()
# Box batching maintains reproducible geometry without thousands of scene objects.


def reset():
    global verts, faces, cols, slots
    verts = [];faces = [];cols = [];slots = []


def poly(vs, c):
    if c not in cols: cols.append(c)
    start = len(verts)
    faces.append(tuple(range(start, start+len(vs))))
    verts.extend([point(*v) for v in vs])
    slots.append(cols.index(c))


def box(x, y, z, w, d, h, c):
    x1, x2 = x-w/2, x+w/2
    y1, y2 = y-d/2, y+d/2
    top = [(x1, y2, z+h), (x2, y2, z+h), (x2, y1, z+h), (x1, y1, z+h)]
    sides = [(x1, y2, z), (x2, y2, z), (x2, y1, z), (x1, y1, z)]
    poly(top, c)
    for i in range(4):
        poly([sides[i-1], sides[i], top[i], top[i-1]], c)


def bake(name):
    return world.mesh(name, verts, faces, cols, slots)
# Mineral-blue pavers. Blender's noise warps the polished surface to break long reflections.
for stone in ('435266', '425268', '46566b', '435369', '415268', '405066'):
    mat = cloth(stone, .32, .28)
    tree = mat.id_data
    add = tree.nodes.new
    def link(a, port, b, inlet): tree.links.new(a.outputs[port], b.inputs[inlet])
    coord = add('ShaderNodeTexCoord')
    noise = add('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value = 4.5
    noise.inputs['Detail'].default_value = 5.
    noise.inputs['Roughness'].default_value = .65
    link(coord, 'Object', noise, 'Vector')
    ramp = add('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].position = .32
    ramp.color_ramp.elements[0].color = (.093, .093, .093, 1)
    ramp.color_ramp.elements[1].position = .67
    ramp.color_ramp.elements[1].color = (.47, .47, .47, 1)
    link(noise, 'Fac', ramp, 'Fac');link(ramp, 'Color', mat, 'Roughness')
    bump = add('ShaderNodeBump')
    bump.inputs['Strength'].default_value = .32
    bump.inputs['Distance'].default_value = .009
    link(noise, 'Fac', bump, 'Height');link(bump, 'Normal', mat, 'Normal')
reset()
box(450, 300, -3, 1900, 850, 2, '122238')
for i in range(-15, 16):
    for j in range(-15, 16):
        x = 450+(i-j)*36
        y = 300+(i+j)*27
        if not (-420 < x < 1320 and -120 < y < 720): continue
        poly([(x-35.35, y, 0), (x, y+26.5, 0), (x+35.35, y, 0), (x, y-26.5, 0)], pick(('435266', '425268', '46566b', '435369', '415268', '405066')))
bake('Wet cut slate')


def tower(x, y, w, d, h, style=0):
    reset()
    box(x, y, 0, w+8, d+8, 2, '36506a')
    box(x, y, 2, w+4, d+4, 1.5, '142843')
    box(x, y, 3, w, d, h, '0c1829')
    # Lit street level with portal and lintel.
    bays = max(3, int(w/9))
    for i in range(bays):
        px = x-w*.5+w*(i+.5)/bays
        box(px, y+d/2, 4, w/bays-1.3, .6, 11, pick(('ffba68', 'ffdcab', '4072a2', '214366')))
    box(x, y+d/2, 15, w+4, 6, 2, '4c6d88')
    box(x, y+d/2+3, 15, w-4, .25, .55, 'ffdcab')
    accent = pick(('298ff3', '3cc2ff', 'a2c7ec', '70cdfd'))
    edge = pick(('36506a', '607a94', '243b53', '577494'))
    for j in range(18, int(h-8), 12):
        box(x, y, j, w+1.5, d+1.5, 1.8, edge)
        lamps = ['ffba68', 'ffdcab', 'a2c7ec', '70cdfd', '4072a2', '214366', '214366', '214366', '102032', '18273e', '102a45', '102a45']
        if style == 1: lamps += ['ffba68', 'ffdcab']
        for i in range(bays):
            px = x-w*.5+w*(i+.5)/bays
            box(px, y+d/2, j+3, w/bays-1, .52, 7.5, pick(lamps))
        if j%48 == 18:
            box(x, y, j+1, w+2, d+1.9, 1, accent)
    for k in range(bays+1):
        px = x-w/2+w*k/bays
        box(px, y+d/2+.7, 17, 1.2, 1.4, h-15, edge)
    for k in (-1, 1):
        box(x+w/2*k, y, 2, 2.3, d+3, h, edge)
        box(x+w/2*k, y+d/2+1.8, h*.39, 1.0, .7, h*.6, accent)
    box(x, y, h, w+2, d+2, 1.5, '607a94')
    box(x, y, h+1.5, w-1, d-1, 1, '18273e')
    box(x, y, h+2.5, w-5, d-5, .5, '354961')
    # Roof vent banks, utility conduit, cooling fins, parapets and beacons.
    box(x-w*.18, y, h+3, w*.43, d*.55, 5, '102032')
    box(x-w*.18, y, h+8, w*.44, d*.55, 1.2, '4c6d88')
    box(x-w*.18, y, h+9.2, w*.38, d*.48, .3, '102032')
    for j in range(-int(d*.2), int(d*.2), 3):
        box(x-w*.18, y+j, h+9.5, w*.34, 1, 1, '39495c')
    for k in range(3):
        box(x+w*.27+k*3, y, h+3, 1, d*.75, 1, '607a94')
    if h > 120:
        box(x+w*.35, y, h+3, 1, 1, 25, '8596a5')
        box(x+w*.35, y, h+28, 1.5, 1.5, 2, 'fc546a')
    bake('Arcana tower')
# Far buildings, midrise boulevard and two signature gateway towers.
for i in range(-6, 7):
    tower(450+i*136, -44, 120, 42, rnd.randint(74, 190))
for i in range(-9, 10):
    tower(450+i*91, 5, 82, 46, rnd.randint(70, 160), 1)
for x, y, w, d, h in [(30, 67, 130, 48, 158), (126, 24, 48, 45, 155), (850, 64, 106, 49, 184), (940, 45, 63, 60, 230)]:
    tower(x, y, w, d, h, 1)
for sign in (-1, 1):
    for line in range(4):
        for j in range(7):
            x = 450+sign*(474+line*98+rnd.uniform(-6, 6))
            y = 105+j*102
            if j == 2 and line < 2: continue
            if j == 0 and line == 0: continue
            if line == 0 and j > 3: x -= sign*21
            tower(x, y, rnd.randrange(66, 90), rnd.randrange(54, 83), rnd.randrange(74, 203) if line else [80, 120, 0, 60, 110, 145, 194][j])
    tower(450+sign*399, 651, 95, 89, 155, 1)
    tower(450+sign*306, 665, 78, 72, 130)
    tower(450+sign*148, 703, 146, 73, 140)
    reset()
    # Ground-level indirect markers.
    for j in range(33):
        y = 112+j*15
        if 233 < y < 375: continue
        x = 450+sign*420
        box(x, y, 0, 3, 14, 1.5, '607a94')
        if j%3 == 0: box(x, y, 1.5, 1, 10, .8, '3cc2ff')
    bake('Footpath lighting')
    for y in (140, 410, 575):
        light('Promenade', 450+sign*414, y, 30, 32, (1., .46, .14), 6)
    light('Gate', 450+sign*441, 276, 47, 44, (1., .085, .19) if sign == -1 else (.05, .84, 1.), 11)
for x in range(55, 890, 91):
    light('Lobby', x, 38, 22, 22, (1., .54, .19) if x%3 else (.1, .6, 1.), 3.2)
light('Overcast', 420, 26, 670, 600, (.44, .64, 1.), 165)
# Rain gardens with low, illuminated bases border the safe zones.
for color in ('557c46', '66874b', '4e875b', '7e974b', 'abd253', '2e583c'):
    cloth(color, .67, .08, .24)


def garden(x, y, width, depth):
    reset()
    box(x, y, 0, width, depth, 4, '8596a5')
    box(x, y, 4, width-3, depth-3, 1, '080e19')
    box(x, y+depth*.5, 1, width, .45, 1, 'ffba68')
    for i in range(round(width*depth/12)):
        centerX = rnd.uniform(x-width/2+3, x+width/2-3)
        centerY = rnd.uniform(y-depth/2+3, y+depth/2-3)
        z = rnd.uniform(5, 8)
        radius = rnd.uniform(1., 4.)
        root = (centerX, centerY, z+radius*1.4)
        for j in range(5):
            a = j*math.tau/5
            b = a+math.tau/5
            poly([root, (centerX+math.cos(b)*radius, centerY+math.sin(b)*radius, z), (centerX+math.cos(a)*radius, centerY+math.sin(a)*radius, z)], pick(('557c46', '66874b', '4e875b', '7e974b', 'abd253', '2e583c')))
    bake('Rain garden')


for pos in (175, 265, 358, 450, 542, 632, 722):
    garden(pos, 41, 51, 13)
for side in (-1, 1):
    for y in (160, 217, 398, 475, 558):
        garden(450+side*401, y, 13, 43)
    garden(450+side*310, 568, 88, 12)
    reset()
    # Floodlight bridge on each side, with a pair of illuminated arrowheads.
    x = 450+side*400
    box(x, 137, 0, 80, 80, 98, '192538')
    box(x, 137, 98, 83, 80, 1, '8596a5')
    box(x, 137, 99, 79, 77, 3, '102032')
    box(x, 137, 102, 73, 71, 2, '243b53')
    for row in range(5):
        box(x, 177, 7+row*18, 78, 2, 2, "4c6d88")
    box(x, 178, 86, 68, 1, 3, "298ff3")
    for y in (128, 149):
        for sign in (-1, 1):
            poly([(x, y-10, 104.2), (x+sign*23, y+10, 104.2), (x+sign*23, y+16, 104.2), (x, y-4, 104.2)], '65eeff')
    for y in (105, 395, 612):
        for k in range(12):
            base = 450+side*530
            box(base, y+k*6-48, .1, 5, .9, 1, 'ffba68')
    bake('Arcana signal canopy')
# A subdued, permanent network mark on the central courtyard.
reset()
for y in (262, 279):
    for sign in (-1, 1):
        poly([(450, y-16, .01), (450+sign*29, y+7, .01), (450+sign*29, y+14, .01), (450, y-9, .01)], '577494')
bake('Network inlay')
# Optically restrained light spill.
s.use_nodes = True
tree = s.node_tree
tree.nodes.clear()
render = tree.nodes.new('CompositorNodeRLayers')
glow = tree.nodes.new('CompositorNodeGlare')
glow.glare_type = 'FOG_GLOW'
glow.quality = 'HIGH'
glow.threshold = 1.3
glow.size = 7 if quick else 8
glow.mix = -.32
out = tree.nodes.new('CompositorNodeComposite')
blur = tree.nodes.new("CompositorNodeBlur")
blur.filter_type = "GAUSS"
blur.size_x = 2
blur.size_y = 2
tree.links.new(render.outputs["Image"], blur.inputs[0])
tree.links.new(blur.outputs[0], glow.inputs[0])
tree.links.new(glow.outputs[0], out.inputs[0])
s.render.image_settings.file_format = 'WEBP'
s.render.image_settings.quality = 94
s.render.image_settings.color_mode = 'RGB'
world.draw(s, Path.cwd()/('proof.webp' if quick else 'spiral.webp'))
