"""Editable skeleton and world-space two-link authoring. Poses are baked as FK keys."""
import math
import bpy
from mathutils import Matrix,Vector
from forms import HIP,NECK,DIRECTIONS,PARTS
from body import rest_limb

class Skeleton:
    def __init__(self):
        data=bpy.data.armatures.new('Traveller • skeleton')
        rig=bpy.data.objects.new('Traveller | pose rig',data)
        self.ob=rig
        bpy.context.scene.collection.objects.link(rig)
        bpy.context.view_layer.objects.active=rig
        rig.select_set(True)
        rig.show_in_front=False
        data.display_type='STICK'
        bpy.ops.object.mode_set(mode='EDIT')
        def bone(name,base,tip,parent=None):
            b=data.edit_bones.new(name)
            b.head=base
            b.tail=tip
            if parent: b.parent=data.edit_bones[parent]
        bone('Root',HIP,HIP+Vector((0,0,.128)))
        bone('Mantle',HIP,NECK,'Root')
        bone('Crown',NECK,NECK+Vector((0,0,.704)),'Mantle')
        for s,side in DIRECTIONS:
            for leg,prefix,distal,parent in [(True,'Thigh.','Shin.','Root'),(False,'Sleeve.','Forearm.','Mantle')]:
                a,b,c=rest_limb(s,leg)
                bone(prefix+side,a,b,parent)
                bone(distal+side,b,c,prefix+side)
        bpy.ops.object.mode_set(mode='OBJECT')
        for ob,weights in PARTS:
            ob.parent=rig
            if isinstance(weights,str):
                vg=ob.vertex_groups.new(name=weights)
                vg.add(list(range(len(ob.data.vertices))),1.,'REPLACE')
            else:
                for name,values in weights.items():
                    vg=ob.vertex_groups.new(name=name)
                    for i,w in enumerate(values):
                        if w>0: vg.add([i],w,'REPLACE')
            arm=ob.modifiers.new('Follow gesture','ARMATURE')
            arm.object=rig
            arm.use_deform_preserve_volume=True
            ob.modifiers.move(len(ob.modifiers)-1,0)
        self.last={}
        self.transforms={}

    def set(self,bone,head,rotation,frame):
        pose=self.ob.pose.bones[bone]
        rest=pose.bone.matrix_local
        world=Matrix.Translation(head)@rotation.to_4x4()@Matrix.Translation(-rest.translation)
        local=world
        if pose.parent:
            local=self.transforms[pose.parent.name].inverted()@world
        basis=rest.inverted()@local@rest
        self.transforms[bone]=world
        q=basis.to_quaternion()
        if bone in self.last: q.make_compatible(self.last[bone])
        self.last[bone]=q.copy()
        pose.rotation_mode='QUATERNION'
        pose.location=basis.translation
        pose.rotation_quaternion=q
        for key in ('location','rotation_quaternion'):
            pose.keyframe_insert(data_path=key,frame=frame,group=bone)
        return world

    def link(self,s,side,is_leg,foot,pole,frame):
        a,b,c=rest_limb(s,is_leg)
        root=self.transforms['Root' if is_leg else 'Mantle']@a
        u,l=(b-a).length,(c-b).length
        reach=foot-root
        vector=reach.normalized()
        d=max(.01,min(reach.length,u+l-.00001))
        h=(u*u-l*l+d*d)*.5/d
        radius=math.sqrt(max(0,u*u-h*h))
        offset=(pole-vector*pole.dot(vector)).normalized()
        hinge=root+vector*h+offset*radius
        end=root+vector*d
        first=(b-a).rotation_difference(hinge-root).to_matrix()
        second=(c-b).rotation_difference(end-hinge).to_matrix()
        self.set(('Thigh.' if is_leg else 'Sleeve.')+side,root,first,frame)
        self.set(('Shin.' if is_leg else 'Forearm.')+side,hinge,second,frame)
        return (root,hinge,end)

    def key(self,p,f,light):
        self.set('Root',p.hip,p.pelvis,f)
        self.set('Mantle',p.hip,p.chest,f)
        head=self.set('Crown',p.neck,p.helm,f)
        light.location=head@Vector((.544,-.083,1.865))
        light.keyframe_insert(data_path='location',frame=f)
        p.legs=[]
        p.arms=[]
        for s,side in DIRECTIONS:
            p.legs.append(self.link(s,side,True,p.feet[s],Vector((1,s*.16,.02)),f))
            p.arms.append(self.link(s,side,False,p.hands[s],Vector((-.93,s*.34,-.54)),f))
        return head
