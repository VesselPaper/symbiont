"""Pigment atlas, bound to material UVs on the individual three-dimensional parts."""
from pathlib import Path
from math import radians
import bpy
from mathutils import Vector
from forms import NECK, PAINT
from look import rgb
import director

PORTRAIT=director.idle(0)
RIGHT=Vector((1,0,0))
UP=Vector((0,.0954,.99544)).normalized()
FRONT=RIGHT.cross(UP)

def project(co,head=True):
    frame=PORTRAIT.helm if head else PORTRAIT.chest
    v=PORTRAIT.neck+frame@(Vector(co)-NECK)
    return Vector((590+492*v.x,1488-492*v.dot(UP)))

def fit(v,point,head=True,depth=0.):
    # Constrain the two outline coordinates, retaining depth of the solid cross section.
    frame=PORTRAIT.helm if head else PORTRAIT.chest
    a,b=Vector(point)-project(v,head)
    return Vector(v)+frame.transposed()@(RIGHT*(a/492)-UP*(b/492)+FRONT*depth)

def palette(path):
    tex=bpy.data.images.load(str(Path(path).resolve()),check_existing=True)
    tex.pack()
    tex.filepath='//traveller-source.png'
    tex.name='Gouache • source RGB'
    for key,base,mix,lit,soft in [
            ('steel_ink','plate',.92,.47,.80), ('steel_dim','cheek',.74,.27,.72),
            ('horn_ink','horn',.91,.36,.74), ('silver_ink','edge',.95,.48,.78),
            ('mantle_ink','mantle',.88,.35,.77),('wrap_ink','cowl',.89,.32,.78),
            ('lining_ink','shade',.68,.18,.60), ('grip_ink','wrap',.87,.24,.73),
            ('body_ink','shadow',.94,.36,.67)]:
        mat=PAINT[base].copy()
        mat.name='Ink • '+key
        tree=mat.node_tree
        shader=tree.nodes.get('Principled BSDF')
        inp=shader.inputs['Base Color']
        old=inp.links[0].from_socket if inp.is_linked else None
        img=tree.nodes.new('ShaderNodeTexImage')
        img.name='Hand-painted pigment'
        img.location=(260,-460)
        img.image=tex
        img.interpolation='Linear'
        img.extension='EXTEND'
        link=tree.links.new
        bind=tree.nodes.new('ShaderNodeMixRGB')
        bind.location=(650,-255)
        bind.inputs[0].default_value=mix
        if old is not None: link(old,bind.inputs[1])
        else: bind.inputs[1].default_value=inp.default_value
        link(img.outputs['Color'],bind.inputs[2])
        diffuse=tree.nodes.new('ShaderNodeMixRGB')
        diffuse.location=(900,85)
        diffuse.blend_type='MULTIPLY'
        diffuse.inputs[0].default_value=1.
        diffuse.inputs[2].default_value=(soft,soft,soft,1)
        link(bind.outputs[0],diffuse.inputs[1])
        link(diffuse.outputs[0],inp)
        link(img.outputs['Color'],shader.inputs['Emission Color'])
        shader.inputs['Emission Strength'].default_value=lit
        shader.inputs['Specular IOR Level'].default_value=.12
        shader.location=(1130,125)
        tree.nodes.get('Material Output').location=(1430,125)
        PAINT[key]=mat
    eye_well()


def eye_well():
    # Radial falloff on the actual shadow shell follows the eye during a turn.
    shade=PAINT['black'].copy()
    shade.name='The hollow • reflected blue'
    tree=shade.node_tree
    p=tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=rgb('090913')
    p.inputs['Emission Strength'].default_value=1.0
    p.inputs['Specular IOR Level'].default_value=.002
    uv=tree.nodes.new('ShaderNodeTexCoord')
    uv.location=(-550,80)
    distance=tree.nodes.new('ShaderNodeVectorMath')
    distance.operation='DISTANCE'
    distance.location=(-320,80)
    distance.inputs[1].default_value=(.993,.411,.476)
    tree.links.new(uv.outputs['Generated'],distance.inputs[0])
    ramp=tree.nodes.new('ShaderNodeValToRGB')
    ramp.location=(-70,140)
    steps=[(0,'2eb7ff'),(.052,'1e82de'),(.093,'0a4189'),(.155,'071934'),(.27,'010206'),(.5,'010104')]
    colors=ramp.color_ramp
    colors.interpolation='B_SPLINE'
    colors.elements.remove(colors.elements[1])
    for i,(d,c) in enumerate(steps):
        v=colors.elements.new(d) if i else colors.elements[0]
        v.color=rgb(c)
    tree.links.new(distance.outputs['Value'],ramp.inputs[0])
    tree.links.new(ramp.outputs[0],p.inputs['Emission Color'])
    PAINT['face']=shade


def wrap_uv(obj,points,mapping=None):
    mesh=obj.data
    channel=mesh.uv_layers.new(name='Gouache')
    for poly in mesh.polygons:
        for idx in poly.loop_indices:
            j=mesh.loops[idx].vertex_index
            x,y=mapping(j,poly) if mapping else points[j]
            channel.data[idx].uv=(x/1024,1.-y/1536)
    return obj


def swatch(obj,rect,axis1=0,axis2=2):
    vs=[v.co for v in obj.data.vertices]
    u=[a[axis1] for a in vs]
    v=[a[axis2] for a in vs]
    x,y,w,h=rect
    def remap(a,vals):
        return (a-min(vals))/max(.0000001,max(vals)-min(vals))
    return wrap_uv(obj,[(x+w*remap(a,u),y+h*(1-remap(b,v))) for a,b in zip(u,v)])
