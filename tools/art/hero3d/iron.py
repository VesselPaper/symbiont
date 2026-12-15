"""Plate construction with real visor aperture, solid rolled edges and forged horns."""
from math import sin, cos, radians, pi
from mathutils import Vector
from forms import make, rings, ball, oval, sp, tube, zturn, PAINT, NECK
from paint import fit,project,wrap_uv,swatch,FRONT,PORTRAIT

def shell(deg,z,r=1.,shift=0.):
    a=radians(deg)
    return Vector((.504*sp(cos(a),.85)*r+shift,.482*sp(sin(a),.89)*r,z))

def surface(name,lines,uv,paint,bevel=0.,thick=0.,wrap=False,hidden=()):
    n=len(lines[0])
    vs=[v for l in lines for v in l]
    fs=[]
    mats=[]
    for j in range(len(lines)-1):
        for i in range(n if wrap else n-1):
            a=j*n+i
            b=j*n+(i+1)%n
            fs.append((a,b,b+n,a+n))
            mats.append(2 if i in hidden else 0)
    obj=make(name,vs,fs,paint,bevel=bevel,thick=thick,indices=mats)
    return wrap_uv(obj,[q for l in uv for q in l])

# The centre of the shell has an extra two facets to catch the light at the brow.
ANGLES=(-180,-157,-135,-114,-90,-70,-53,-44,-34,-27,-23,-14,2,25,44,66,90,112,136,157)
# At each latitude, hand-fit the visible silhouette. Unseen sectors keep the rear curvature.
RIM=[(329,653),(353,655),(437,666),(516,678),(580,686)]
LOW=[(334,453),(365,478),(435,527),(506,537),(578,541),
     (608,534),(645,508),(659,514),(668,504),(684,485),(735,506),(792,532),(835,528)]
SEAT=[(338,446),(366,467),(435,518),(504,526),(576,487),
     (609,472),(638,460),(653,456),(664,453),(677,447),(745,465),(798,480),(839,491)]
DOME=[(370,373),(401,346),(461,362),(552,399),(577,457),
      (604,451),(629,441),(646,436),(656,433),(681,424),(751,449),(797,466),(844,491)]
VAULT=[(415,337),(449,308),(495,299),(550,298),(604,309),
       (626,318),(649,319),(665,323),(678,328),(702,339),(770,368),(803,397),(820,427)]
PEAK=[(501,276),(527,271),(565,264),(592,266),(638,269),
      (646,270),(661,272),(671,273),(684,275),(693,279),(729,291),(748,306),(770,334)]

def helm():
    ball('Silent face',(.013,0,1.884),(.475,.452,.397),'face',n=40,steps=26,power=.88)
    ball('Blue ember',(.49,-.083,1.865),(.027,.051,.075),'eye',n=28,steps=20)
    rows=[]
    tex=[]
    for j,(guides,z,width,shift) in enumerate([
            (SEAT,2.033,1.,0.),(DOME,2.162,.937,-.008),(VAULT,2.351,.764,-.027),
            (PEAK,2.437,.418,-.054)]):
        points=[]
        for i,d in enumerate(ANGLES):
            v=shell(d,z,width,shift)
            if 2<=i<=14:
                v=fit(v,guides[i-2])
            points.append(v)
        # Keep the paint inside each facet and off the silhouette of either horn.
        uv=[(522,454)]*len(ANGLES)
        for i,(x,y) in enumerate(guides):
            if i==0: x+=7
            if i>=10: x-=6
            if j==3: y+=6
            if i<=4 and j in (1,2) and 375<x<530:
                y=max(y,420) if x<485 else 432
            if i in (11,12) and j==3:
                x=min(698,x)
            if i==12 and j==1: x-=7
            uv[i+2]=(x,y)
        rows.append(points)
        tex.append(uv)
    m=surface('Crown • hammered steel',rows,tex,['steel_ink','seam','plate','seam'],
              .0025,.017,True,(0,1,14,15,16,17,18,19))
    # Replace the sectors behind the horn base with a clean patch of the iron.
    uv=m.data.uv_layers.active
    for f in m.data.polygons:
        if (f.index%20 in [2,3,4] and f.index>=20) or (f.index%20==13 and f.index>=20):
            for k,ind in enumerate(f.loop_indices):
                x,y=[(458,495),(535,508),(555,438),(463,436)][k]
                uv.data[ind].uv=(x/1024,1-y/1536)
    swatch(make('Top plate',rows[-1],[list(range(len(ANGLES)))],'steel_ink'),(551,310,130,55),0,1)
    cheeks(rows[0])
    visor(rows[0])
    horn(-1)
    horn(1)


