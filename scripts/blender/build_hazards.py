"""Rebuild the shared hazard props with Blender 5.3 -b -t 2 -P scripts/blender/build_hazards.py.

Coordinates are metres (right, towards viewer, up). Each prop uses one
vertex-coloured mesh and a common atlas, including its markings and fasteners.
"""
from math import cos, sin, pi, tau, radians
from pathlib import Path
from random import Random
import bpy
import numpy as np
from mathutils import Vector, Euler

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / 'content/shared/hazards'
MODELS = ROOT / 'content/cases/work_at_height/models'
rng = Random(31)
bpy.ops.wm.read_factory_settings(use_empty=True)


def surface_atlas():
    # Longitudinal saw marks, annual rings bending around knots, rough aggregate
    # and a paint strip. Leave a plain strip for lettering and small parts.
    noise = np.random.default_rng(488)
    y, x = np.mgrid[:512, :1024] / 512.
    grain = y + .004*np.sin(x*9 + y*5) + .002*np.cos(x*15 - y*7)
    stain = 0
    for a, b in [(.32,.16), (1.57,.33), (.97,.415), (1.2,.07)]:
        r = ((x-a)*.52)**2 + (y-b)**2
        grain += (y-b)*.85*np.exp(-r/.005)
        stain += np.exp(-r/.00019)*.46 + np.cos(720*np.sqrt(r))*np.exp(-r/.002)*.10
    speckle = noise.normal(size=x.shape)
    wood = .88 + .084*np.sin(240*grain) + .071*np.sin(672*grain) + .035*np.cos(1130*grain) - stain
    wood += .052*speckle + .023*np.sin(1111*x) + .045*np.cos(73*grain)
    paint = .94 + speckle*.047
    for _ in range(570):
        i, j = rng.randrange(280,370), rng.randrange(990)
        paint[i,j:j+rng.randrange(3,32)] *= rng.uniform(.42,.91)
    pixels = np.ones((512,1024,4), dtype=np.float32)
    pixels[:256,:,:3] = wood[:256,:,None]
    pixels[268:380,:,:3] = paint[268:380,:,None]
    pixels[385:488,:,:3] = (.78+.135*speckle[385:488,:,None])
    tex = bpy.data.images.new('Grain',1024,512,alpha=False)
    tex.pixels.foreach_set(np.clip(pixels,0,1).ravel())
    tex.filepath_raw = str(ART/'site_surfaces.png')
    tex.file_format = 'PNG'
    tex.save()


surface_atlas()
black, dark, steel, silver = '17202a','344452','85969d','c7d3d4'
gold, red, white, blue = 'ffb611','dc3020','fff3db','147683'
pine = ['e3aa68','cf8e52','d49a5a','ebba78','bd8755']
verts, faces, shades, coords = [], [], [], []


def face(points, color, uv=None):
    start = len(verts)
    verts.extend((x,-d,z) for x,d,z in points)
    faces.append(list(reversed(range(start,len(verts)))))
    shades.extend([bytes.fromhex(color)]*len(points))
    coords.extend(uv or [(.5,.98)]*len(points))


