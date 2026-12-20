"""Rebuild the shared Safety First rig. Run Blender 5.3 -b -t 4 -P scripts/blender/build_characters.py.
Metres, Z up, forward -Y (+Z after glTF conversion). All action travel is in-place.
"""
from math import acos, atan2, cos, hypot, pi, radians, sin
from pathlib import Path

import bpy
import sys
from mathutils import Vector, Euler

ROOT = Path(__file__).resolve().parents[2]
MODELS = ROOT / 'content/shared/construction/models'
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 30
scene.frame_start = 1
colors = {
    'Shirt': '243856', 'Skin': 'bc805f', 'Vest': 'ff7714', 'Helmet': 'ffc216',
    'Pants': '233551', 'Boots': '262c35', 'Hair': '291f1c', 'Tape': 'e0eaed',
    'Trim': '141f30', 'Rubber': '161b22', 'Stitch': 'b64612', 'Lips': '713e33',
    'White': 'efece2', 'Badge': '2b526c', 'Grip': '354757', 'Amber': 'ef9833',
}
materials = {}
for key, color in colors.items():
    mat = bpy.data.materials.new(key)
    mat.diffuse_color = [((x / 255 + .055) / 1.055)**2.4 for x in bytes.fromhex(color)] + [1]
    mat.roughness = .74
    if key in ('Tape', 'Helmet', 'Boots'):
        mat.roughness = .34
    if key == 'Tape':
        mat.metallic = .32
    shader = mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value = mat.diffuse_color
    shader.inputs['Roughness'].default_value = mat.roughness
    shader.inputs['Metallic'].default_value = mat.metallic
    materials[key] = mat

# One mesh per removable part. Contoured cross-sections carry the joint weights.
parts = {}
def start(name):
    global verts, faces, slots, weights
    verts, faces, slots, weights = parts.setdefault(name, ([], [], [], []))


def surface(points, polygons, color, bone):
    offset = len(verts)
    verts.extend(points)
    for point in points:
        w = bone(point[2]) if callable(bone) else bone
        weights.append({w: 1} if isinstance(w, str) else w)
    faces.extend([tuple(offset + v for v in f) for f in polygons])
    slots.extend([color] * len(polygons))


def blend(a, b, z, width):
    def weight(h):
        t = max(0, min(1, .5 + (h - z) / width))
        return {a: 1 - t, b: t}
    return weight


def loft(color, bone, rows, n=16, power=1, folds=0):
    # Rows bottom to top: height, half width, depth, centre X and Y.
    points, polys = [], []
    def shape(t):
        return abs(t)**power * (-1 if t < 0 else 1)
    for k, row in enumerate(rows):
        z, w, d, x, y = (*row, *([0] * (5-len(row))))
        for i in range(n):
            a = 2*pi*i/n
            r = 1 + folds * sin(a*4 + k*1.7)
            points.append((x+w*r*shape(sin(a)), y-d*r*shape(cos(a)), z))
            if k:
                j = k*n+i
                nxt = k*n+(i+1)%n
                polys.append((j-n, nxt-n, nxt, j))
    polys.extend([tuple(reversed(range(n))), tuple(range(len(points)-n, len(points)))])
    surface(points, polys, color, bone)


def ball(color, bone, center, radii, angle=0, n=10):
    x, y, z = center
    w, d, h = radii
    rows = []
    for i in range(7):
        a = (i-3)*.5
        rows.append((z+h*sin(a), w*cos(a), d*cos(a), x, y))
    first = len(verts)
    loft(color, bone, rows, n)
    if angle:
        spin = Euler((0, radians(angle), 0)).to_matrix()
        for i in range(first, len(verts)):
            verts[i] = spin @ (Vector(verts[i])-Vector(center)) + Vector(center)


def box(color, bone, center, size, angle=(0, 0, 0)):
    spin = Euler(tuple(map(radians, angle))).to_matrix()
    points = [spin @ Vector((x*size[0]/2, y*size[1]/2, z*size[2]/2)) + Vector(center)
              for z in (-1, 1) for x, y in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    surface(points, [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)], color, bone)


