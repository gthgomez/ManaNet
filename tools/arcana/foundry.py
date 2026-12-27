"""Arcana Foundry. Run in Blender 4.3+ from the repository root.
Creates orthographic turntables and articulated walk cycles as transparent atlases.
A cell is a camera-space tile in one Cycles render, with no game UI or ground.
"""
import os
import math
from pathlib import Path
import bpy
import bmesh
from mathutils import Matrix, Vector, Euler
from math import sin, cos, pi, radians

OUT = Path(os.environ.get("ART_OUT", "assets/arcana")).resolve()
OUT.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = 'CYCLES'
sc.cycles.samples = int(os.getenv("SAMPLES", "12"))
sc.cycles.use_denoising = os.getenv("DENOISE", "0") == "1"
sc.cycles.max_bounces = 3
sc.cycles.sample_clamp_indirect = 3
sc.render.film_transparent = True
sc.render.image_settings.file_format = 'PNG'
sc.render.image_settings.color_mode = 'RGBA'
sc.render.image_settings.color_depth = '8'
sc.render.image_settings.compression = 85
sc.view_settings.view_transform = 'AgX'
sc.view_settings.look = 'AgX - Medium High Contrast'
sc.world = bpy.data.worlds.new("Hangar")
sc.world.color = (.21, .25, .38)
elev = radians(25)
right = Vector((1, 0, 0))
up = Vector((0, sin(elev), cos(elev)))
axis = Vector((0, -cos(elev), sin(elev)))
bpy.ops.object.camera_add(location=axis * 40)
cam = sc.camera = bpy.context.object
cam.data.type = 'ORTHO'
cam.rotation_euler = (-axis).to_track_quat('-Z', 'Y').to_euler()

def lamp(pos, rgb, power, size):
    bpy.ops.object.light_add(type='AREA', location=pos)
    light = bpy.context.object
    light.rotation_euler = (-Vector(pos)).to_track_quat('-Z','Y').to_euler()
    light.data.color, light.data.energy, light.data.size = rgb, power, size

lamp((-11,-13,24),(0.91,0.95,1),13500,12)
lamp((12,10,17),(0.5,0.69,1),18500,10)
lamp((4,-18,3),(1.0,0.79,0.58),3400,15)
lamp((-16,5,8),(.28,.50,1),5200,8)

def paint(name, rgb, metal=.55, rough=.31, emit=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    p = mat.node_tree.nodes.get("Principled BSDF").inputs
    p["Base Color"].default_value = (*rgb, 1)
    p["Metallic"].default_value = metal
    p["Roughness"].default_value = rough
    if emit:
        p["Emission Color"].default_value = (*rgb, 1)
        p["Emission Strength"].default_value = emit
    return mat

carbon = paint("Carbon",(.009,.014,.027),.56)
rubber = paint("Rubber",(.005,.007,.012),.1,.56)
armor = paint("Titanium",(.072,.102,.167),.72)
edge = paint("Ceramic",(.21,.29,.40),.68)
silver = paint("Brushed steel",(.4,.5,.61),.82)
copper = paint("Brass",(.66,.28,.036),.73)
hostile = paint("Oxblood",(.23,.012,.03),.68)
red = paint("Crimson",(.55,.021,.05),.48)
amber = paint("Sodium",(1,.46,.026),.18,.23,3)
ice = paint("Ion",(.015,.65,1),.35,.2,4)
blue = paint("Arc",(.018,.16,1),.42,.24,6)
hot = paint("Plasma",(1,.90,.55),.1,.26,7)
pink = paint("Laser",(1,.006,.048),.18,.22,5)
mint = paint("Recovery",(.05,1,.59),.16,.22,3)
glass = paint("Cryo",(.018,.34,.74),.32,.13,.8)
cache = {}
root = Matrix.Identity(4)
models = []

def at(v):
    return Matrix.Translation(Vector(v))

def rot(a):
    return Matrix.Rotation(a, 4, 'Z')

def mesh(name, verts, faces, mat, bevel):
    key = (name, mat.name, bevel)
    if key not in cache:
        m = bpy.data.meshes.new(str(name))
        m.from_pydata(verts, [], faces)
        m.materials.append(mat)
        bm = bmesh.new()
        bm.from_mesh(m)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        if bevel:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2,
                            affect='EDGES', clamp_overlap=True)
        bm.to_mesh(m)
        bm.free()
        m.update()
        cache[key] = m
    return cache[key]