def box(c, size, color, yaw=0, tilt=0, roll=0, surface='paint', bevel=.005):
    # Octagonal sections and inset ends leave a narrow highlight on sawn edges.
    rot = Euler(tuple(map(radians,(roll,tilt,yaw)))).to_matrix()
    x,y,z = [s/2 for s in size]
    k = min(bevel,x*.4,y*.4,z*.4)
    def ring(a,b,h):
        return [Vector(c)+rot@Vector((u,v,h)) for u,v in
                [(-a+k,-b),(a-k,-b),(a,-b+k),(a,b-k),(a-k,b),(-a+k,b),(-a,b-k),(-a,-b+k)]]
    offset = rng.uniform(.015,.18)
    start,end = {'wood':(offset,offset+.28),'paint':(.54,.73),'stone':(.76,.94)}[surface]
    def quad(q,lo,hi):
        face(q,color,[(.01,lo),(.99,lo),(.99,hi),(.01,hi)])
    if k < .003:
        a,b = [[Vector(c)+rot@Vector((u,v,h)) for u,v in [(-x,-y),(x,-y),(x,y),(-x,y)]] for h in (-z,z)]
        layers = [a,b]
    else:
        layers = [ring(x-k,y-k,-z),ring(x,y,-z+k),ring(x,y,z-k),ring(x-k,y-k,z)]
    for index, layer in enumerate((layers[0],layers[-1])):
        q = layer if index else layer[::-1]
        uv = []
        for pt in q:
            u,v,_ = rot.transposed()@(pt-Vector(c))
            uv.append((.5+.485*u/x,(start+end)/2+(end-start)*.5*v/y))
        face(q,color,uv)
    for a,b in zip(layers,layers[1:]):
        for i in range(len(a)):
            quad([a[i-1],a[i],b[i],b[i-1]],start,end)


def tube(a,b,r,color,n=10,top=None,hollow=False):
    a,b = Vector(a),Vector(b)
    normal = (b-a).normalized()
    u = normal.orthogonal().normalized()
    v = normal.cross(u)
    dirs = [u*cos(t*tau/n)+v*sin(t*tau/n) for t in range(n)]
    def ring(p,radius):
        return [p+radius*d for d in dirs]
    lo,hi = ring(a,r),ring(b,top or r)
    def shell(one,two,tint):
        for i in range(n):
            face([one[i-1],one[i],two[i],two[i-1]],tint)
    shell(lo,hi,color)
    if hollow:
        il,ih = ring(a,.78*r),ring(b,.78*r)
        shell(hi,ih,silver)
        shell(il,lo,silver)
        shell(ih,il,black)
    else:
        face(lo[::-1],color)
        face(hi,color)


def post(x,d,z,h,r,col,n=10):
    tube((x,d,z),(x,d,z+h),r,col,n)


def line(points,r,col,n=8):
    for a,b in zip(points,points[1:]):
        tube(a,b,r,col,n)


def label(text,x,d,z,width,height,col):
    bpy.ops.object.text_add()
    font = bpy.context.object
    font.data.body = text
    font.data.align_x = 'CENTER'
    font.data.align_y = 'CENTER'
    font.data.resolution_u = 2
    bpy.ops.object.convert(target='MESH')
    mesh = font.data
    sx,sy = width/font.dimensions.x,height/font.dimensions.y
    for poly in mesh.polygons:
        pts = [mesh.vertices[i].co for i in poly.vertices]
        face([(x+p.x*sx,d,z+p.y*sy) for p in reversed(pts)],col)
    bpy.data.objects.remove(font,do_unlink=True)


def export(name):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    uv = mesh.uv_layers.new()
    for loop in mesh.loops:
        uv.data[loop.index].uv = coords[loop.vertex_index]
    colors = mesh.color_attributes.new(name='Color',type='BYTE_COLOR',domain='POINT')
    for item,color in zip(colors.data,shades):
        item.color_srgb = (*[v/255 for v in color],1)
    mesh.color_attributes.active_color = colors
    bpy.ops.object.select_all(action='DESELECT')
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    folder = ART/name[:-1] if name[-1].isdigit() else MODELS
    if name == 'Bench':
        folder = ART/'weather'
    bpy.ops.export_scene.gltf(filepath=str(folder/(name+'.glb')),use_selection=True,
                              export_vertex_color='ACTIVE',export_yup=True,export_animations=False)
    bpy.data.objects.remove(obj,do_unlink=True)
    for array in (verts,faces,coords,shades):
        array.clear()


def plank(x,d,z,length=2.55,width=.218,thick=.065,yaw=0,tilt=0,roll=0):
    box((x,d,z),(length,width,thick),rng.choice(pine),yaw,tilt,roll,'wood',.007)