sides = [(1, '.L'), (-1, '.R')]
torso = blend('Pelvis', 'Chest', 1.07, .27)
start('Uniform')
loft('Pants', 'Pelvis', [(.815,.149,.078),(.85,.183,.115),(.94,.187,.125),(1.01,.16,.105)], 20, .8)
loft('Shirt', torso, [(.93,.181,.116),(.98,.19,.134),(1.02,.18,.126),(1.08,.176,.12),
                      (1.19,.182,.124),(1.31,.209,.135),(1.395,.223,.115),
                      (1.434,.19,.10),(1.471,.09,.078)], 24, .84, .02)
loft('Trim', 'Pelvis', [(.938,.19,.137),(.983,.193,.138)], 20, .85)
box('Tape', 'Pelvis', (0,-.14,.96), (.06,.01,.036))
loft('Skin', 'Chest', [(1.41,.081,.077),(1.56,.068,.07)])
loft('Trim', 'Chest', [(1.424,.111,.095),(1.47,.091,.092),(1.499,.087,.084)])
for s, suffix in sides:
    leg = blend('Shin'+suffix, 'Thigh'+suffix, .51, .16)
    x = .109*s
    loft('Pants', leg, [(z,w,d,x,y) for z,w,d,y in [
        (.145,.063,.066,0),(.32,.071,.076,0),(.355,.08,.079,0),(.38,.092,.088,0),
        (.413,.08,.078,0),(.46,.087,.083,0),(.485,.086,.092,-.008),(.526,.084,.098,-.01),
        (.55,.09,.089,0),(.59,.082,.09,0),(.695,.095,.104,0),(.78,.103,.114,0),
        (.884,.105,.118,0),(.93,.091,.098,0)]], 14, .87, .047)
    box('Pants','Thigh'+suffix, (.193*s,0,.69), (.024,.134,.14), (0,0,0))
    box('Trim','Thigh'+suffix, (.204*s,0,.744), (.005,.135,.009))
    box('Pants','Thigh'+suffix, (.204*s,0,.768), (.012,.138,.04))
    arm = blend('Forearm'+suffix, 'UpperArm'+suffix, 1.105, .15)
    loft('Shirt', arm, [(z,w,d,s*a,y) for z,w,d,a,y in [
        (.842,.045,.043,.304,-.064),(.895,.063,.056,.303,-.053),(.92,.061,.06,.299,-.045),
        (.99,.069,.067,.288,-.027),(1.055,.072,.066,.277,-.008),(1.095,.064,.064,.272,0),
        (1.126,.076,.073,.264,0),(1.18,.072,.079,.251,0),(1.3,.082,.09,.226,0),
        (1.37,.083,.091,.211,0),(1.42,.058,.068,.203,0),(1.435,.027,.04,.196,0)]], 14, 1, .045)
    loft('Tape', 'UpperArm'+suffix, [(1.191,.081,.086,s*.248,0),(1.238,.083,.09,s*.238,0)])
    loft('Trim', 'Forearm'+suffix, [(.827,.046,.046,s*.305,-.066),(.881,.063,.058,s*.302,-.06)])
    for gloves in (False, True):
        start('Gloves' if gloves else 'Hands')
        hand = 'Hand'+suffix
        cloth = 'Grip' if gloves else 'Skin'
        tips = 'Rubber' if gloves else 'Skin'
        if gloves:
            loft('Amber',hand,[(.797,.049,.053,s*.31,-.07),(.855,.055,.054,s*.305,-.063)],12)
        loft(cloth, hand, [(.733,.029,.049,s*.318,-.09),(.79,.035,.055,s*.314,-.082),
                           (.848,.033,.04,s*.305,-.065)],12,.83)
        for finger, length in enumerate((.07,.084,.078,.059)):
            y = -.129+finger*.025
            loft(tips,hand,[(.742-length,.008,.01,s*.302,y),(.764-length,.013,.012,s*.31,y),
                            (.751,.012,.013,s*.318,y)],8)
        ball(tips,hand,(s*.29,-.128,.755),(.016,.02,.049),s*19,8)
    for boots in (False, True):
        start('Boots' if boots else 'Shoes')
        foot = 'Foot'+suffix
        color = 'Boots' if boots else 'Grip'
        loft('Rubber',foot,[(.002,.079,.141,x,-.053),(.014,.085,.149,x,-.053),
                            (.042,.086,.15,x,-.053)],16,.63)
        loft(color,foot,[(.04,.085,.149,x,-.053),(.078,.084,.145,x,-.05),
                          (.102,.08,.134,x,-.04),(.122,.078,.106,x,-.016),
                          (.16,.073,.086,x,0),(.19,.074,.08,x,0)],16,.73)
        if boots:
            loft(color,'Shin'+suffix,[(.12,.077,.085,x,0),(.176,.08,.085,x,0),
                 (.21,.077,.081,x,0),(.29,.086,.092,x,0),(.343,.096,.097,x,0)],16,.88)
            loft('Rubber','Shin'+suffix,[(.33,.098,.1,x,0),(.353,.099,.1,x,0)],16,.87)
            box('Amber','Shin'+suffix,(x+s*.095,0,.321),(.008,.032,.025))
        else:
            for k in range(3):
                box('Trim',foot,(x,-.109+.013*k,.12+.013*k),(.092,.011,.011))
    start('Uniform')