def part(m, transform):
    ob = bpy.data.objects.new(m.materials[0].name, m)
    sc.collection.objects.link(ob)
    ob.matrix_world = root @ transform
    models.append(ob)

def box(pos, size, mat, bevel=.021, angles=(0,0,0)):
    x,y,z = [a/2 for a in size]
    v = [(i*x,j*y,k*z) for k in [-1,1] for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    f = [(0,1,2,3),(4,5,6,7)] + [(i,(i+1)%4,4+(i+1)%4,4+i) for i in range(4)]
    m = mesh(tuple(size), v, f, mat, min(bevel,min(size)*.35))
    part(m,at(pos) @ Euler(angles).to_matrix().to_4x4())

def cyl(pos, r, h, mat, n=16, top=None, direction=(0,0,1), bevel=.012):
    t = r if top is None else top
    v = [(a*cos((i+.5)*2*pi/n),a*sin((i+.5)*2*pi/n),z)
         for a,z in [(r,-h/2),(t,h/2)] for i in range(n)]
    f = [list(range(n)), list(range(n,2*n))]
    f += [(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]
    m = mesh((r,t,h,n),v,f,mat,min(bevel,h*.3,r*.35))
    part(m,at(pos) @ Vector(direction).to_track_quat('Z','Y').to_matrix().to_4x4())

def rod(a,b,r,mat,n=10):
    d = Vector(b)-Vector(a)
    cyl(Vector(a)+d*.5,r,round(d.length,5),mat,n,direction=d)

def ring(z,r,thickness,mat,n=28):
    for i in range(n):
        a,b = i*2*pi/n,(i+1)*2*pi/n
        rod((r*cos(a),r*sin(a),z),(r*cos(b),r*sin(b),z),thickness,mat,6)

def base():
    global root
    origin=root
    root=origin @ rot(-.46)
    for z,r,t,h,m in [(.053,1.17,1.17,.10,carbon),(.138,1.16,1.10,.10,edge),
                      (.204,1.06,1.06,.07,rubber),(.405,1.035,.815,.38,armor),
                      (.61,.834,.796,.05,edge),(.66,.75,.75,.07,carbon),
                      (.732,.66,.62,.084,silver),(.784,.61,.61,.035,rubber)]:
        cyl((0,0,z),r,h,m,8,t)
    for i in range(8):
        root=origin @ rot(-.46+i*pi/4)
        box((.89,0,.414),(.09,.57,.32),carbon,.02,(0,-.51,0))
        if i%2==0:
            for k in [-1,1]:
                box((.945,k*.112,.406),(.055,.19,.082),amber,.009,(0,-.51,0))
            box((.916,0,.498),(.036,.43,.028),copper,.008,(0,-.51,0))
        else:
            for k in [-1,1]:
                rod((.962,.115*k,.32),(.873,0,.51),.022,amber)
                box((.92,.26*k,.415),(.18,.105,.48),edge,.02,(0,-.51,0))
                cyl((1.035,.26*k,.31),.033,.035,silver,8,direction=(1,0,0))
        box((.788,.34,.42),(.29,.134,.39),armor,.023,(0,-.47,0))
        cyl((.681,.32,.627),.031,.038,silver,8)
    root=origin

def weapon(name,angle):
    global root
    home=root
    base()
    root=home @ rot(angle)
    if name in ('archer','cannon','sniper'):
        cyl((0,0,.86),.5,.128,armor,12,.47)
        cyl((0,0,.95),.34,.068,carbon)
        for k in [-1,1]:
            box((-.065,k*.235,1.172),(.415,.125,.59),armor,.038,(0,-.21,0))
            cyl((0,k*.32,1.32),.132,.087,carbon,12,direction=(0,1,0))
            cyl((0,k*.375,1.32),.087,.05,copper,10,direction=(0,1,0))
            cyl((0,k*.406,1.32),.046,.03,silver,8,direction=(0,1,0))
        box((-.13,0,1.516),(.98,.57,.365),carbon,.065)
        for k in [-1,1]:
            box((-.195,.3*k,1.55),(.78,.09,.315),armor,.04)
            box((-.2,.29*k,1.70),(.62,.12,.064),edge)
            for x in [-.42,-.31,-.20]:
                box((x,k*.356,1.545),(.05,.025,.16),rubber,.005,(0,.22,0))
            box((.034,k*.355,1.553),(.17,.02,.044),amber,.004)
        box((-.22,0,1.71),(.57,.415,.105),edge)
        box((-.22,0,1.765),(.39,.23,.028),armor)
    if name=='archer':
        # Swept crescent limbs, split riser, draw cables and bolt.
        for s in [-1,1]:
            for k in [0,1]:
                path=[(.28-k*.055,s*.155,1.55),(.45-k*.055,s*.55,1.56),
                      (.42-k*.055,s*.855,1.6),(.185-k*.055,s*1.14,1.65),
                      (-.19-k*.055,s*1.34,1.69)]
                for a,b in zip(path,path[1:]):
                    rod(a,b,.087 if k==0 else .042,edge if k==0 else ice)
            rod((-.19,s*1.34,1.69),(-.8,0,1.665),.019,ice)
            cyl((-.19,s*1.34,1.685),.067,.14,carbon)
            cyl((-.19,s*1.34,1.765),.04,.025,ice)
            rod((.10,s*.4,1.52),(.39,s*.8,1.57),.045,copper)
            box((.19,s*.11,1.668),(1.5,.08,.082),silver)
        rod((-.855,0,1.75),(1.14,0,1.75),.041,ice)
        cyl((1.195,0,1.75),.104,.31,ice,6,.012,(1,0,0))
        cyl((.28,0,1.768),.131,.064,carbon)
        cyl((.28,0,1.819),.09,.059,ice)
    elif name=='cannon':
        for x,r,h,m in [(-.49,.315,.34,armor),(.26,.37,.24,edge),(.428,.341,.114,copper),
                        (.757,.293,.59,armor),(1.049,.34,.25,carbon),(1.215,.36,.14,copper),
                        (1.3,.30,.045,rubber),(1.325,.218,.044,amber),(1.35,.17,.03,carbon)]:
            cyl((x,0,1.565),r,h,m,16,direction=(1,0,0))
        for a in range(8):
            phi=a*pi/4
            box((.757,.285*cos(phi),1.565+.285*sin(phi)),(.45,.068,.071),edge,.018,(phi,0,0))
        box((-.28,0,1.87),(.43,.32,.076),carbon)
        for i in range(3):
            box((-.418+i*.14,0,1.922),(.078,.24,.042),amber)
    elif name=='sniper':
        box((-.62,0,1.62),(.67,.59,.535),armor,.078)
        for k in [-1,1]:
            box((.633,k*.12,1.6),(1.55,.158,.182),edge,.03)
            box((.626,k*.212,1.59),(1.427,.026,.05),ice,.008)
            box((-.61,k*.303,1.62),(.55,.043,.065),ice)
            box((-.558,k*.276,1.832),(.627,.13,.166),silver)
        rod((-.2,0,1.6),(1.462,0,1.6),.082,amber)
        box((1.235,0,1.6),(.29,.458,.265),carbon)
        box((1.405,0,1.6),(.049,.286,.174),hot)
        box((.075,0,1.814),(.48,.156,.12),carbon)
        cyl((.239,0,1.814),.079,.25,ice,12,direction=(1,0,0))
    elif name=='mage':
        for z,r,h,m in [(.86,.594,.15,copper),(.96,.523,.10,carbon),(1.34,.316,.79,amber),
                        (1.785,.554,.158,copper),(1.92,.593,.131,armor),
                        (2.016,.452,.08,silver),(2.09,.32,.092,amber)]:
            cyl((0,0,z),r,h,m)
        for i in range(8):
            root=home @ rot(i*pi/4+.15)
            box((.431,0,1.379),(.12,.102,.88),armor)
            box((.498,0,1.379),(.03,.055,.68),copper)
            box((.585,0,1.86),(.078,.137,.106),amber)
        root=home
        for i in range(3):
            ring(1.1+i*.19,.372,.021,hot,16)
    elif name=='frost':
        cyl((0,0,.897),.586,.247,armor,8,.43)
        cyl((0,0,1.02),.422,.071,ice)
        cyl((0,0,1.625),.356,1.184,glass,6,.445)
        cyl((0,0,2.412),.445,.4,ice,6,.01)
        for i in range(6):
            root=home @ rot(i*pi/3+pi/6)
            rod((.356,0,1.08),(.449,0,2.212),.018,ice)
            rod((.449,0,2.212),(0,0,2.619),.015,hot)
            rod((.449,0,2.21),(.386,0,1.603),.031,ice)
            box((.535,0,1.06),(.173,.171,.504),edge,.02,(0,.18,0))
    else:
        for z,r,h,t,m in [(.86,.55,.16,.49,edge),(1.24,.454,.68,.276,armor),
                          (1.84,.24,.55,.19,carbon),(2.25,.178,.37,.087,edge),
                          (2.51,.087,.19,.008,blue)]:
            cyl((0,0,z),r,h,m,10,t)
        for i in range(8):
            root=home @ rot(i*pi/4)
            rod((.431,0,.921),(.25,0,1.64),.06,carbon)
            rod((.455,0,.99),(.285,0,1.56),.02,blue)
        root=home
        for i in range(4):
            z=1.62+i*.166
            cyl((0,0,z),.29,.064,copper)
            ring(z,.48-i*.046,.028,blue)
            ring(z+.018,.48-i*.046,.014,ice)
    root=home

def actor(kind,angle,phase):
    global root
    root = root @ rot(angle)
    m = root
    boss = kind.startswith("Boss")
    drone = kind in ("BossDragon","Chronophage","BossSingularity","FlyingDrone","BossSwarmCarrier","ManaLeech","BossPhantom")
    brute = kind in ("VoidSentinel","BossEmperor","BossBrood","BroodEngine","PrismGuardian","Splitter","BossColossus","BossArchon","HeavyBrute","ArmoredTank","BossShieldBrute","BossRegenerator")
    scout = kind in ("Ghostblade","Dashling","PhaseRunner","FastScout","SwarmMinion")
    paintjob = hostile if not scout else red
    energy = mint if kind=="BossRegenerator" else (amber if kind=="BossShieldBrute" else pink)
    z = .79 + .044*cos(phase*2)
    w = .534 if brute else (.346 if scout else .46)
    if not drone:
        for side in (-1,1):
            for step in ([-1,0,1] if brute else [-1,1]):
                beat = phase + (pi if (step==1) != (side==1) else 0) + (pi if step==0 else 0)
                hip = (.39*step,w*side,z-.161)
                knee = (.78*step+.105*cos(beat),.724*side,.776+.12*sin(beat))
                ankle = (1.046*step+.21*cos(beat),1.04*side,.29+.19*max(0,sin(beat)))
                foot = (1.105*step+.22*cos(beat),1.065*side,.017+.21*max(0,sin(beat)))
                rod(hip,knee,.143,carbon)
                cyl(knee,.155,.22,paintjob,8)
                rod(knee,ankle,.102,armor)
                rod((knee[0],knee[1]+.091*side,knee[2]),(ankle[0],ankle[1]+.065*side,ankle[2]),.037,energy)
                rod(ankle,foot,.081,carbon)
    box((0,0,z), (1.654,2*w,.55),carbon,.17)
    box((-.06,0,z+.216),(1.55,1.98*w,.268),paintjob,.098)
    box((.794,0,z+.039),(.15,w*1.57,.15),energy)
    box((.87,0,z+.055),(.04,w,.062),hot)
    for s in [-1,1]:
        box((-.095,s*w,z+.024),(1.13,.167,.29),armor,.061)
        box((.011,s*(w+.09),z+.061),(.804,.029,.077),energy)
        box((.22,s*w*.664,z+.341),(.774,.27,.154),paintjob,.051)
        box((.171,s*w*.664,z+.421),(.377,.078,.029),energy)
        for k in range(3):
            box((-.662+k*.126,s*w*.5,z+.358),(.069,.24,.049),rubber,.01)
        if drone:
            box((0,.756*s,z),(.516,.738,.206),armor)
            for k in [-1,1]:
                cyl((.57*k,.96*s,z),.418,.302,hostile,10)
                cyl((.57*k,.96*s,z+.16),.351,.077,energy,10)
                cyl((.57*k,.96*s,z+.205),.258,.064,rubber)
                box((.57*k,.96*s,z+.25),(.617,.11,.041),edge,.01,(0,0,phase*.5))
        if brute:
            box((-.14,w*s,z+.282),(.675,.35,.281),armor,.045)
            box((-.133,(w+.177)*s,z+.286),(.444,.04,.074),energy)
            rod((.01,w*s,z+.394),(1.061,w*s,z+.394),.091,carbon)
            rod((.989,w*s,z+.394),(1.077,w*s,z+.394),.106,red)
        if kind=="FastScout":
            rod((-.36,w*s,z+.25),(-1.185,w*s,z+.453),.084,energy)
    # Mechanically distinct dorsal hardware, visible from all three bearings.
    lift = .07*sin(phase)
    if kind == "Restorer":
        cyl((0,0,z+.49),.335,.32,carbon,8)
        for angle in (0,pi/2):
            box((0,0,z+.69+lift),(.79,.21,.13),mint,.03,(0,0,angle))
    elif kind == "Splitter":
        for i in (-1,0,1):
            cyl((i*.44,0,z+.47+lift*i),.20,.34,armor,6)
            cyl((i*.44,0,z+.67+lift*i),.153,.07,amber,6)
    elif kind == "WardWeaver":
        for sign in (-1,1):
            rod((0,.25*sign,z+.25),(0,.56*sign,z+.75+lift),.095,armor)
        ring(z+.80+lift,.59,.06,mint,6)
    elif kind in ("Dashling","PhaseRunner"):
        for sign in (-1,1):
            rod((.36,.12*sign,z+.36),(-.69,.55*sign,z+.49+lift),.084,amber)
        if kind == "PhaseRunner":
            ring(z+.62+lift,.55,.042,pink,12)
    elif kind == "ManaLeech":
        for i in (-1,0,1):
            rod((.23,i*.24,z+.29),(1.32,.37*i,z+.28+lift),.07,amber)
    elif kind == "BossColossus":
        for i in (-1,0,1):
            box((.96,.47*i,z+.15),(.26,.41,1.19),armor,.043)
            box((1.1,.47*i,z+.17),(.055,.32,.13),amber)
    elif kind == "BossPhantom":
        for i in (-1,1):
            rod((0,.25*i,z+.4),(-.89,.87*i,z+.75+lift),.135,carbon)
            rod((0,.25*i,z+.5),(-.89,.87*i,z+.85+lift),.063,mint)
    elif kind == "BossArchon":
        for i in (-1,1):
            cyl((-.15,.68*i,z+.42),.245,.58,armor,8)
            cyl((-.15,.68*i,z+.76+lift),.195,.12,mint if i==1 else amber,8)
    elif kind == "PrismGuardian":
        for i in range(3):
            a = i*2*pi/3 + phase*.5
            cyl((.43*cos(a),.43*sin(a),z+.56),.212,.52,mint,3,.035)
    elif kind in ("Nullcaster","BossNull"):
        for sign in (-1,1):
            rod((0,sign*.2,z+.2),(0,sign*.63,z+.96+lift),.115,carbon)
            cyl((0,sign*.63,z+.96+lift),.143,.1,pink,6)
        ring(z+.74+lift,.83 if boss else .48,.043,pink,8)
    elif kind in ("Ghostblade","BossDragon"):
        for sign in (-1,1):
            for i in range(3 if boss else 1):
                rod((.54,sign*.26,z+.26),(-.71+i*.32,sign*(1.27-.16*i if boss else .72),z+.65+lift*3),.105,mint if i==0 else armor,4)
    elif kind in ("BroodEngine","BossBrood"):
        for sign in (-1,1):
            for i in range(3 if boss else 2):
                x = -.46+.4*i
                cyl((x,sign*.59,z+.42),.19,.59,armor,6)
                cyl((x,sign*.59,z+.75+lift),.14,.09,amber,6)
    elif kind in ("Chronophage","BossTime"):
        ring(z+.81,.75,.044,amber,12)
        for i in range(12 if boss else 4):
            a = i*pi/(6 if boss else 2)
            cyl((.75*cos(a),.75*sin(a),z+.84),.058,.18,mint,6)
        rod((0,0,z+.88),(.61*cos(phase),.61*sin(phase),z+.88),.066,amber)
    elif kind in ("VoidSentinel","BossEmperor"):
        for i in range(6 if boss else 3):
            a = i*pi/(3 if boss else 1.5)+phase*.5
            box((.79*cos(a),.79*sin(a),z+.19+lift),(.15,.46,.93),armor,.04,(0,0,a))
            box((.88*cos(a),.88*sin(a),z+.19+lift),(.04,.33,.12),pink,.01,(0,0,a))
    elif kind == "BossSingularity":
        for i in range(3):
            ring(z+.33+i*.28+lift,1.05-i*.18,.055,pink if i==1 else mint,12)
        cyl((0,0,z+.97),.35,.46,carbon,8,.05)
    if boss:
        cyl((0,0,z+.432),.485,.25,armor,8)
        cyl((0,0,z+.592),.377,.118,energy,8)
        cyl((0,0,z+.712),.236,.15,carbon,8)
        if kind=="BossShieldBrute":
            box((1.054,0,z),(.142,1.522,.88),armor,.064)
            for s in [-1,0,1]:
                box((1.142,s*.395,z),(.05,.22,.625),energy)
        if kind=="BossRegenerator":
            ring(z+.85,.57,.036,mint,20)

def render(name, cols, rows, res, span, height, draw):
    global root
    if os.getenv('ONLY') and name not in os.getenv("ONLY").split(','):
        return
    print("Building",name,flush=True)
    for j in range(rows):
        for i in range(cols):
            center = right*((i-(cols-1)*.5)*span) + up*(((rows-1)*.5-j)*span)
            root = at(center - Vector((0,0,height)))
            draw(i,j)
    cam.data.ortho_scale = span * max(cols,rows)
    sc.render.resolution_x,sc.render.resolution_y = res*cols,res*rows
    sc.render.resolution_percentage=100
    sc.render.filepath=str(OUT/(name+'.png'))
    if os.getenv("BLENDS"):
        path=Path(os.environ["BLENDS"]).resolve()
        path.mkdir(parents=True,exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(path/(name+'.blend')),compress=True,copy=True)
    bpy.ops.render.render(write_still=True)
    bpy.data.batch_remove(ids=models)
    models.clear()

for name in (() if os.getenv('CANDIDATES') == '1' else ('archer','sniper','cannon','lightning','frost','mage')):
    directions = 4 if name in ('archer','sniper','cannon') else 1
    render(name,directions,directions,256,3.42,1.05,
           lambda i,j: weapon(name, -(j*4+i)*pi/8))
# Never mix unreviewed renders into the shipped output directory.
candidates = ('Dashling','Splitter','Restorer','WardWeaver','PhaseRunner','ManaLeech',
              'BossColossus','BossPhantom','BossArchon',
              'PrismGuardian','Nullcaster','Ghostblade','BroodEngine','Chronophage','VoidSentinel','BossBrood','BossNull','BossDragon','BossTime','BossEmperor','BossSingularity')
if os.getenv("CANDIDATES") == "1":
    OUT = Path(os.getenv("CANDIDATE_OUT", "build/arcana-review")).resolve()
    OUT.mkdir(parents=True, exist_ok=True)
    for kind in candidates:
        render(kind,4,3,384 if kind.startswith("Boss") else 256,3.49,.68,
               lambda i,j: actor(kind, (0,-pi/2,pi/2)[j], i*pi/2))

for kind in ('Enemy','ArmoredTank','HeavyBrute','FlyingDrone','FastScout','SwarmMinion',
             'BossShieldBrute','BossSwarmCarrier','BossRegenerator'):
    if os.getenv("CANDIDATES") == "1":
        break
    render(kind,4,3,384 if kind.startswith("Boss") else 256,3.49,.68,
           lambda i,j: actor(kind, (0,-pi/2,pi/2)[j], i*pi/2))
