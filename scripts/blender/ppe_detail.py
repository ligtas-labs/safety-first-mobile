import bpy,bmesh
from mathutils import Vector
from pathlib import Path
folder=Path('content/shared/construction/models').resolve()
def load(name):
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.gltf(filepath=str(folder/('Visitor'+name+'.glb')),merge_vertices=True)
 return next(o for o in bpy.context.scene.objects if o.type=='MESH')
def strap(a,b,width,depth,material):
 a,b=Vector(a),Vector(b)
 bpy.ops.mesh.primitive_cube_add(size=1, location=(a+b)/2)
 o=bpy.context.object
 o.scale=(width,depth,(b-a).length)
 o.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler()
 o.data.materials.append(material)
def export(n):
 bpy.ops.export_scene.gltf(filepath=str(folder/(n+'.glb')),export_format='GLB',export_yup=True,export_animations=False)
def line_shell(o,helmet):
 bm=bmesh.new();bm.from_mesh(o.data)
 bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.00001)
 planes=[1.667,1.677,1.689,1.673] if helmet else [.33,.353,.343]
 remove=[f for f in bm.faces if any(all(abs(v.co.z-h)<.0001 for v in f.verts) for h in planes)]
 if helmet:
  # Raised ribs intersect the crown. Trim the concealed bases inside the opening.
  for v in bm.verts:
   if abs(v.co.z-1.686)<.0001: v.co.z=1.747
 bmesh.ops.delete(bm,geom=remove,context='FACES')
 mat=bpy.data.materials.new('Padded liner')
 mat.use_nodes=True
 mat.diffuse_color=(.022,.028,.036,1)
 mat.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value=mat.diffuse_color
 o.data.materials.append(mat)
 for x in ([0] if helmet else [-.109,.109]):
  z=planes[0 if helmet else 1]
  ring=[v for v in bm.verts if abs(v.co.z-z)<.0001 and abs(v.co.x-x)<(.15 if helmet else .1)]
  from math import atan2
  ring.sort(key=lambda v:atan2(v.co.y,v.co.x-x))
  for scale,h in ([(.77,1.668),(.75,1.707),(.58,1.732),(.32,1.741)] if helmet else [(.82,.351),(.72,.291),(.63,.205),(.52,.166)]):
   new=[bm.verts.new((x+scale*(v.co.x-x),scale*v.co.y,h)) for v in ring]
   for i in range(len(ring)):
    vs=[ring[i-1],ring[i],new[i],new[i-1]]
    face=bm.faces.new(vs[::-1] if helmet else vs)
    face.material_index=len(o.data.materials)-1
   ring=new
  bm.faces.new(ring[::-1] if helmet else ring).material_index=len(o.data.materials)-1
 bm.to_mesh(o.data);bm.free()
 for mat in o.data.materials:mat.use_backface_culling=False
for item in ['Helmet','Boots']:
 o=load(item)
 line_shell(o,item=='Helmet')
 if item=='Helmet':
  for sign in [-1,1]:
   strap((sign*.086,-.04,1.685),(0,0,1.719),.018,.012,o.data.materials[1])
   strap((0,.084*sign,1.683),(0,0,1.719),.018,.012,o.data.materials[1])
 export('Open'+item)
o=load('Harness')
for side in [-1,1]:
 for end in [-1,1]:
  strap((side*.124,end*.108,.797),(side*.143,end*.149,.985),.041,.022,o.data.materials[0])
  strap((side*.12,end*.18,.973),(side*.143,end*.149,.977),.045,.027,o.data.materials[0])
  strap((side*.12,end*.18,1.30),(0,end*.19,1.30),.034,.022,o.data.materials[0])
export('LinkedHarness')
o=load('Earplugs')
bm=bmesh.new();bm.from_mesh(o.data)
bmesh.ops.delete(bm,geom=[v for v in bm.verts if v.co.z>1.68],context='VERTS')
bm.to_mesh(o.data)
for m in o.data.materials:
 if m.name=='CupShell':
  m.diffuse_color=(.024,.028,.034,1)
  if m.node_tree:m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=m.diffuse_color
for side in [-1,1]:
 x=side*.14
 strap((x,0,1.671),(x,0,1.712),.034,.055,o.data.materials[1])
 for off in [-.026,.026]:
  strap((side*.151,off,1.603),(x,0,1.68),.007,.007,o.data.materials[2])
 strap((side*.147,0,1.606),(side*.151,0,1.606),.046,.052,o.data.materials[1])
export('HelmetMuffs')