start('Vest')
# Reflective tape follows the chest contour all the way over each shoulder.
vest = [(.941,.195,.147),(.957,.2,.149),(1.06,.195,.144),(1.145,.19,.137),
        (1.195,.197,.14),(1.32,.219,.153),(1.396,.224,.129),(1.444,.195,.104),(1.467,.11,.088)]
loft('Vest', torso, vest, 32, .8)
loft('Tape', torso, [(1.145,.194,.141),(1.195,.201,.144)], 32, .8)
loft('Stitch', torso, [(.94,.196,.149),(.951,.202,.152)],32,.8)
for s, suffix in sides:
    for back in (-1, 1):
        rows = []
        for z,w,d in vest[4:]:
            mid = .092 + .1*(z-1.2)
            if z > 1.45:
                mid = .114
            for x in [mid-.023, mid+.023]:
                depth = d * max(.02, 1-(x/w)**2.5)**.4 + .006
                if z > 1.45:
                    depth = 0
                rows.append((s*x,back*depth,z))
        strips = [(i,i+1,i+3,i+2) for i in range(0,len(rows)-2,2)]
        surface(rows, strips if s*back < 0 else [p[::-1] for p in strips], 'Tape', torso)
    # Double-stitched pocket and flap, angled to sit against the abdomen.
    box('Stitch',torso,(s*.09,-.131,1.045),(.137,.023,.131),(0,0,s*17))
    box('Vest',torso,(s*.09,-.134,1.048),(.131,.023,.127),(0,0,s*17))
    box('Vest',torso,(s*.091,-.138,1.093),(.14,.025,.036),(0,0,s*17))
    box('Stitch',torso,(s*.09,-.151,1.074),(.133,.004,.005),(0,0,s*17))
    box('Tape',torso,(s*.09,-.154,1.09),(.011,.005,.011),(0,0,s*17))
for idx, (z,w,d) in enumerate(vest[:-1]):
    z2, _, d2 = vest[idx+1]
    box('Trim',torso,(0,-(d+d2)/2-.005,(z+z2)/2),(.012,.007,hypot(z2-z,d-d2)+.002),
        (atan2(d2-d,z2-z)*180/pi,0,0))
box('Tape','Chest',(0,-.152,1.39),(.018,.012,.04))
start('IDCard')
box('Badge','Chest',(.146,-.131,1.306),(.071,.012,.088),(0,0,31))
box('White','Chest',(.15,-.138,1.3),(.06,.008,.061),(0,0,31))
box('Badge','Chest',(.147,-.145,1.306),(.024,.007,.024),(0,0,31))

