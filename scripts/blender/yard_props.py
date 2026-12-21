"""Build the construction library with Blender 5.3 from the project root."""
from math import sin,cos,tau,pi
from pathlib import Path
import sys
import bpy
from mathutils import Vector
sys.path.insert(0,str(Path(__file__).resolve().parent))
from site_geometry import box, tube, post, face, label, line, verts, shades, faces, coords, rng
root=Path(__file__).resolve().parents[2]
models=root/'content/shared/construction/models'
rng.seed(542)
bpy.ops.wm.read_factory_settings(use_empty=True)
steel,iron,cream,ink,rust,amber,orange='697f8b','374651','e4ddc8','243748','904627','ffb824','de6225'
woods=['b7814c','ce9759','ab7749','c29265','d5a875']
bricks=['b76840','d07a48','b4603b','c76c43','e38950']

def save(name):
    if '--yard-update' in sys.argv and name not in ('SpoilBay', 'ConcreteBreakout', 'ShoringBundle'):
        for array in (verts,faces,coords,shades):
            array.clear()
        return
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    uv=mesh.uv_layers.new()
    for loop in mesh.loops:
        uv.data[loop.index].uv=coords[loop.vertex_index]
    colors=mesh.color_attributes.new(name='Color',type='BYTE_COLOR',domain='POINT')
    for item,color in zip(colors.data,shades):
        item.color_srgb=(*[v/255 for v in color],1)
    mesh.color_attributes.active_color=colors
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active=obj
    obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(models/(name+'.glb')),use_selection=True,
        export_vertex_color='ACTIVE',export_animations=False)
    bpy.data.objects.remove(obj,do_unlink=True)
    for array in (verts,faces,coords,shades):
        array.clear()

def board(x,d,z,w,depth,h,yaw=0):
    box((x,d,z),(w,depth,h),rng.choice(woods),yaw,surface='wood',bevel=.007)

def pallet():
    for x in [-.62,0,.62]:
        board(x,0,.07,.09,1.16,.14)
    for j in range(7):
        board(0,(j-3)*.17,.16,1.58,.15,.045)

def surface(q,c,scale=.15):
    face(q,c,[(x*scale,.846+.087*sin(2*d+z*3)) for x,d,z in q])

def sack(x,d,z,c):
    # Rounded square sections, pinched and gathered at the sewn ends.
    last=None
    for f,r in [(-1,.22),(-.94,.74),(-.77,.96),(-.36,1),(.28,1),(.79,.96),(.95,.66),(1,.19)]:
        loop=[]
        for j in range(12):
            a=j*tau/12
            u,v=cos(a),sin(a)
            loop.append((x+f*.376,d+.186*u*(1.44-.44*u*u)*(.85+.15*r),
                z+.096*r*v*(1.38-.38*v*v)+rng.uniform(-.009,.009)))
        if last:
            for j in range(12):
                surface([last[j-1],last[j],loop[j],loop[j-1]],c,.23)
        else:
            surface(loop[::-1],c)
        last=loop
    surface(last,c)
    box((x,d+.191,z),(.42,.014,.066),'327458',bevel=.001)
    for s in [-1,1]:
        box((x+s*.258,d+.18,z),(.023,.025,.13),orange,bevel=.001)

def rubble(x,d,r):
    a=rng.uniform(0,tau)
    pts=[(x+cos(a+j*1.257)*r,d+sin(a+j*1.257)*r*.77,.003) for j in range(5)]
    top=[(x+(p[0]-x)*.67,d+(p[1]-d)*.71,r*rng.uniform(.45,1.23)) for p in pts]
    c=rng.choice(['918576','b5ab98','c7b9a2','78736b','b77452'])
    surface(top,c)
    for j in range(5):
        surface([pts[j-1],pts[j],top[j],top[j-1]],c)

