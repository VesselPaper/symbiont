"""Build the traveller in Blender or with the official bpy Python module."""
import argparse
import sys
from pathlib import Path
from math import radians
import bpy
from mathutils import Vector

sys.path.insert(0,str(Path(__file__).resolve().parent))
import look, forms, iron, body, fabric, rig, director, paint

def options():
    args=argparse.ArgumentParser()
    args.add_argument('--out',type=Path,required=True)
    args.add_argument('--cpu',action='store_true')
    args.add_argument('--samples',type=int,default=10)
    args.add_argument('--height',type=int,default=800)
    args.add_argument('--name',default='study')
    args.add_argument('--save',action='store_true')
    args.add_argument('--frames',type=str,default='1')
    args.add_argument('--all',action='store_true')
    args.add_argument('--square',action='store_true')
    args.add_argument('--turn',type=float,default=0)
    return args.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else sys.argv[1:])

def build(opt):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    look.stage(scene)
    forms.PARTS.clear()
    forms.PAINT.update(look.palette())
    paint.palette(Path(__file__).resolve().parents[3]/"art/hero3d/traveller-source.png")
    iron.helm()
    iron.back_grip()
    body.make_shadow()
    body.wrap()
    cape=fabric.coat()
    eye=look.light('Inner radiance',(.566,-.023,1.877),'229aff',.44,.052,kind='POINT')
    arm=rig.Skeleton()
    scene.frame_start=1
    scene.frame_end=director.SLASH[-1]
    requests=[int(v) for v in opt.frames.split(',')]
    tracks={}
    for tr,keys in director.TRACKS.items():
        scene.timeline_markers.new(tr.upper(),frame=keys[0])
        for k,f in enumerate(keys):
            if not (opt.save or opt.all) and f not in requests: continue
            p=director.sample(tr,k)
            arm.key(p,f,eye)
            fabric.bake(cape,p,tr,k,keys)
            if k+1<len(keys):
                tracks[f]=(tr,k)
    for action in bpy.data.actions:
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    for curve in bag.fcurves:
                        for pt in curve.keyframe_points:
                            pt.interpolation='LINEAR'
    if opt.turn:
        arm.ob.rotation_euler.z=radians(opt.turn)
        eye.parent=arm.ob
    scene.render.resolution_x=opt.height if opt.square else int(opt.height*.8)
    scene.render.resolution_y=opt.height
    scene.cycles.samples=opt.samples
    scene.frame_set(1)
    scene.render.filepath='//renders/traveller_'
    if opt.save:
        bpy.ops.wm.save_as_mainfile(filepath=str(opt.out/'Traveller.blend'),compress=True)
    look.enable_device(scene,opt.cpu)
    for f in (tracks if opt.all else requests):
        scene.frame_set(f)
        tr,k=tracks.get(f,('close',f))
        label=('%s_%02d'%(tr,k)) if opt.all else '%s_%03d'%(opt.name,f)
        scene.render.filepath=str(opt.out/(label+'.png'))
        print('POSE',f,label,flush=True)
        bpy.ops.render.render(write_still=True)

if __name__=='__main__':
    args=options()
    args.out=args.out.resolve()
    args.out.mkdir(parents=True,exist_ok=True)
    build(args)