# Faces retain one eye line and temple width for the interchangeable eye and ear protection.
head = 'Head'
for idx,(jaw, cheek, brow) in enumerate([(.067,.093,6),(.058,.089,2),(.073,.096,10),(.063,.095,-4)]):
    start('Face'+str(idx))
    loft('Skin',head,[(1.495,.034,.039,0,-.051),(1.511,jaw*.82,.064,0,-.034),
         (1.542,jaw,.082,0,-.017),(1.581,cheek*.94,.095,0,-.006),
         (1.606,cheek,.102,0,0),(1.627,.091,.1),(1.65,.092,.106),
         (1.682,.092,.106),(1.713,.082,.091),(1.741,.056,.069),(1.75,.024,.035)],24,.86)
    loft('Skin',head,[(1.565,.012,.009,0,-.104),(1.578,.018,.018,0,-.108),
         (1.59,.012,.017,0,-.106),(1.635,.009,.008,0,-.1)],10)
    for s,_ in sides:
        ball('Skin',head,(s*.091,0,1.593),(.018,.02,.033))
        ball('Lips',head,(s*.103,-.007,1.593),(.005,.012,.018))
        ball('White',head,(s*.038,-.097,1.62),(.018,.006,.008),s*2)
        ball('Hair',head,(s*.037,-.102,1.62),(.007,.004,.008))
        ball('White',head,(s*.035,-.106,1.623),(.002,.001,.002),n=6)
        box('Hair',head,(s*.039,-.101,1.641),(.043,.008,.008),(0,-s*brow,s*13))
        box('Hair',head,(s*.039,-.101,1.628),(.034,.004,.003),(0,0,s*13))
    ball('Lips',head,(0,-.101,1.544),(.026,.004,.0035))
    ball('Skin',head,(0,-.098,1.537),(.021,.005,.005))

for idx in range(4):
    start('Cut'+str(idx))
    loft('Hair',head,[(1.66,.093,.11),(1.694,.098,.113),(1.73,.088,.103),
                      (1.751,.061,.073),(1.759,.026,.032)],20)
    ball('Hair',head,(0,.065,1.647),(.092,.059,.096))
    for s,_ in sides:
        ball('Hair',head,(s*.085,.008,1.65),(.014,.063,.055-idx*.005))
    if idx == 1:  # Side part
        for i in range(5):
            ball('Hair',head,(-.049+i*.023,-.076,1.684+i*.004),(.024,.027,.046),-53)
    elif idx == 2:  # Tight curls
        for i in range(17):
            a = 2*pi*i/17
            ball('Hair',head,(.08*sin(a),.1*cos(a),1.662+.025*cos(a+pi)),(.025,.025,.032),n=8)
    elif idx == 3:  # Tied back
        ball('Hair',head,(0,.119,1.595),(.065,.062,.06))
        ball('Hair',head,(0,.151,1.56),(.048,.039,.048))
start('Mustache')
for s,_ in sides:
    ball('Hair',head,(s*.015,-.102,1.554),(.019,.005,.006),s*13)
start('Stubble')
loft('Hair',head,[(1.492,.035,.04,0,-.052),(1.505,.053,.061,0,-.04),
                  (1.526,.068,.077,0,-.022)],20,.82)
for s,_ in sides:
    ball('Hair',head,(s*.066,-.035,1.544),(.012,.035,.045),s*22)
start('Helmet')
loft('Helmet',head,[(1.673,.119,.141),(1.694,.12,.14),(1.727,.115,.13),
                    (1.763,.095,.111),(1.787,.067,.081),(1.798,.038,.048)],24)
loft('Helmet',head,[(1.667,.131,.163,0,-.019),(1.677,.134,.164,0,-.019),
                    (1.689,.121,.143)],24,.86)
for s in (-1,0,1):
    loft('Helmet',head,[(1.686,.014,.142,s*.052,0),(1.743,.014,.129,s*.048,0),
          (1.78,.014,.094,s*.035,0),(1.805,.014,.041,s*.023,0)],12)
for s,_ in sides:
    box('Helmet',head,(s*.119,.011,1.699),(.015,.061,.032))
    box('Trim',head,(s*.127,.011,1.7),(.003,.042,.01))

# Hazard-specific load, drawn only for the carrying animation.
start('Load')
box('Amber','Chest',(0,-.35,1.175),(.48,.36,.344))
for sign in (-1,1):
    box('Trim','Chest',(.146*sign,-.35,1.175),(.035,.367,.351))
    for z in (1.035,1.314):
        box('Stitch','Chest',(0,-.35,z),(.49,.365,.032))