def crate(x,d,z,w=.81,h=.69,depth=.69):
    for i in range(6):
        plank(x,d,z+h*(i+.5)/6,w,depth,h/6-.005)
    for sign in [-1,1]:
        front = d+sign*(depth/2+.022)
        for side in [-1,1]:
            box((x+side*(w/2-.055),front,z+h/2),(.095,.044,h),'efbe7a',surface='wood')
            for level in [.055,h-.055]:
                tube((x+side*(w/2-.055),front,z+level),(x+side*(w/2-.055),front+sign*.028,z+level),.009,black)
        plank(x,front,z+h/2,((w-.19)**2+(h-.09)**2)**.5,.047,.089,
              tilt=sign*np.degrees(np.arctan2(h-.09,w-.19)))
        box((x+sign*w*.28,d,z+h+.001),(.032,depth+.01,.008),dark)
    box((x-.17,d+depth/2+.004,z+h*.77),(.2,.009,.12),white)
    label('UP',x-.17,d+depth/2+.011,z+h*.77,.12,.06,black)


def timber():
    for side in [-1,1]:
        box((side*.63,0,.065),(.145,1.12,.13),'805736',surface='wood')
    for layer in range(9):
        for i in range(5):
            plank(rng.uniform(-.025,.025),(i-2)*.233,.17+layer*.082,1.81,.225,.077)
    for x in [-.57,.57]:
        box((x,0,.869),(.041,1.175,.009),blue)
        for sign in [-1,1]:
            box((x,sign*.583,.495),(.041,.01,.75),blue)
            box((x,sign*.59,.725),(.054,.018,.083),silver)
    export('Timber')


timber()

