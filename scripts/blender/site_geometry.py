"""Shared UV and vertex-colour mesh primitives, in metres (right, towards viewer, up)."""
from math import cos, sin, tau, radians
from random import Random
import bpy
from mathutils import Vector, Euler

rng = Random(31)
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
