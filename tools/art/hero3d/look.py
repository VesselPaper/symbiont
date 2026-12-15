"""Light and dry pigment shaders for the shaft traveller. No external maps."""
import bpy
from mathutils import Vector
from math import radians
from mathutils import Euler

def rgb(h):
    def channel(v):
        x = v / 255.0
        return x / 12.92 if x <= .04045 else ((x+.055)/1.055)**2.4
    return tuple(channel(int(h[i:i+2],16)) for i in (0,2,4)) + (1.0,)


def material(name, base, metal=0., rough=.8, pigment=True, emission=0, cloth=False):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = rgb(base)
    mat.use_nodes = True
    tree = mat.node_tree
    bsdf = tree.nodes.get("Principled BSDF")
    bsdf.location = (730, 120)
    tree.nodes.get("Material Output").location=(1060,120)
    def node(kind,x,y):
        n=tree.nodes.new('ShaderNode'+kind)
        n.location=(x,y)
        return n
    link = tree.links.new
    bsdf.inputs['Base Color'].default_value=rgb(base)
    bsdf.inputs['Metallic'].default_value=metal
    bsdf.inputs['Roughness'].default_value=rough
    bsdf.inputs['Specular IOR Level'].default_value=.012 if not pigment else .25
    if cloth:
        bsdf.inputs['Sheen Weight'].default_value=.12
        bsdf.inputs['Sheen Tint'].default_value=rgb("c09e80")
    if emission:
        bsdf.inputs['Emission Color'].default_value=rgb(base)
        bsdf.inputs['Emission Strength'].default_value=emission
    if not pigment:
        return mat
    # Rest coordinates stay attached to the cloth when the armature and corrective keys move.
    tex=node('TexCoord',-1320,80)
    vec=node('VectorRotate',-1120,80)
    vec.rotation_type='EULER_XYZ'
    vec.inputs['Rotation'].default_value=(.34,-.28,.63)
    link(tex.outputs['Generated'],vec.inputs['Vector'])
    grain=node('VectorMath',-910,80)
    grain.operation='MULTIPLY'
    grain.inputs[1].default_value=(1.0,1.5,0.33) if cloth else (1.9,.50,1.18)
    link(vec.outputs[0],grain.inputs[0])
    def noise(freq, y, detail, source):
        n=node('TexNoise',-660,y)
        n.inputs['Scale'].default_value=freq
        n.inputs['Detail'].default_value=detail
        n.inputs['Roughness'].default_value=.65
        link(source,n.inputs['Vector'])
        return n.outputs[0]
    flake = noise(12,420,3,grain.outputs[0])
    brush = noise(54,120,2,grain.outputs[0])
    tooth = noise(165,-180,2,tex.outputs['Generated'])
    def shade(fac,x,y,lo,hi):
        n=node('ValToRGB',x,y)
        n.color_ramp.elements[0].position=.365
        n.color_ramp.elements[0].color=rgb(lo)
        n.color_ramp.elements[1].position=.634
        n.color_ramp.elements[1].color=rgb(hi)
        link(fac,n.inputs[0])
        return n.outputs[0]
    def mix(a,b,amount,typ,x,y):
        m=node('MixRGB',x,y)
        m.blend_type=typ
        m.inputs[0].default_value=amount
        for v,key in [(a,1),(b,2)]:
            if isinstance(v,tuple): m.inputs[key].default_value=v
            else: link(v,m.inputs[key])
        return m.outputs[0]
    blocks = shade(flake,-420,420,'b4b4be','fff3db')
    streaks = shade(brush,-420,120,'353646','bab6ac')
    flakes = shade(tooth,-420,-170,'414151','d2c1ae')
    dye = mix(rgb(base),blocks,.51,'MULTIPLY',-110,370)
    dye = mix(dye,streaks,.39,'OVERLAY',115,295)
    dye = mix(dye,flakes,.29,'OVERLAY',336,275)
    link(dye,bsdf.inputs['Base Color'])
    bump=node('Bump',325,-73)
    bump.inputs['Distance'].default_value=.0035 if cloth else .0018
    bump.inputs['Strength'].default_value=.19 if cloth else .105
    link(brush,bump.inputs['Height'])
    link(bump.outputs[0],bsdf.inputs['Normal'])
    return mat