def frame(kind, i):
    # Low working decks expose their top surface at the player's eye level.
    objects = kind == 'objects'
    scaffold = kind == 'scaffold'
    h = 2.13 if objects else (1.02 if scaffold else 1.42)
    top = h + (.04 if objects else 1.08)
    for x in (-1.13,1.13):
        for d in (-.57,.57):
            box((x,d,.024),(.24,.22,.048),dark)
            post(x,d,.04,top-.04,.033,blue,12)
            post(x,d,.05,.16,.043,steel)
            for z in [.21,h-.1,top-.04]:
                post(x,d,z-.04,.078,.048,gold)
                tube((x,d,z),(x,d+.062,z),.016,dark,6)
        for z in [.21,h-.1]:
            tube((x,-.57,z),(x,.57,z),.032,steel)
        if x < 0:
            for j in range(1,round((h-.25)/.26)):
                tube((x,-.57,.21+.26*j),(x,.57,.21+.26*j),.022,silver)
        else:
            for sign in [-1,1]:
                tube((x,-sign*.57,.22),(x,sign*.57,h-.1),.019,steel)
        if not objects and not (kind == 'height' and i == 2 and x > 0):
            for z in (top-.51,top-.04):
                tube((x,-.57,z),(x,.57,z),.029,gold)
    for d in [-.57,.57]:
        for z in [.21,h-.1]:
            tube((-1.13,d,z),(1.13,d,z),.031,blue)
        for sign in [-1,1]:
            tube((-1.13*sign,d,.22),(1.13*sign,d,h-.1),.018,silver)
        if objects or (kind == 'height' and i == 0 and d > 0):
            continue
        for z in (top-.51,top-.04):
            tube((-1.13,d,z),(1.13,d,z),.029,gold)
        if d > 0 and kind == 'height' and i == 1:
            box((.17,.69,h-.19),(2.55,.054,.19),gold,-4,16)
            tube((-1.035,.64,h+.14),(-1.035,.84,h+.14),.022,dark)
        elif kind == 'height' or i == 2:
            box((0,d,h+.1),(2.21,.045,.18),gold)
    # Exposed deck edges have yellow nosing and painted joint covers.
    if objects or (kind == 'height' and i == 0):
        box((0,.60,h-.092),(2.14,.037,.107),gold)
        for j in range(-6,7):
            box((j*.16,.623,h-.092),(.074,.012,.118),black,tilt=25)
    if kind == 'height' and i == 0:
        for side in [-1,1]:
            tube((side*1.13,.57,top-.04),(side*.88,.57,top-.04),.03,gold)
            tube((side*.88,.57,top-.04),(side*.835,.57,top-.04),.032,red)
    if kind == 'height' and i == 2:
        tube((1.13,.57,top-.04),(1.13,.19,top-.04),.029,gold)
        tube((1.13,.19,top-.04),(1.13,.12,top-.04),.031,red)
        for side in [-1,1]:
            for j in range(3):
                post(1.13,side*.57,h+.1+j*.137,.061,.036,red)
    for j in range(5):
        if scaffold and i == 0 and j in [2,3]:
            continue
        if scaffold and i == 1 and j == 4:
            box((.91,.42,h+.105),(.21,.21,.21),'805736',surface='wood')
            plank(.05,.43,h+.112,2.75,.204,.073,-2,-6)
        else:
            plank(0,(j-2)*.209,h-.034,2.56,.203,.068)
    if scaffold and i == 2:
        line([(.58,.61,top),(.65,.65,top-.12),(.74,.61,top)],.011,black)
        box((.65,.66,top-.42),(.395,.029,.61),red)
        box((.65,.679,top-.48),(.34,.012,.406),white)
        label('HOLD',.65,.685,top-.203,.316,.092,white)
        label('INSPECTION',.65,.69,top-.351,.29,.047,black)
        for j in range(3):
            box((.65,.69,top-.46-j*.075),(.28,.006,.008),dark)
    if objects:
        if i == 0:
            tube((-1.27,-.327,h+.144),(1.54,.737,h+.144),.142,'c95523',24,hollow=True)
            for x in [1.18,1.316]:
                d = -.327+(x+1.27)*1.064/2.81
                tube((x,d,h+.144),(x+.066,d+.025,h+.144),.146,gold,24,hollow=True)
        elif i == 1:
            bucket(.85,.49,h)
        else:
            for j in range(3):
                plank(.18,.36,h+.045+.091*j,2.79,.28,.089,(-11,15,21)[j])
    export(kind+str(i))


def bucket(x,d,z):
    tube((x,d,z),(x,d,z+.395),.147,'fb6920',22,.2)
    for h in [.02,.283,.31,.371]:
        post(x,d,z+h,.021,.158+h*.135,'a63514',22)
    post(x,d,z+.396,.006,.186,dark,22)
    line([(x+.208*cos(i*pi/12),d,z+.31+.274*sin(i*pi/12)) for i in range(13)],.009,steel)
    box((x,d+.179,z+.179),(.19,.02,.128),white)
    label('18 L',x,d+.192,z+.18,.137,.064,dark)


for group in ['height','scaffold','objects']:
    for variant in range(3):
        frame(group,variant)