box('White','Chest',(0,-.535,1.18),(.159,.008,.087))
for x in (-.036,.036):
    box('Trim','Chest',(x,-.541,1.18),(.009,.006,.044))
    for s in (-1,1):
        box('Trim','Chest',(x+s*.008,-.541,1.195),(.009,.006,.025),(0,-s*40,0))


def make_mesh(name, data):
    points, polys, slots, weights = data
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points, [], polys)
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    palette = list(dict.fromkeys(slots))
    for color in palette:
        mesh.materials.append(materials[color])
    for poly, color in zip(mesh.polygons, slots):
        poly.material_index = palette.index(color)
        poly.use_smooth = len(poly.vertices) == 4 and abs(poly.normal.z) < .99
    mesh.update()
    mesh.set_sharp_from_angle(angle=radians(42))
    for i, group in enumerate(weights):
        for bone, amount in group.items():
            if amount:
                vg = obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)
                vg.add([i], amount, 'REPLACE')
    return obj


objects = [make_mesh(name, data) for name, data in parts.items()]
def export(path, selection, animate=False):
    bpy.ops.object.select_all(action='DESELECT')
    for obj in selection:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path), use_selection=True, export_animations=animate,
        export_animation_mode='ACTIONS', export_force_sampling=True, export_optimize_animation_size=True,
        export_yup=True, export_cameras=False, export_lights=False)


if '--crew-only' not in sys.argv:
    for name in ('Helmet','Vest','Boots','Gloves'):
        export(MODELS / ('Visitor'+name+'.glb'), [bpy.data.objects[name]])

# Rebind the inspected shells and harness to the animated worker's skeleton.
for name in ('Helmet', 'Boots'):
    old = bpy.data.objects[name]
    objects.remove(old)
    bpy.data.objects.remove(old, do_unlink=True)
for name, asset in {'Helmet':'OpenHelmet', 'Boots':'OpenBoots', 'Glasses':'VisitorGlasses',
                    'Mask':'VisitorMask', 'Earplugs':'VisitorEarplugs', 'HelmetMuffs':'HelmetMuffs',
                    'Harness':'LinkedHarness'}.items():
    bpy.ops.import_scene.gltf(filepath=str(MODELS / (asset+'.glb')))
    parts_to_bind = [o for o in bpy.context.selected_objects if o.type == 'MESH']
    obj = max(parts_to_bind, key=lambda o: len(o.data.vertices))
    bpy.context.view_layer.objects.active = obj
    if len(parts_to_bind) > 1:
        bpy.ops.object.join()
    obj.name = name
    obj.data.transform(obj.matrix_world)
    obj.parent = None
    obj.matrix_world.identity()
    for slot in obj.material_slots:
        if slot.material and slot.material.name.split('.')[0] in ('Helmet','Boots'):
            slot.material = bpy.data.materials[slot.material.name.split('.')[0]]
    for v in obj.data.vertices:
        bone = head
        if name == 'Boots':
            bone = ('Shin' if v.co.z > .18 else 'Foot') + ('.L' if v.co.x > 0 else '.R')
        if name == 'Harness':
            v.co.y *= .88
            if v.co.z > 1.38:
                v.co.z -= .042 * min(1, (v.co.z-1.38) / .134)
            bone = torso(v.co.z)
            if v.co.z < .89:
                bone = 'Thigh.L' if v.co.x > 0 else 'Thigh.R'
        for key, weight in (bone.items() if isinstance(bone,dict) else [(bone,1)]):
            if weight:
                group = obj.vertex_groups.get(key) or obj.vertex_groups.new(name=key)
                group.add([v.index], weight, 'REPLACE')
    objects.append(obj)


rig = bpy.data.objects.new('CrewRig', bpy.data.armatures.new('SiteWorker'))
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
rig.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')


def joint(name, point, parent=None):
    bone = rig.data.edit_bones.new(name)
    bone.head = point
    # Parallel local axes keep sagittal flexion on X on both sides.
    bone.tail = Vector(point)+Vector((0,.08,0))
    if parent:
        bone.parent = rig.data.edit_bones[parent]


