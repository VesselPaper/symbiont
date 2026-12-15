"""The unarmoured silhouette. Upper and lower limbs share a skinned hinge."""
from math import pi, sin, cos, radians
from mathutils import Vector
from forms import make, rings, ball, oval, zturn, DIRECTIONS, HIP, NECK

# A slightly soft knee at rest avoids an inverted pole on contact.
def rest_limb(s,leg):
    if leg:
        return [Vector(p) for p in [(0,s*.105,.71),(.065,s*.105,.36),(0,s*.105,.027)]]
    return [Vector(p) for p in [(0,s*.178,1.302),(-.08,s*.193,1.054),(.067,s*.186,.815)]]

def limb(s,side,leg):
    a,b,c=rest_limb(s,leg)
    upper,lower=('Thigh.', 'Shin.') if leg else ('Sleeve.', 'Forearm.')
    profiles, weights = [],[]
    if leg:
        sizes=[(-.14,.054),(-.03,.104),(.23,.111),(.6,.101),(.90,.088),(1,.085),
               (1.14,.085),(1.40,.079),(1.71,.066),(1.95,.052),(2,.050),(2.065,.04),(2.078,.017)]
    else:
        sizes=[(-.20,.038),(-.08,.064),(.35,.061),(.79,.056),(1,.054),(1.23,.053),
               (1.68,.05),(1.9,.045),(2,.044),(2.115,.032),(2.16,.01)]
    for t,r in sizes:
        center=a.lerp(b,t) if t<=1 else b.lerp(c,t-1)
        f=min(1,max(0,(t-.80)/.40))
        shape=oval(center,r*(1.21 if leg else 1),r*(1.04 if leg else .916),16)
        profiles.append(shape)
        weights.extend([f]*len(shape))
    mat='shadow' if s==-1 else 'depth'
    return rings(('Leg ' if leg else 'Arm ')+side,profiles,mat,
        {upper+side:[1-w for w in weights],lower+side:weights},smooth=True)


def make_shadow():
    ball('Under the shroud',(.002,0,1.127),(.204,.201,.428),'black','Mantle',power=.88)
    ball('Pelvis',(0,0,.761),(.173,.206,.185),'black','Root')
    for s,side in DIRECTIONS:
        limb(s,side,True)
        limb(s,side,False)


def wrap():
    # Wrapped scarf, three offset ridges dip towards the clasp.
    for j,(z,r,h,m) in enumerate([(1.348,.347,.153,'soft'),(1.410,.350,.134,'mantle'),(1.472,.337,.136,'cowl')]):
        rows=[]
        for k,dr in [(0,-.071),(.12,-.006),(.30,.011),(.80,.004),(1,-.051)]:
            ring=[]
            for i in range(32):
                a=2*pi*i/32
                b=r+dr+.008*cos(5*a-j)+.006*sin(8*a)
                drop=.023*sin(2*a+.29*j)+.012*cos(3*a-.3*j)
                drop+=.042*sin(a+.72*j)*(-1 if j==1 else 1)
                ring.append(Vector((b*cos(a)-.017,b*.955*sin(a),z+drop+(k-.5)*h)))
            rows.append(ring)
        rings('Fold %d'%(j+1),rows,m,'Mantle',bevel=.0045)
    # Faceted antique brass and enamel pin, worn slightly to one side.
    pivot=Vector((.323,-.123,1.35))
    turn=zturn(-24)
    def rhombus(radius,depth):
        return [pivot+turn@Vector((depth,y,z)) for y,z in
                [(0,radius),(-radius*.83,0),(0,-radius),(radius*.83,0)]]
    rings('Collar • border',[rhombus(.061,-.019),rhombus(.072,.000),
        rhombus(.067,.018),rhombus(.050,.026)],'gold','Mantle',bevel=.0015)
    rings('Collar • setting',[rhombus(.043,.026),rhombus(.035,.033)],'bronze','Mantle')
    rings('Collar • glint',[rhombus(.031,.033),rhombus(.020,.045),
        rhombus(.004,.053)],'stone','Mantle')