def cradle():
    box((0,0,.072),(4.98,1.12,.14),blue)
    for i in range(22):
        box(((i-10.5)*.211,0,.153),(.198,1,.043),steel)
    for sign in [-1,1]:
        d = sign*.546
        for h in [.64,1.19]:
            tube((-2.45,d,h),(2.45,d,h),.032,gold)
        box((0,d,.258),(4.9,.045,.19),gold)
        for i in range(-8,9):
            box((i*.28,d+sign*.024,.26),(.12,.008,.207),black,tilt=27)
        for i in range(-3,4):
            x = i*.81
            post(x,d,.13,1.1,.032,blue)
            for z in [.24,.65,1.185]:
                tube((x,d,z),(x,d+sign*.05,z),.019,silver,6)
        for i in range(-3,3):
            tube((i*.81,d,.35),((i+1)*.81,d,1.17),.016,steel)
        x = sign*2.32
        for d in [-.48,.48]:
            tube((x,d,.14),(x,0,1.52),.047,blue)
        for h in [.66,1.19]:
            tube((x,-.54,h),(x,.54,h),.029,gold)
        box((x,0,.96),(.35,.43,.665),gold,bevel=.035)
        tube((x,0,.93),(x,.27,.93),.157,dark,18)
        tube((x,.27,.93),(x,.283,.93),.114,silver,18)
        for j in range(5):
            box((x,.29,.875+j*.028),(.133,.016,.012),black)
        for delta in [-.081,.081]:
            post(x+delta,0,1.24,9.36,.014,dark)
            post(x+delta,0,1.34,.19,.03,silver)
        box((x,.11,1.49),(.29,.15,.18),red)
        for x2 in [x-.085,x+.085]:
            tube((x2,.16,1.49),(x2,.206,1.49),.028,dark)
    box((-.78,.56,.89),(.37,.18,.45),silver)
    for x,c in [(-.88,red),(-.69,blue)]:
        tube((x,.64,.91),(x,.68,.91),.052,c)
    line([(-.78,.55,.71),(-.83,.56,.54),(-1.25,.56,.43),(-2.33,.45,.64)],.018,black)
    export('Cradle')


cradle()
for level in range(5):
    for j in range(4):
        plank(.025*level,(j-1.5)*.244,.049+level*.101,2.59,.231,.098)
plank(-.06,.07,.555,2.74,.24,.085,14)
plank(.04,-.04,.644,2.85,.231,.09,-15)
export('access0')

crate(-.48,0,0,.95,.74,.83)
crate(.53,.12,0,.93,.69,.77)
crate(-.36,-.06,.743,.74,.61,.66)
export('access1')

for i in range(4):
    for j in range(5-i):
        d,z = (j-(4-i)/2)*.224,.111+i*.193
        tube((-1.31,d,z),(1.31+rng.uniform(-.045,.045),d,z),.111,steel,18,hollow=True)
for x in [-.73,.73]:
    line([(x,d,z) for d,z in [(-.551,.02),(-.59,.165),(-.106,.84),(.106,.84),(.59,.165),(.551,.02)]],.024,'ed651c')

export('access2')

def placard(x, d, wording):
    for side in [-1,1]:
        post(x+side*.35,d,0,1.58,.021,dark)
        box((x+side*.35,d,.025),(.14,.36,.05),steel)
    box((x,d,1.365),(.93,.039,.542),black)
    box((x,d+.022,1.365),(.899,.009,.51),white)
    box((x,d+.031,1.475),(.863,.012,.249),red)
    label('DANGER',x,d+.04,1.474,.75,.17,white)
    label(wording,x,d+.031,1.23,.779,.109,black)


def flammable(x,d,z):
    box((x,d,z),(.134,.008,.134),white,tilt=45)
    box((x,d+.006,z),(.112,.008,.112),red,tilt=45)
    for dx,h in [(-.023,.034),(0,.057),(.021,.025)]:
        face([(x+dx+.018,d+.012,z-.023),(x+dx-.018,d+.012,z-.023),
              (x+dx+.006,d+.012,z+h)],white)
    box((x,d+.013,z-.03),(.067,.004,.014),white)


placard(-.62,-.39,'HOT WORK')
for x,d in [(-.81,.14),(-.39,.22),(-.3,-.21)]:
    box((x,d,.231),(.36,.339,.462),'b34c24',bevel=.025)
    for z in [.018,.452]:
        box((x,d,z),(.367,.348,.027),silver)
    post(x-.098,d,.46,.055,.052,black)
    line([(x,d,.46),(x,d,.526),(x+.12,d,.526),(x+.12,d,.46)],.013,steel)
    box((x,d+.17,.25),(.315,.008,.278),white)
    label('SOLVENT',x,d+.181,.342,.268,.056,black)
    flammable(x,d+.18,.207)