joint('Pelvis',(0,0,.92))
joint('Chest',(0,0,1.04),'Pelvis')
joint('Head',(0,0,1.475),'Chest')
for s, suffix in sides:
    joint('UpperArm'+suffix,(s*.21,0,1.37),'Chest')
    joint('Forearm'+suffix,(s*.272,0,1.10),'UpperArm'+suffix)
    joint('Hand'+suffix,(s*.305,-.066,.84),'Forearm'+suffix)
    joint('Thigh'+suffix,(s*.109,0,.92),'Pelvis')
    joint('Shin'+suffix,(s*.109,0,.51),'Thigh'+suffix)
    joint('Foot'+suffix,(s*.109,0,.12),'Shin'+suffix)
bpy.ops.object.mode_set(mode='OBJECT')
for obj in objects:
    obj.parent = rig
    obj.modifiers.new('Skinning','ARMATURE').object = rig

rig.animation_data_create()
def rotate(name, pitch=0, roll=0, yaw=0):
    bone = rig.pose.bones[name]
    bone.rotation_quaternion = Euler(tuple(map(radians,(pitch,roll,yaw)))).to_quaternion()


def reach(suffix, wrist, fingers):
    bones = rig.pose.bones
    upper, lower, palm = [bones[k+suffix] for k in ('UpperArm', 'Forearm', 'Hand')]
    # Solve in chest space, independent of world travel and torso animation.
    neck = bones['Head'].bone.head_local
    def head_point(p):
        return neck + bones['Head'].rotation_quaternion @ (Vector(p)-neck)
    target = head_point(wrist)
    start = upper.bone.head_local
    axis = (target-start).normalized()
    length = (target-start).length
    u = lower.bone.head_local-start
    v = palm.bone.head_local-lower.bone.head_local
    along = (length**2 + u.length_squared - v.length_squared)/(2*length)
    pole = Vector((.26 if suffix=='.L' else -.26, -.76, -.72))
    radial = (pole-axis*pole.dot(axis)).normalized()
    elbow = start + along*axis + radial*max(0, u.length_squared-along**2)**.5
    shoulder_rot = u.rotation_difference(elbow-start)
    fore_rot = (shoulder_rot @ v).rotation_difference(target-elbow) @ shoulder_rot
    upper.rotation_quaternion = shoulder_rot
    lower.rotation_quaternion = shoulder_rot.inverted() @ fore_rot
    palm.rotation_quaternion = Vector((0,-.027,-.15)).rotation_difference(
        fore_rot.inverted() @ (head_point(fingers)-target))


