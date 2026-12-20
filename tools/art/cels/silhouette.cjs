'use strict';
// Ink silhouette of the user's maquette. A limb ends in one continuous round
// contour. There are no separate hand, foot, wrist or ankle shapes.
const {Path2D,polar,turn,add,sub,lerp,clamp,mix,gradient,shape}=require('./ink.cjs');
const FLOOR=323;
const FLIPPER=116;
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
  // A seamless shoulder-to-hip contour, with the far limb drawn first.
  const body=new Path2D();
  body.moveTo(...top(-60,15));
  body.bezierCurveTo(...top(-80,59),x-79,y-38,x-59,y-5);
  body.bezierCurveTo(x-43,y+32,x+46,y+33,x+60,y-4);
  body.bezierCurveTo(x+70,y-45,...top(83,82),...top(66,19));
  body.closePath();
  taper(ctx,p.rear,23,12,-16,'#090a10');
  const leg=(l,s)=>{
    const end=l.end;
    const lift=FLOOR-end[1]-14.5;
    const dx=end[0]-x;
    const start=[x+28*s,y-29];
    const knee=[mix(start[0],end[0],.52)+clamp(lift*.7,0,69)+p.drop*.25,
                mix(start[1],end[1],.47)-Math.max(0,dx)*.095];
    const rear=dx<0&&lift>8;
    const heel=end[0];
    const bottom=end[1]+14.5;
    const toe=lift<9?16:rear?2:7;
    const path=new Path2D();
    path.moveTo(start[0]-34,start[1]-6);
    path.bezierCurveTo(start[0]-34,start[1]+35,knee[0]-29,knee[1]-14,knee[0]-22,knee[1]+6);
    path.quadraticCurveTo(heel-16,bottom-22,heel-13,bottom-7);
    path.quadraticCurveTo(heel-11,bottom,heel-3,bottom);
    path.lineTo(heel+8+toe,bottom);
    path.quadraticCurveTo(heel+16+toe,bottom-4,heel+13,bottom-12);
    path.quadraticCurveTo(heel+15,bottom-26,knee[0]+22,knee[1]+10);
    path.bezierCurveTo(knee[0]+38,knee[1]-24,start[0]+35,start[1]+9,start[0]+29,start[1]-15);
    path.closePath();
    shape(ctx,s<0?'#07090f':'#0c0c12',path);
  };
  leg(p.legs[0],-1);
  shape(ctx,'#0b0c12',body);
  leg(p.legs[1],1);
}
function arm(ctx,p) {
  const [x,y]=p.hand.root;
  taper(ctx,p.hand,23,12,p.arm>60?-16:18,
    gradient(ctx,x,y,...p.hand.end,'#100e13','#131217','#1c191c'));
}
module.exports={FLOOR,FLIPPER,layout,shadow,arm};