for x in [.16,.89]:
    for d in [-.24,.24]:
        post(x,d,0,.762,.027,dark)
    tube((x,-.24,.22),(x,.24,.22),.022,steel)
box((.525,0,.79),(.98,.69,.072),dark)
box((.5,.11,.86),(.85,.18,.067),steel)
# Disc cutter, guard, handle and motor.
tube((.39,.08,1.023),(.39,.235,1.023),.185,black,24)
tube((.39,.234,1.023),(.39,.252,1.023),.153,silver,24)
tube((.39,.252,1.023),(.39,.267,1.023),.039,dark)
tube((.39,.08,1.023),(.82,.04,1.12),.107,red,14)
line([(.55,.07,1.12),(.67,.05,1.274),(.88,.04,1.26),(.85,.04,1.13)],.033,dark)
export('fire0')

box((0,-.39,.95),(1.45,.093,1.9),dark)
box((0,-.325,1.006),(1.317,.045,1.67),red)
box((0,-.293,1.64),(1.216,.02,.285),white)
label('FIRE POINT',0,-.273,1.64,1.106,.16,red)
for x in [-.321,.321]:
    box((x,-.292,.946),(.53,.024,1.013),black)
    post(x,-.11,.5,.677,.154,'f4311c',22)
    tube((x,-.11,1.17),(x,-.11,1.236),.15,red,18,.053)
    post(x,-.11,1.235,.08,.037,silver)
    box((x+.049,-.11,1.33),(.244,.056,.044),black)
    line([(x-.036,-.11,1.281),(x-.206,-.107,1.24),(x-.21,-.06,.813)],.021,black)
    box((x,.04,.937),(.164,.02,.294),white)
    for j in range(4):
        box((x,.052,1.02-j*.04),(.134,.009,.017),dark)
crate(.42,.336,0,.875,1.03,.537)
crate(-.514,.292,0,.89,.865,.56)
export('fire1')

placard(.56,-.346,'IGNITION SOURCE')
for x,d in [(-.753,-.092),(-.58,.242),(-.18,.274)]:
    box((x,d,.27),(.353,.24,.533),red,bevel=.042)
    for s in [-1,1]:
        box((x,d+.115,.198),(.305,.024,.033),'aa2414',tilt=s*43)
    box((x,d+.121,.415),(.29,.01,.097),white)
    label('FUEL',x,d+.131,.414,.24,.068,black)
    flammable(x,d+.142,.205)
    line([(x-.077,d,.51),(x-.041,d,.618),(x+.107,d,.618),(x+.149,d,.51)],.022,red)
    post(x-.115,d,.532,.064,.045,black)
# Open flame on a portable gas torch.
post(.42,.065,.014,.469,.179,blue,24)
tube((.42,.065,.48),(.42,.065,.566),.179,blue,24,.052)
post(.42,.065,.558,.12,.039,'bd8733')
for z in [.034,.449]:
    post(.42,.065,z,.031,.191,dark,20)
tube((.42,.065,.641),(.126,.065,.796),.022,silver)
tube((.19,.065,.764),(.074,.065,.827),.049,dark)
export('fire2')


def extension(plug, points):
    # Corner cutting keeps a trailing lead supple even on the flat ground.
    path = [Vector(p) for p in points]
    for _ in range(2):
        path = [path[0]] + [a.lerp(b,t) for a,b in zip(path,path[1:]) for t in (.25,.75)] + [path[-1]]
    line(path,.018,'ff9719',6)
    a = Vector(points[0])
    direction = Vector((-1,0,0))
    tube(a,a+direction*.118,.045,black)
    for side in [-1,1]:
        pin = a+direction*.118+Vector((0,side*.022,0))
        tube(pin,pin+direction*.043,.008,'d39036')
    x,d = plug
    box((x,d,.056),(.277,.167,.112),gold,bevel=.019)
    for k in [-1,1]:
        post(x+k*.061,d,.11,.008,.046,black,14)
        for side in [-1,1]:
            post(x+k*.061+side*.017,d,.118,.005,.007,silver)