def pose(clip, phase, seconds):
    a = phase*2*pi
    sway = sin(a)
    run = clip in ('EvacRun','Fire','Rain')
    moving = run or clip == 'Walk'
    cover = clip == 'DuckCover'
    worry = clip == 'Worried'
    lift = (.17 if run else .105) if moving else 0
    stride = seconds * (2.4 if run else 1.3) / 4
    drop = (.088 if run else .074) - .045*sin(a)**2 if moving else 0
    lean = 12 if run else 3
    tilt = 4*sin(2*a) if moving else 13*sway
    if clip == 'Rain':
        lean, tilt = 19, -6+5*sway
    if cover:
        drop, lean, tilt = .422+.007*sway, 39, 0
    if clip == 'Rest':
        drop, lean, tilt = .406, 22+2*sway, 10*sway
    if clip == 'Carry':
        lean, tilt = -5+sway, 12*sway
    if worry:
        lean, tilt = 8+2*sway, 23*sin(a)+6*sin(2*a)
    pelvis = rig.pose.bones['Pelvis']
    pelvis.location = (0,.19 if cover else 0,-drop)
    pelvis.keyframe_insert('location')
    rotate('Chest', lean+1.1*sway, (1.4 if moving else 1)*sway, -7*cos(a) if moving else 2*sway)
    rotate('Head', 23 if cover else (8 if clip == 'Rain' else -lean*.7+3*cos(a)), 3*sway, tilt)
    for s, suffix in sides:
        # Solve hip and knee for a planted foot during support, with a raised swing arc.
        t = (phase + (0 if s > 0 else .5)) % 1
        y = -.19 if cover else 0
        if clip == 'Rest':
            y = -.445
        h = 0
        if moving:
            if t < .5:
                y = stride*(4*t-1)
            else:
                u = (t-.5)*2
                y = stride*cos(pi*u)
                h = lift*sin(pi*u)**2
        z = .8-drop-h
        r = min(.8,hypot(y,z))
        hip = atan2(y,z)-acos(min(1,(r*r+.41**2-.39**2)/(2*r*.41)))
        knee = pi-acos(max(-1,(.41**2+.39**2-r*r)/(2*.41*.39)))
        rotate('Thigh'+suffix, hip*180/pi)
        rotate('Shin'+suffix, knee*180/pi)
        rotate('Foot'+suffix, -(hip+knee)*180/pi)
        arm = 5 + 2*sway*s
        bend, spread, inward = -7, 0, 0
        if moving:
            arm = (41 if run else 23)*cos(a)*s + (18 if run else 4)
            bend = -68 if run else -18
        if clip == 'Rain' and s == 1:
            arm,bend,spread,inward = -66+3*sway,-104,14,18
        if clip == 'Fire' and s == -1:
            arm,bend,spread,inward = -39+4*sway,-115,12,29
        if cover:
            arm,bend,spread,inward = -100,-105,14,15
        if worry and s == 1:
            arm,bend,spread,inward = -36+4*sway,-111,20,31
        if clip == 'Rest':
            arm,bend,spread,inward = -42,-14,12,8
        if clip == 'Carry':
            arm,bend,spread,inward = -16,-78,4,3
        rotate('UpperArm'+suffix,arm,s*spread,0)
        rotate('Forearm'+suffix,bend,0,-s*inward)
        rotate('Hand'+suffix,-8 if cover else 0,0,0)
        # Aim the wrist in head space so a turn or nod does not separate the
        # shielding hand from the shell. Keep the elbow on the outside of the arm.
        if cover:
            reach(suffix, (s*.168,.015,1.66), (s*.10,-.005,1.809))
        elif clip == 'Rain' and s == 1:
            reach(suffix, (.155,-.163,1.607), (.046,-.177,1.687))
        elif clip == 'Fire' and s == -1:
            reach(suffix, (-.112,-.168,1.485), (-.055,-.151,1.601))
        elif worry and s == 1:
            reach(suffix, (.056,-.15,1.411), (.009,-.125,1.531))
    for bone in rig.pose.bones:
        bone.keyframe_insert('rotation_quaternion')


for clip, frames in [('Survey',120),('Walk',30),('EvacRun',18),('Worried',78),
                     ('Fire',18),('DuckCover',54),('Rain',18),('Rest',90),('Carry',90)]:
    action = bpy.data.actions.new(clip)
    rig.animation_data.action = action
    low, high = 2, -1
    for frame in range(1,frames+2):
        scene.frame_set(frame)
        pose(clip,(frame-1)/frames,frames/30)
        bpy.context.view_layer.update()
        feet = [rig.pose.bones['Foot'+suffix].head for s,suffix in sides]
        assert feet[0].x > feet[1].x
        contact = min(f.z for f in feet)-.12
        low, high = min(low, contact), max(high, contact)
    print(f'{clip}: ankle contact deviation {low:.4f} .. {high:.4f} m')
    action.use_fake_user = True
    rig.animation_data.action = None

scene.frame_set(1)
for bone in rig.pose.bones:
    bone.matrix_basis.identity()
bpy.context.view_layer.update()
export(ROOT / 'content/cases/work_at_height/models/Worker.glb', [rig]+objects, True)

# Leave an editable, fully dressed default in the local Blender working file.
for obj in objects:
    obj.hide_set(obj.name not in ('Uniform','Face0','Cut0','Helmet','Vest','Boots','Gloves','Glasses'))
rig.animation_data.action = bpy.data.actions['Survey']
rig.animation_data.action_slot = rig.animation_data.action.slots[0]
scene.frame_end = 121
scene.frame_set(1)
bpy.context.preferences.filepaths.file_preview_type = 'NONE'
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / '.godot/SiteCrew.blend'))
