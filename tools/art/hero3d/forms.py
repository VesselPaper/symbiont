"""Shared metric mesh primitives. Character looks along +X, Z up, near side -Y."""
from math import sin, cos, pi, radians, copysign
from mathutils import Vector, Matrix
import bpy
import bmesh

PARTS = []
PAINT = {}
ORIGIN = Vector((0,0,0))
HIP = Vector((0,0,.71))
NECK = Vector((0,0,1.507))
TAU=pi*2
DIRECTIONS = [(-1,'Near'),(1,'Far')]

def zturn(deg):
    return Matrix.Rotation(radians(deg),3,'Z')

def pitch(deg):
    return Matrix.Rotation(radians(deg),3,'Y')

def sp(x,n):
    return copysign(abs(x)**n,x)

def make(name, verts, faces, paint, bone='Crown', *, smooth=False, bevel=0, thick=0, indices=None, closed=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts,[],faces)
    data.update()
    if closed:
        bm=bmesh.new()
        bm.from_mesh(data)
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
        bm.to_mesh(data)
        bm.free()
    if isinstance(paint,str): paint=[paint]
    for key in paint:
        data.materials.append(PAINT[key])
    for i,f in enumerate(data.polygons):
        f.use_smooth=smooth
        if indices is not None:
            f.material_index=indices[i]
    ob=bpy.data.objects.new(name,data)
    bpy.context.scene.collection.objects.link(ob)
    if bone: PARTS.append((ob,bone))
    if thick:
        m=ob.modifiers.new('Lined shell','SOLIDIFY')
        m.thickness=thick
        m.offset=-1.
        m.use_even_offset=True
        if len(paint)>1:
            m.material_offset=1
            m.material_offset_rim=1
    if bevel:
        m=ob.modifiers.new('Soft catchlight','BEVEL')
        m.width=bevel
        m.segments=2
        m.limit_method='ANGLE'
        m.angle_limit=.22
        m.harden_normals=True
        m.use_clamp_overlap=False
        if not smooth:
            wn=ob.modifiers.new('Preserve facets','WEIGHTED_NORMAL')
            wn.keep_sharp=True
    return ob

def rings(name, profiles, paint, bone='Crown', **options):
    sides=len(profiles[0])
    verts=[v for row in profiles for v in row]
    faces=[tuple(reversed(range(sides)))]
    for j in range(len(profiles)-1):
        for i in range(sides):
            a=j*sides+i
            b=j*sides+(i+1)%sides
            faces.append((a,b,b+sides,a+sides))
    faces.append(tuple(range(len(verts)-sides,len(verts))))
    return make(name,verts,faces,paint,bone,closed=True,**options)

def oval(c,rx,ry,n=20,power=1,rot=0):
    return [Vector(c)+Vector((rx*sp(cos(TAU*i/n+rot),power),ry*sp(sin(TAU*i/n+rot),power),0)) for i in range(n)]

def ball(name,c,radii,paint,bone='Crown',n=24,steps=16,smooth=True,rot=None,power=1):
    profiles=[]
    for j in range(steps+1):
        a=pi*(j/steps-.5)*.994
        ca=sp(cos(a),power)
        line=oval((0,0,radii[2]*sp(sin(a),power)),radii[0]*ca,radii[1]*ca,n,power)
        profiles.append([Vector(c)+(rot@p if rot is not None else p) for p in line])
    return rings(name,profiles,paint,bone,smooth=smooth)

def tube(name,p1,p2,r,paint,bone='Crown',n=12,r2=None,bevel=0,twist=0):
    if r2 is None: r2=r
    axis=(Vector(p2)-Vector(p1)).normalized()
    rot=Vector((0,0,1)).rotation_difference(axis).to_matrix()
    profiles=[[Vector(c)+rot@v for v in oval(ORIGIN,w,w,n,rot=twist)] for c,w in ((p1,r),(p2,r2))]
    return rings(name,profiles,paint,bone,bevel=bevel)
