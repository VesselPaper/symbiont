"""A fitted split cape. Sewn coordinates remain stable across all actions."""
from math import cos, sin, pi, pow, radians, exp
from mathutils import Vector
from forms import NECK, make

# Segment lengths in the weft direction vary to concentrate vertices around small tears.
CUTS = [(0,.09),(.035,.021),(.056,.134),(.060,.036),(.12,.066),
        (.165,.018),(.174,.084),(.19,.04),(.21,.13),(.215,.067),(.263,.016),
        (.29,.141),(.297,.05),(.344,.07),(.355,.157),(.36,.089),(.42,.095),
        (.46,.06),(.47,.184),(.481,.051),(.524,.128),(.56,-.023),
        (.597,.056),(.621,.009),(.645,.085),(.678,.052),(.694,.123),(.71,.043),
        (.734,.066),(.742,.195),(.756,.018),(.797,.064),(.825,.157),
        (.839,.101),(.856,.133),(.875,.274),(.88,.085),(.907,.053),
        (.934,.112),(.951,.212),(.957,.098),(.969,.155),(1,.043)]
COLS = sorted(set([round(i/64,5) for i in range(65) if min(abs(i/64-k) for k,_ in CUTS)>.007]+[k for k,_ in CUTS]))
ROWS = [0,.065,.14,.225,.32,.43,.54,.65,.75,.84,.92,.974,.994,1.]

def cut(u):
    for (a,da),(b,db) in zip(CUTS,CUTS[1:]):
        if u<=b:
            return da+(db-da)*(u-a)/(b-a)
    return CUTS[-1][1]

def pattern(u,t):
    angle=2*pi*u + (1-2*u)*(.047+.41*t**1.8)-.14-.084*t
    h=cut(u)
    v=t*(1-h*t**2)
    a=angle+.044*sin(t*4+u*9)*v
    flutes=(.069*sin(10*a+1.4*t)+.052*cos(6*a-2.1*t)+.022*cos(17*a-t))
    radius=.304+.297*v+.091*v*v+flutes*(.20+.80*v)
    # Shorter front edge, long and uneven back.
    x=radius*cos(a)-.019-.256*v**1.61
    y=radius*.91*sin(a)
    z=1.411-1.162*v+.102*max(0,-cos(a))**2*v
    z+=.053*sin(3*a-t)*v-.016*cos(a)
    return Vector((x,y,z))

def coat():
    n=len(COLS)
    faces=[]
    verts=[pattern(u,v) for v in ROWS for u in COLS]
    for row in range(len(ROWS)-1):
        for col in range(n-1):
            i=row*n+col
            faces.append((i,i+n,i+n+1,i+1))
    cape=make('Mantle • cut wool',verts,faces,['mantle','shade'],'Mantle',thick=.008)
    cape.modifiers[0].use_even_offset=False
    # Negative space at the opening is part of the silhouette.
    cape.shape_key_add(name='Basis')
    return cape

# Offline position constraints. The first row remains sewn to the collar.
def solve(p):
    import numpy as np
    from forms import zturn, pitch
    ref=np.array([[tuple(pattern(u,t)-NECK) for u in COLS] for t in ROWS],dtype=float)
    target=np.empty_like(ref)
    t=np.array(ROWS)[:,None]
    u=np.array(COLS)[None,:]
    a=2*pi*u
    opening=(1-2*u)*p.flare*(.37+.64*t)
    # Advect the free edge towards the rear; folds respond later than the shoulders.
    drag=p.wind*(.59+.34*t)*(.85-.19*np.cos(a)) + .065*p.flare*np.cos(a*3-4*t+p.phase)
    swing=(np.radians(p.twist)*t**.83+opening*t+.05*np.sin(a*2-4*t+p.phase)*t)
    x,y,z=ref.transpose(2,0,1)
    side=x*np.sin(swing)+y*np.cos(swing)
    along=x*np.cos(swing)-y*np.sin(swing)
    along-=p.trailing*t**1.37
    side+=.04*t*np.sin(a*2+p.phase-2.6*t)*p.flare
    local=np.stack([along,side,z],axis=2)
    waist=local@np.array(zturn(p.yaw)).T
    base=ref@np.array(p.chest).T
    h=np.clip(t*3,0.,1.)
    x,y,z=waist.transpose(2,0,1)
    reach=x*np.cos(drag)+z*np.sin(drag)
    up=z*np.cos(drag)-np.minimum(x,.115)*np.sin(drag)
    # Guide the far edge around the back rather than folding it through the legs.
    side=y + .106*p.flare*np.sin(a)*t
    target[:]=np.stack([reach,side,up],axis=2)*h[...,None]+base*(1-h[...,None])
    target+=np.array(p.neck)
    pt=target.copy()
    # Enforce length along the cut, and preserve some freedom across the pleats.
    def length(d): return np.linalg.norm(d,axis=2,keepdims=True)
    warp=length(ref[1:]-ref[:-1])
    weft=length(ref[:,1:]-ref[:,:-1])
    for _ in range(14):
        d=pt[1:]-pt[:-1]
        err=d*(1-warp/np.maximum(length(d),1e-6))*.39
        pt[1:]-=err
        pt[:-1]+=err
        d=pt[:,1:]-pt[:,:-1]
        err=d*(1-weft/np.maximum(length(d),1e-6))*.22
        pt[:,1:]-=err
        pt[:,:-1]+=err
        # Each thigh and calf is a capsule with a little added cloth clearance.
        for segments in p.legs:
            for j,(a1,b1) in enumerate(zip(segments,segments[1:])):
                d=np.array(b1-a1)
                closest=np.array(a1)+np.clip((pt-np.array(a1))@d/(d@d),0,1)[...,None]*d
                gap=pt-closest
                distance=np.maximum(length(gap),1e-6)
                pt+=gap*np.maximum(0,(.123 if j==0 else .094)/distance-1)
        pt[0]=target[0]
        pt[:,:,2]=np.maximum(pt[:,:,2],.055)
    return ((pt-np.array(p.neck))@np.array(p.chest)+np.array(NECK)).reshape(-1,3).astype('float32')

def bake(cape,p,track,n,frames):
    # Morph targets compensate for inertia and collision in the spine's local space.
    shape=cape.shape_key_add(name='%s %02d'%(track,n+1),from_mix=False)
    shape.data.foreach_set('co',solve(p).ravel())
    seq=[(frames[n]-1 if n==0 else frames[n-1],0.),(frames[n],1.),
         (frames[n]+1 if n==len(frames)-1 else frames[n+1],0.)]
    for frame,value in seq:
        shape.value=value
        shape.keyframe_insert(data_path='value',frame=frame)