def heap(x,d,w,b,h,c):
    last=None
    for i in range(13):
        u=i/13
        ring=[]
        for j in range(24):
            a=j*tau/24
            f=(1-u**1.28)*rng.uniform(.96,1.035)*(1+.055*cos(4*a)+.08*sin(3*a+u))
            ring.append((x+w*(f*cos(a)+.23*u),d+b*(f*sin(a)-.12*u),max(.004,(u+rng.uniform(-.026,.026))*h*(1-.12*u)) if i else .003))
        if last:
            for j in range(24):
                surface([last[j-1],last[j],ring[j],ring[j-1]],c,.117)
        last=ring
    surface(last,c)

pallet()
for k in range(6):
    for i in range(2):
        for j in range(3 if k<5 else 2):
            sack((i-.5)*.76+rng.uniform(-.032,.032),(j-1)*.39+rng.uniform(-.018,.018),.28+k*.189,
                rng.choice(['e6d5ad','cfc4ad','e4ddc5','dbc7a1']))
for k in range(5):
    for sign in [-1,1]:
        label('CEMENT',.38*sign,.598,.28+k*.189,.323,.043,cream)
heap(.24,.8,.6,.29,.126,'c5beb1')
for i in range(30):
    rubble(rng.uniform(-.75,.78),rng.uniform(.64,1.14),rng.uniform(.011,.066))
save('CementPallet')

# The walking hull in spoil_bay.tscn follows the base and crown of each mound.
def stockpile(cx,rx,rz,height,tone):
    previous = None
    for step in range(11):
        u = step / 10
        rim = []
        for j in range(28):
            angle = tau*j/28
            radius = (1-.88*u)*(1+.045*sin(3*angle)+rng.uniform(-.03,.03))
            rim.append((cx+rx*radius*cos(angle),rz*radius*sin(angle),
                        max(.003, height*u+rng.uniform(-.012,.012))))
        if previous:
            for j in range(len(rim)):
                quad = [previous[j-1],previous[j],rim[j],rim[j-1]]
                # Planar mapping keeps aggregate grain the same size around the heap.
                tint = rng.uniform(.94,1.04)
                color = ''.join(f'{int(v*tint):02x}' for v in bytes.fromhex(tone))
                face(quad,color,[(.48*a,.85+.073*b) for a,b,_ in quad])
        previous = rim
    surface(previous,tone)
    for _ in range(96):
        a,u = rng.uniform(0,tau),rng.uniform(.08,.985)
        d = 1-.88*u
        x,z = cx+rx*d*cos(a),rz*d*sin(a)
        size = rng.uniform(.012,.045)
        color = rng.choice(['887767','c9b79e','787571','807466'] if cx>0 else ['ce955c','ddbc90','ae804d'])
        tri = [(x+size*cos(j*tau/3),z+size*sin(j*tau/3),height*u-.012) for j in range(3)]
        for j in range(3):
            surface([tri[j-1],tri[j],(x,z,height*u+size*.86)],color)

stockpile(-.76,1.17,1.19,.89,'d4aa74')
stockpile(.91,1.02,1.16,.72,'aaa59e')
for i in range(175):
    rubble(rng.uniform(.08,1.92),rng.uniform(-.83,1.05),rng.uniform(.02,.15))
for x in [-2,2]:
    for j in range(3):
        board(x,0,.1+j*.19,.075,2.36,.182)
    for d in [-1.03,.07,1.02]:
        box((x*1.04,d,.34),(.082,.08,.68),iron)
for j in range(4):
    board(0,-1.14,.1+j*.19,4.07,.08,.18)
save('SpoilBay')

# Staggered block wall with a toothed end, unfinished mortar beds and exposed bars.
for k in range(9):
    count=7-k//3
    for i in range(count):
        x=-1.06+.32*i+.15*(k%2)
        box((x,0,.078+k*.159),(.31,.2,.15),rng.choice(bricks),surface='stone',bevel=.006)
        if k>=5 and i==count-1:
            for a in [-.085,0,.085]:
                box((x+a,0,.154+k*.159),(.054,.11,.002),iron,bevel=0)
    box((-.91+.16*(count-2)+.15*(k%2),0,.156+k*.159),(.32*count-.04,.18,.009),'988c7c',bevel=0)
for x in [-1,-.37,.22]:
    post(x,0,1.43,rng.uniform(.31,.69),.014,rust,7)
save('Brickwork')