def cheeks(crown):
    idx=list(range(14,len(ANGLES)))+list(range(7))
    bottom=[]
    tex=[]
    for i in idx:
        v=shell(ANGLES[i],1.695,1.01)
        if 2<=i<=6:
            a,b=RIM[i-2]
            v=fit(v,(a,b))
            tex.append((max(335,min(571,a)),b-6))
        elif i==14:
            v=fit(v,(836,672))
            tex.append((829,666))
        else: tex.append((355,540))
        bottom.append(v)
    top=[crown[i] for i in idx]
    upper=[(361,530)]*8+[(338,459),(368,482),(436,536),(506,542),(572,544)]
    surface('Lower guard',[bottom,top],[tex,upper],['steel_ink','seam','cheek','seam'],.002,.022,
            hidden=tuple(range(8)))
    # The narrow brass binding sits proud of the cheek and follows the break in the shell.
    for s in [-1,1]:
        chain=[]
        if s==-1:
            for j in [8,9,10]:
                t=top[j]; b=bottom[j]
                chain.append(t.lerp(b,.036)+Vector((0,-.01,0)))
        else:
            chain=[shell(d,1.94,1.011) for d in [135,113,90]]
        chain.append((bottom[10]+Vector((0,-.01,0))) if s==-1 else shell(90,1.703,1.019))
        for a,b in zip(chain,chain[1:]):
            tube('Burnished seam',a,b,.008,'bronze',n=6,bevel=.0013)
        for z in [.31,.76]:
            if s==-1:
                c=bottom[10].lerp(top[10],z).lerp(bottom[9].lerp(top[9],z),.38)
            else: c=shell(101,1.7+z*.26)
            normal=Vector((-.16,s,0)).normalized()
            tube('Brass socket',c,c+normal*.014,.021,'seam',n=10,bevel=.002)
            ball('Rivet',c+normal*.014,(.016,.014,.017),'bronze',n=10,steps=7,smooth=False)


def visor(crown):
    js=list(range(6,15))
    base=[fit(shell(ANGLES[i],2.04,1.033),LOW[i-2],depth=.002) for i in js]
    upper=[crown[i] for i in js]
    uv1=[(582,533),(609,523),(644,500),(658,504),(667,497),(683,477),(735,498),(789,522),(830,523)]
    uv2=[(582,488),(610,474),(638,462),(653,457),(664,455),(679,449),(744,465),(793,481),(834,492)]
    surface('Cut visor', [base,upper],[uv1,uv2],['silver_ink','cheek'],.003,.034)
    for left in (True,False):
        # Cheek notches have a saw-tooth kick at the bottom of the opening.
        a1,a2=(-53,-44) if left else (25,44)
        guide=[((581,686),(627,691)),((580,671),(646,645)),((579,640),(611,628)),
               ((578,541),(608,534))] if left else [
               ((801,681),(838,672)),((801,656),(847,638)),((798,632),(836,625)),
               ((792,532),(835,528))]
        rail=[]
        uv=[]
        for row,(a,b) in enumerate(guide):
            z=[1.663,1.733,1.791,2.04][row]
            v=[fit(shell(d,z,1.03),q) for d,q in [(a1,a),(a2,b)]]
            if row==3: v=base[:2] if left else base[-2:]
            rail.append(v)
            uv.append([(a[0]+5,a[1]-3),(b[0]-5,b[1]-4)])
        surface('Notched cheek',rail,uv,['silver_ink','cheek'],.0025,.029)
        if left:
            # Connect the raised rim back to the actual side wall.
            inside=[fit(shell(-53,1.695,1.01),RIM[-1]),crown[6]]
            patch=[inside[0],rail[0][0],rail[1][0],rail[2][0],rail[3][0],inside[1]]
            make('Cheek reveal',patch,[(0,1,2),(0,2,3),(0,3,4),(0,4,5)],'cheek')

def horn(s):
    # Lens-shaped cross sections follow the load-bearing ridge into the dome.
    near=[((466,390),(525,366),.245,.115),((469,408),(557,364),.333,.121),
          ((430,377),(511,310),.397,.137),((363,269),(448,229),.450,.104),
          ((382,122),(423,158),.46,.059),((394,26),(397,29),.455,.003)]
    far=[((685,350),(766,382),-.205,.071),((704,311),(816,369),-.215,.112),
         ((723,246),(826,279),-.226,.094),((739,84),(743,87),-.246,.003)]
    section=near if s==-1 else far
    profiles=[]
    uvs=[]
    for j,(a,b,offset,r) in enumerate(section):
        row=[]
        a,b=Vector(a),Vector(b)
        for k in range(8):
            ang=2*pi*k/8
            f=.5+.5*cos(ang)
            v=a.lerp(b,f)
            base=fit(NECK,v)
            co=base+PORTRAIT.helm.transposed()@(FRONT*(offset+r*sin(ang)))
            row.append(co)
            uv=a.lerp(b,.095+.81*f)
            if j==0: uv.y-=30 if s==-1 else 35
            if j==len(section)-1:
                uv.x+=.2
                uv.y+=23
            if s==1 and j<2: uv=Vector((763+33*f,206+28*j))
            if s==-1 and j==1: uv.y-=8
            uvs.append(uv)
        profiles.append(row)
    obj=rings('Forged prong',profiles,'horn_ink',bevel=.0016)
    wrap_uv(obj,uvs)
def back_grip():
    # Short hilt only. No independent blade or weapon is held during the sweep.
    base=Vector((-.352,-.243,1.231))
    d=Vector((-.56,-.065,.82)).normalized()
    q=Vector((d.z,0,-d.x))
    def point(l): return base+d*l
    tube('Wrapped stub',point(-.16),point(.58),.049,'leather','Mantle',10,bevel=.004)
    for j in range(6):
        start=.258+j*.051
        tube('Grip wrap',point(start),point(start+.028),.053,'wrap','Mantle',10,bevel=.004)
    tube('Pommel neck',point(.534),point(.558),.059,'bronze','Mantle',10,bevel=.004)
    tube('Guard',point(.193)-q*.17,point(.193)+q*.17,.031,'cheek','Mantle',6,bevel=.006)
    ball('Pommel',point(.608),(.085,.083,.083),'cheek','Mantle',n=7,steps=4,smooth=False)
