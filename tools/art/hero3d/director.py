"""Actions are keyed at 48 fps. End keys close the loops and are not exported twice."""
from math import radians, sin, cos, pi
from mathutils import Vector,Matrix
from forms import HIP,NECK,zturn,pitch,DIRECTIONS

IDLE=tuple(range(1,98,6))
TROT=tuple(range(105,130,2))
SLASH=(137,138,139,140,142,144,147,150,153,156,157)
TRACKS={'idle':IDLE,'trot':TROT,'sweep':SLASH}
STEPS=48

def roll(deg):
    return Matrix.Rotation(radians(deg),3,'X')

class Pose:
    def __init__(self,x=0,z=.692,lean=0,yaw=-31,nod=3,look=-49,bank=-8,hips=-21):
        self.hip=Vector((x,0,z))
        self.pelvis=zturn(hips)
        self.chest=pitch(lean)@zturn(yaw)
        self.helm=pitch(nod)@roll(bank)@zturn(look)
        self.neck=self.hip+self.chest@(NECK-HIP)
        self.feet={}
        self.hands={}
        self.wind=0.
        self.flare=0.
        self.phase=0.
        self.yaw=yaw
        self.twist=0.
        self.trailing=0.
        for s,side in DIRECTIONS:
            self.feet[s]=Vector((s*.072,s*.11,.027))
            self.hands[s]=self.neck+self.chest@Vector((.075,s*.185,-.71))

def idle(u):
    a=2*pi*u
    breath=sin(a)-.12*sin(2*a)
    p=Pose(x=.007*sin(a-.34),z=.683+.016*breath,lean=.55*cos(a),nod=3.3+.98*sin(a-1.4),
           look=-49+.94*sin(a-.41))
    p.wind=.054+.033*sin(a-.55)
    p.flare=.019+.015*cos(a)
    p.phase=a
    p.trailing=.014*sin(a-.43)
    return p

# Foot target samples measured from the supporting hip for a compact, alternating jog.
SOLE=[(.299,.027),(.17,.027),(.029,.027),(-.122,.027),(-.251,.051),(-.319,.126),
      (-.322,.227),(-.267,.297),(-.119,.315),(.073,.258),(.222,.154),(.299,.079)]

def trot(k):
    a=2*pi*k/12
    drop=cos(2*a-1.12)
    p=Pose(x=.026,z=.616-.042*drop,lean=9+1.65*cos(2*a-.34),
           yaw=-27+8*cos(a-.5),nod=8+2.3*cos(2*a-1.77),
           look=-39+2.4*cos(a-.91),hips=-18-10*cos(a-.24))
    for s,_ in DIRECTIONS:
        x,z=SOLE[(k+(6 if s==1 else 0))%12]
        p.feet[s]=Vector((x+s*.038,s*.115,z))
        sh=p.hip+p.chest@(Vector((0,.178*s,1.302))-HIP)
        arm=s*cos(a-.43)
        p.hands[s]=sh+Vector((.14+.239*arm,s*.024,-.43+.11*arm+.06*abs(arm)))
    p.wind=.63+.059*sin(2*a-1.1)
    p.flare=.38+.11*sin(a-.64)
    p.phase=a
    p.twist=6*sin(a-.7)
    p.trailing=.15+.06*sin(2*a-.4)
    return p

# Root, bend, torso yaw, head pitch/yaw, front and back contacts, leading hand, cloth response.
SWING=[
    (-.018,.65,-3,-43,1,-49, .093,.046,-.086, .01,-.241,-.51,.07,.04,-2),
    (-.081,.544,-11,-66,-5,-54, .239,.121,-.143, -.295,-.176,-.23,.16,.2,-12),
    (.104,.536,19,6,13,-29, .406,.027,-.224, .439,-.274,-.18,.42,.79,-45),
    (.152,.497,25,27,16,-24, .411,.027,-.24, .462,.012,-.34,.97,1.01,-48),
    (.149,.475,26,32,19,-25, .411,.027,-.235, .368,.15,-.473,1.06,.93,-28),
    (.100,.504,19,12,16,-32, .387,.027,-.221, .256,.094,-.574,.846,.76,-11),
    (.025,.563,10,-10,10,-37, .264,.092,-.183, .206,-.135,-.601,.50,.45,6),
    (-.012,.624,3,-28,4,-40, .127,.064,-.131, .072,-.182,-.677,.20,.14,2),
    (-.007,.67,1,-32,3,-41, .078,.027,-.083, .011,-.187,-.701,.066,.053,0),
]

def sweep(k):
    if k in (0,len(SLASH)-1): return idle(0)
    x,z,lean,yaw,nod,look,lead,lead_h,rear,hx,hy,hz,wind,flare,twist=SWING[k-1]
    p=Pose(x,z,lean,yaw,nod,look,hips=-18+12*flare)
    p.feet[1]=Vector((lead,.112,lead_h))
    p.feet[-1]=Vector((rear,-.118,.027))
    p.hands[-1]=p.neck+Vector((hx,hy,hz))
    p.hands[1]=p.neck+Vector((.066-.66*flare,.15+.15*flare,-.68+.39*flare))
    p.wind=wind
    p.flare=flare
    p.twist=twist
    p.phase=k*.72
    p.trailing=flare*.12
    return p

def sample(track,k):
    if track=='trot': return trot(k)
    if track=='sweep': return sweep(k)
    return idle(k/16)