pallet()
for k in range(5):
    for i in range(5):
        for j in range(4):
            if k==4 and i+j>5: continue
            x,d=(i-2)*.308,(j-1.5)*.26
            box((x,d,.26+k*.16),(.296,.247,.152),rng.choice(bricks),surface='stone',bevel=.002)
            if k==4:
                for a in [-.068,.068]:
                    box((x+a,d,.337+k*.16),(.088,.15,.003),'603927',bevel=0)
for x in [-.46,.46]:
    box((x,.53,.57),(.028,.018,.79),iron)
for i in range(26):
    rubble(rng.uniform(-.7,.75),rng.uniform(.64,1),rng.uniform(.03,.125))
save('BrickPallet')

for i in range(6):
    board((i%3-1)*1.24,0,.072+.112*(i//3),.16,1.16,.107)
for k in range(6):
    for j in range(5):
        board(rng.uniform(-.07,.07),.212*(j-2),.278+k*.108,3.44+rng.uniform(-.14,.14),.201,.103)
for x in [-1.23,1.23]:
    box((x,0,.875),(.046,1.09,.012),ink)
    for s in [-1,1]:
        box((x,s*.538,.55),(.046,.018,.66),ink)
save("LumberStack")

# Open skip with sloped sides, folded top rail, lift points and broken masonry.
box((0,0,.14),(1.86,1.18,.12),iron)
for s in [-1,1]:
    box((s*1.08,0,.595),(.055,1.17,1.02),amber,tilt=s*19)
    box((0,s*.58,.56),(1.98,.05,.83),'ce8013')
    box((0,s*.58,.995),(2.61,.084,.086),amber)
    for x in [-.86,-.48,.47,.86]:
        box((x,s*.629,.56),(.066,.06,.82),amber)
    tube((s*.82,.61,.84),(s*.82,.72,.84),.068,iron)
    box((s*1.235,0,.99),(.09,1.2,.09),amber)
label("RUBBLE",0,.617,.59,.75,.145,ink)
for i in range(48):
    box((rng.uniform(-.82,.82),rng.uniform(-.42,.42),rng.uniform(.68,.99)),(.31,.2,.15),
        rng.choice(bricks+['867b65','baa998']),rng.randrange(180),rng.randrange(-32,32),surface='stone')
save('WasteSkip')

# Mixer drum and hollow mouth tilted toward the aisle.
for s in [-1,1]:
    tube((s*.44,0,.16),(s*.25,0,.91),.038,iron)
    tube((s*.42,-.1,.19),(s*.42,.05,.19),.18,ink,16)
    tube((s*.42,.05,.19),(s*.42,.064,.19),.094,amber)
    tube((s*.24,0,.58),(s*.27,.51,.04),.034,iron)
axis=Vector((0,.86,.51)).normalized()
o=Vector((0,0,.93))
for a,b,r,t,c in [(-.5,-.37,.26,.45,orange),(-.37,.04,.45,.48,orange),(-.05,.02,.49,.49,iron),(.04,.45,.48,.292,'e58a28'),(.45,.5,.30,.30,steel)]:
    tube(o+axis*a,o+axis*b,r,c,24,top=t,hollow=a>.4)
tube(o+axis*.45,o+axis*.455,.254,'3e372f',24)
box((-.53,-.2,.69),(.29,.54,.36),amber)
for j in range(6):
    box((-.615+j*.036,.074,.72),(.014,.01,.16),iron,bevel=.001)
tube((0,0,.76),(.73,0,.76),.044,iron)
ring=[(.74,.28*sin(i*tau/16),.76+.28*cos(i*tau/16)) for i in range(17)]
line(ring,.022,'b84720')
for p in ring[::4]:
    tube((.74,0,.76),p,.014,steel)
save('SiteMixer')

rng.seed(342)
# Steel transoms, pinned end plates, plank gaps and a dark recessed underside.
for d in [-1.25,1.25]:
    box((0,d,-.135),(2,.093,.115),iron)
for x in [-.92,.92]:
    box((x,0,-.081),(.08,2.8,.11),steel)
for i in range(8):
    d=(i-3.5)*.35
    board(0,d,.033,1.988,.338,.094)
    for s in [-1,1]:
        box((s*.927,d,.081),(.095,.333,.006),steel,bevel=.001)
        for a in [-.098,.098]:
            post(s*.926,d+a,.084,.005,.016,ink,6)
for x in [-.96,.96]:
    for d in [-1.34,1.34]:
        tube((x,d,-.35),(x,d,-.087),.057,steel)
        tube((x,d,-.29),(x,d,-.22),.08,amber)
save('ScaffoldBoards')

# Column shuttering with timber cleats, band clamps and tied steel.
for s in [-1,1]:
    for i in range(4):
        board(s*.3,(i-1.5)*.14,1,.056,.134,2)
        board((i-1.5)*.14,s*.3,1,.134,.056,2)
    for a in [-.2,0,.2]:
        post(s*.21,a,1.94,rng.uniform(1.18,1.65),.021,rust,8)
    post(0,s*.21,1.94,1.44,.021,iron,8)
for i in range(5):
    h=.16+i*.414
    for s in [-1,1]:
        box((0,s*.36,h),(.95,.069,.073),ink)
        box((s*.36,0,h+.079),(.069,.95,.073),amber)
for i in range(6):
    z=2.05+i*.172
    line([(-.237,-.237,z),(.237,-.237,z),(.237,.237,z),(-.237,.237,z),(-.237,-.237,z)],.009,iron,6)
save("Formwork")

def stock_ppe(key,locations):
    # Stock the crew shelves with actual locker geometry in local, unrigged coordinates.
    bpy.ops.import_scene.gltf(filepath=str(models/(key+'.glb')))
    for ob in list(bpy.context.selected_objects):
        if ob.type!='MESH': continue
        mesh=ob.data
        mesh.calc_loop_triangles()
        for tri in mesh.loop_triangles:
            mat=ob.material_slots[tri.material_index].material
            col=''.join('%02x'%round(min(1,v)**(1/2.2)*255) for v in mat.diffuse_color[:3])
            points=[ob.matrix_world @ mesh.vertices[v].co for v in tri.vertices]
            for x,d,z in locations:
                face([(x+p.x,d-p.y,z+p.z) for p in reversed(points)],col)
    bpy.ops.object.delete()

rng.seed(856)
for job in ['ToolStore','GearStore','MaterialStore']:
    for s in [-1,1]:
        for t in [-1,1]:
            box((s*1.55,t*.46,1.18),(.088,.09,2.36),iron)
            box((s*1.55,t*.46,.036),(.178,.178,.072),steel)
            for z in [.18,.81,1.46,2.24]:
                box((s*1.55,t*.46,z),(.097,.098,.104),amber)
        tube((s*1.55,-.42,2.14),(s*1.55,.5,1.6),.019,steel)
    box((0,-.45,1.1),(3.08,.05,2.2),ink)
    for i in range(24):
        box(((i-11.5)*.129,-.405,1.1),(.042,.036,2.2),iron,bevel=.001)
    box((0,0,2.38),(3.46,1.28,.085),amber)
    for i in range(18):
        box(((i-8.5)*.19,0,2.435),(.042,1.28,.039),amber)
    box((0,.49,2.1),(3.15,.07,.33),ink)
    for z in [.11,.74,1.39]:
        box((0,0,z),(3.12,.98,.055),steel)
        box((0,.494,z), (3.1,.026,.063),amber)
    if job=='MaterialStore':
        for i in range(5):
            for k in range(2):
                d=.34-.16*i
                tube((-1.39,d,1.504+k*.158),(1.39,d,1.504+k*.158),.076,steel,12,hollow=True)
        for i in range(3):
            x=(i-1)*.91
            for sign in [-1,1]:
                tube((x+sign*.34,0,.405),(x+sign*.315,0,.405),.258,'ba814e',16,hollow=True)
            tube((x-.32,0,.405),(x+.32,0,.405),.186,ink,16)
            for j in range(10):
                t=x-.28+.061*j
                tube((t,0,.405),(t+.04,0,.405),.197,orange if i==1 else steel,14)
        for x in [-1.08,-.39]:
            for k in range(6):
                path=[(x+.252*cos(i*tau/16),.252*sin(i*tau/16),.805+k*.068) for i in range(17)]
                line(path,.033,orange if x<-1 else ink,6)
    elif job=='GearStore':
        for item,base in [('OpenHelmet',1.423-1.667),('VisitorVest',.78-.955),('OpenBoots',.139)]:
            stock_ppe(item,[(x*.56,.10,base) for x in range(-2,3)])
        for i in range(5):
            box(((i-2)*.56,.512,.74),(.21,.025,.073),cream)
    else:
        for i in range(5):
            x=-1.2+.6*i
            for z in [.16,.79]:
                box((x,0,z+.15),(.54,.69,.30),orange if i%2 else amber,bevel=.023)
                box((x,0,z+.315),(.56,.7,.065),ink)
                for a in [-.18,.18]:
                    box((x+a,.36,z+.298),(.053,.03,.098),steel)
                line([(x-.092,.35,z+.25),(x-.092,.405,z+.21),(x+.092,.405,z+.21),(x+.092,.35,z+.25)],.017,ink)
            tube((x,.11,1.44),(x+.18,.11,1.85),.028,'c99b63')
            tube((x,.11,1.44),(x+.06,.11,1.58),.032,ink)
            box((x+.18,.11,1.85),(.28,.105,.096),steel)
    save(job)

for bench in ["JoineryBench","SteelBench"]:
    for x in [-.77,.77]:
        for d in [-.19,.19]:
            box((x,d,.43),(.068,.068,.86),steel)
        box((x,0,.22),(.062,.43,.074),iron)
    box((0,0,.23),(1.55,.055,.066),iron)
    if bench=="JoineryBench":
        board(0,0,.87,1.86,.57,.085)
        for d in [.14,-.11]:
            board(0,d,.945,1.64,.21,.071)
    else:
        box((0,0,.87),(1.86,.57,.085),steel)
        box((0,0,.94),(1.33,.29,.065),iron)
    save(bench)
tube((0,0,0),(0,.24,0),.02,'a96b39')
box((0,.24,0),(.06,.055,.16),steel)
save("ClawHammer")
tube((0,0,0),(0,.2,-.12),.026,ink)
tube((0,.2,-.12),(0,.25,-.16),.014,orange)
save("ArcTorch")


# Chipped slab ends, masonry fragments and a small apron of loose aggregate.
rng.seed(126)
for i in range(86):
    a = rng.uniform(0,tau)
    r = rng.random()**.5
    rubble(1.18*r*cos(a), .62*r*sin(a), rng.uniform(.025,.13)*(1.3-.7*r))
for i in range(13):
    x,d = rng.uniform(-.7,.7),rng.uniform(-.32,.32)
    scale = rng.uniform(.135,.295)
    z = .006 + .058*(i//5)
    rim = [(x+scale*cos(j*tau/6)*rng.uniform(.74,1.14),
            d+scale*sin(j*tau/6)*rng.uniform(.47,.86),z) for j in range(6)]
    top = [(a+.018,b,z+.102+(a-x)*.17) for a,b,z in rim]
    surface(top,rng.choice(['c5bdae','b4aa96','b7b6af','b26747']))
    for j in range(6):
        surface([rim[j-1],rim[j],top[j],top[j-1]],rng.choice(['91887d','857d73','a29284']))
save('ConcreteBreakout')

# Bundled galvanized scaffold tubes on two timber bearers.
for x in (-.76,.76):
    board(x,0,.055,.13,.84,.11)
for row in range(4):
    for i in range(8-row):
        d = (i-(7-row)*.5)*.087
        z = .154+row*.076
        tube((-1.23,d,z),(1.23,d,z),.043,rng.choice(['7b8991','9aa5a7','879390']))
        for side in (-1,1):
            tube((1.23*side,d,z),(1.233*side,d,z),.032,ink)
for x in [-.85,.85]:
    for side in [-1,1]:
        tube((x,side*.36,.12),(x,side*.206,.43),.018,amber)
    box((x,0,.43),(.047,.43,.012),amber)
save('ShoringBundle')