def palette():
    return {
        'plate':material('01 • Rain iron','878ca0',.37,.52),
        'cheek':material('02 • Blue cheek','72768a',.36,.57),
        'edge':material('03 • Polished arris','b8bed0',.39,.48),
        'horn':material('04 • Forged prongs','575363',.36,.58),
        'seam':material('05 • Crevice','39333f',.13,.70),
        'gold':material('06 • Lamp brass','c19356',.54,.42),
        'bronze':material('07 • Umber','826044',.49,.5),
        'mantle':material('08 • Smoke wool','907467',cloth=True),
        'cowl':material('09 • Collar','9e8271',cloth=True),
        'shade':material('10 • Reverse','544450',cloth=True),
        'hem':material('11 • Wear','baa085',cloth=True),
        'soft':material('12 • Inner neck','64514e',cloth=True),
        'shadow':material('13 • Pitch','10101b',pigment=False),
        'black':material('14 • Silhouette','0c0c14',pigment=False),
        'depth':material('15 • Far leg','191a24',pigment=False),
        'eye':material('16 • Breath','69d2ff',pigment=False,emission=1.22),
        'stone':material('17 • Cut glass','46b5db',.35,.26,emission=.26),
        'leather':material('18 • Old leather','4e3934',.04,.76),
        'wrap':material('19 • Binding','795e51',.1,.8),
        'etch':material('20 • Edge scratch','a6a4aa',.29,.57)
    }


def light(name, position, tint, power, size, target=(0,0,1.56), kind='AREA'):
    data=bpy.data.lights.new(name,kind)
    data.energy=power
    data.color=rgb(tint)[:3]
    if kind=='AREA':
        data.shape='DISK'
        data.size=size
    else:
        data.shadow_soft_size=size
    ob=bpy.data.objects.new(name,data)
    bpy.context.scene.collection.objects.link(ob)
    ob.location=position
    ob.rotation_euler=(Vector(target)-Vector(position)).to_track_quat('-Z','Y').to_euler()
    return ob


def stage(scene):
    world=bpy.data.worlds.new('Blue hour')
    scene.world=world
    world.use_nodes=True
    bg=world.node_tree.nodes.get('Background')
    bg.inputs['Color'].default_value=rgb('acbce8')
    bg.inputs['Strength'].default_value=.41
    light('Overcast',(-2.6,-3.6,6.4),'dee6ff',450,4.1)
    light('Furnace rim',(3.85,-.08,3.2),'ffbd83',392,1.85)
    light('Shaft light',(-1.9,2.6,4.8),'91c6ff',510,2.7)
    light('Reflected amber',(1.3,-4,1.1),'f4cba6',65,3.8)
    cam=bpy.data.cameras.new('Fixed elevation')
    cam.type='ORTHO'
    ob=bpy.data.objects.new('Stage • gameplay',cam)
    scene.collection.objects.link(ob)
    scene.camera=ob
    aim=Vector((0,0,1.475))
    ob.location=(0,-12,2.625)
    ob.rotation_euler=(aim-Vector(ob.location)).to_track_quat('-Z','Y').to_euler()
    cam.ortho_scale=3.52
    scene.render.engine='CYCLES'
    scene.cycles.samples=12
    scene.cycles.max_bounces=3
    scene.cycles.diffuse_bounces=1
    scene.cycles.glossy_bounces=1
    scene.cycles.use_denoising=True
    scene.cycles.use_adaptive_sampling=False
    scene.render.resolution_percentage=100
    scene.render.resolution_x=640
    scene.render.resolution_y=800
    scene.render.film_transparent=True
    scene.render.image_settings.file_format='PNG'
    scene.render.image_settings.color_mode='RGBA'
    scene.render.image_settings.compression=45
    scene.view_settings.view_transform='Standard'
    scene.render.fps=24
    scene.render.use_persistent_data=True


def enable_device(scene,force_cpu):
    if not force_cpu:
        pref=bpy.context.preferences.addons['cycles'].preferences
        for mode in ('OPTIX','CUDA','HIP','METAL','ONEAPI'):
            try:
                devices=pref.get_devices_for_type(mode)
                if any(d.type==mode for d in devices):
                    pref.compute_device_type=mode
                    for d in devices: d.use=d.type==mode
                    scene.cycles.device='GPU'
                    print('Rendering on',mode)
                    return
            except (TypeError,RuntimeError):
                continue
    scene.cycles.device='CPU'
    scene.render.threads_mode='FIXED'
    scene.render.threads=8