extension((.594,.32),[(-.142,.31,.048),(.072,.212,.022),(-.067,-.14,.022),(.032,-.44,.022),
    (.53,-.57,.022),(.88,-.317,.022),(.85,.11,.022),(.58,.32,.034)])
export('electrical2')

for j in range(10):
    plank((j%5-2)*.426+rng.uniform(-.075,.075),(j//5-.5)*.48+rng.uniform(-.099,.099),
          .037,rng.uniform(.233,.49),rng.uniform(.071,.14),.072,rng.randrange(-71,71))
for x,d,a in [(-.46,.02,-25),(.49,.043,17)]:
    plank(x,d,.113,.752,.159,.08,a)
    for j in range(2):
        post(x+j*.078,d,.147,.077,.005,steel)
        post(x+j*.078,d,.222,.007,.011,silver)
export('housekeeping0')

points = [(-.98,.34,.035),(-.659,.435,.022),(-.377,.185,.032)]
for j in range(69):
    a = tau*j/22
    points.append((-.34+.337*sin(a),-.053+.302*cos(a),.024+.00185*j))
points += [(.14,-.05,.038),(.215,-.298,.022),(.397,-.471,.022),(.668,-.363,.022),
           (.716,-.153,.022),(.443,.143,.022),(.45,.338,.022),(.615,.441,.022),(.92,.344,.036)]
extension((.947,.35),points)
export('housekeeping1')


def block(x,d,angle,level=0):
    a = radians(angle)
    def wall(u,v,w,t):
        box((x+cos(a)*u-sin(a)*v,d+sin(a)*u+cos(a)*v,.097+level),(w,t,.194),
            'c3b9ab',angle,surface='stone',bevel=.008)
    for side in [-1,1]:
        wall(0,side*.077,.408,.034)
    for j in [-1,0,1]:
        wall(j*.185,0,.038,.13)


for args in [(-.71,.214,23),(-.39,-.27,-28),(.485,.266,34),(.679,-.203,-12),(.645,-.178,9,.194)]:
    block(*args)
# A snapped hollow block with two separated cells and exposed webs.
for x,sign in [(-.15,-1),(.136,1)]:
    for d in [.14,.289]:
        box((x,d,.094),(.181,.034,.188),'c0b6a7',sign*11,surface='stone')
    box((x+sign*.074,.215,.094),(.036,.16,.188),'c7beae',surface='stone')
for i in range(33):
    x,d = rng.uniform(-1,1),rng.uniform(-.539,.516)
    r = rng.uniform(.023,.103)
    count = rng.randint(4,7)
    base = [(x+r*sin(tau*k/count),d+r*.73*cos(tau*k/count),.002) for k in range(count)]
    peaks = [(a+.019,b-.014,r*rng.uniform(.15,.86)) for a,b,_ in base]
    for k in range(count):
        face([base[k],base[k-1],peaks[k-1],peaks[k]],rng.choice(['968d81','ab9981','837468']))
        face([peaks[k],peaks[k-1],(x,d,r*.68)],'cbbb9d')
export('housekeeping2')


for d in [-.138,0,.138]:
    plank(0,d,.414,1.55,.13,.056)
    for side in [-1,1]:
        post(side*.591,d,.442,.005,.013,dark)
for side in [-1,1]:
    x = side*.591
    line([(x,-.184,.029),(x,-.135,.352),(x,.135,.352),(x,.184,.029)],.032,blue)
    box((x,0,.369),(.077,.397,.035),dark)
    for d in [-.184,.184]:
        box((x,d,.022),(.127,.102,.044),black)
tube((-.59,-.158,.145),(.59,-.158,.145),.026,steel)
export('Bench')
