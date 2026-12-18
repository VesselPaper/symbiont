'use strict';
// Ink silhouette of the user's maquette. A limb ends in one continuous round
// contour. There are no separate hand, foot, wrist or ankle shapes.
const {Path2D,polar,turn,add,sub,lerp,clamp,mix,gradient,shape}=require('./ink.cjs');
const FLOOR=323;
const FLIPPER=93;
function layout(p) {
  const hip=[p.shift,196+p.drop];
  const neck=add(hip,turn([0,-196],p.lean));
  const shoulder=(s)=>add(neck,turn([s*74,48],p.lean));
  const limb=(root,angle,reach)=>({root,end:add(root,polar(angle,reach))});
  const hand=limb(shoulder(1),p.arm,FLIPPER);
  const rear=limb(shoulder(-1),p.far,FLIPPER);
  const leg=(s,x,lift)=>({
    root:add(hip,[s*36,-12]),
    end:[p.shift+x,FLOOR-lift-14.5],
  });
  return {...p,hip,neck,hand,rear,legs:[leg(-1,p.left,p.upL),leg(1,p.right,p.upR)]};
}
const mul=([x,y],f)=>[x*f,y*f];
const normal=([x,y])=>[y,-x];
function unit([x,y]) {
  const d=Math.max(.001,Math.hypot(x,y));
  return [x/d,y/d];
}
function taper(ctx,limb,r0,r1,bend,color) {
  const {root,end}=limb;
  const travel=sub(end,root);
  const n=normal(unit(travel));
  const along=unit(travel);
  const tipDir=unit([travel[0]-bend*n[0],travel[1]-bend*n[1]]);
  const start=n;
  const tip=normal(tipDir);
  const side=(point,f,axis=n)=>add(point,mul(axis,f));
  const control=(u,w)=>side(lerp(root,end,u),w);
  const a=side(root,-r0,start),b=side(root,r0,start);
  const c=side(end,r1,tip),d=side(end,-r1,tip);
  const path=new Path2D();
  path.moveTo(...a);
  path.bezierCurveTo(...side(a,-r0,along),...side(b,-r0,along),...b);
  path.bezierCurveTo(...control(.34,r0*.98+bend*.24),
    ...side(c,-r1*1.45,tipDir),...c);
  // Use a true pair of quarter-rounds so the outline has no flat toe.
  const axis=[-tip[1],tip[0]];
  const cap=side(end,r1,axis);
  const k=.552285*r1;
  path.bezierCurveTo(...side(c,k,axis),...side(cap,k,tip),...cap);
  path.bezierCurveTo(...side(cap,-k,tip),...side(d,k,axis),...d);
  path.bezierCurveTo(...side(d,-r1*1.45,tipDir),
    ...control(.34,-r0*.98+bend*.24),...a);
  path.closePath();
  shape(ctx,color,path);
}
function shadow(ctx,p) {
  const [x,y]=p.hip;
  const top=(a,b)=>add(p.neck,turn([a,b],p.lean));
  const feet=p.legs.map(leg=>leg.end).sort((a,b)=>a[0]-b[0]);
  const span=feet[1][0]-feet[0][0];
  const mid=lerp(feet[0],feet[1],.5);
  const arch=[mix(x,mid[0],.34),Math.min(y+44+clamp((50-span)/24)*19,...feet.map(q=>q[1]-15))];
  const radius=14.5;
  // A tangent shared by the two inner curves produces a smooth inverted U.
  const handle=clamp((span-2*radius)*.4,6,55);
  taper(ctx,p.rear,17.8,12,-8,'#100f14');
  for(const s of [-1,1]) {
    const end=feet[s<0?0:1];
    const tangent=unit([s*clamp((Math.abs(end[0]-x)-31)/122,-.14,.70),1]);
    const outward=mul([tangent[1],-tangent[0]],s);
    const foot=(a,b)=>add(end,add(mul(outward,a),mul(tangent,b)));
    const path=new Path2D();
    // Both shoulders tuck into the collar. The neck is hidden by that fold.
    path.moveTo(...top(-s*16,42));
    path.bezierCurveTo(...top(s*12,44),...top(s*57,22),...top(s*77,33));
    path.bezierCurveTo(...top(s*87,60),x+s*85,y-98,x+s*76,y-23);
    const outer=clamp((end[1]-y)*.39,9,38);
    path.bezierCurveTo(x+s*72,y+21,...foot(radius,-outer),...foot(radius,0));
    const k=radius*.552285;
    path.bezierCurveTo(...foot(radius,k),...foot(k,radius),...foot(0,radius));
    path.bezierCurveTo(...foot(-k,radius),...foot(-radius,k),...foot(-radius,0));
    path.bezierCurveTo(...foot(-radius,-Math.max(7,(end[1]-arch[1])*.41)),
      arch[0]+s*handle,arch[1],...arch);
    path.lineTo(x-16*s,y+4);
    path.closePath();
    shape(ctx,gradient(ctx,x-96,y,x+100,y,'#141419','#101015','#111015','#18161b'),path);
  }
}
function arm(ctx,p) {
  const [x,y]=p.hand.root;
  taper(ctx,p.hand,17.8,12,p.arm>60?-11:7,
    gradient(ctx,x,y,...p.hand.end,'#100e13','#131217','#1c191c'));
}
module.exports={FLOOR,FLIPPER,layout,shadow,arm};
