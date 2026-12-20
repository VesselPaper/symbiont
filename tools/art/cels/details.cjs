'use strict';
// Paint in the model sheet's coordinates. Steel and the jewel do not stretch.
const {Path2D,poly,shape,turn,add,lerp,withFrame,texture,stroke,ellipse,gradient,clamp}=require('./ink.cjs');

const SHELL='M 191 80 H 451 V 418 L 399 436 Q 377 455 333 439 C 301 432 267 410 234 426 L 225 413 L 195 412 L 195 382 L 190 372 Z';
const BAND='M 234 432 Q 243 419 277 427 Q 365 457 404 436 L 418 444 L 425 456 L 420 468 L 430 480 L 426 492 L 430 504 L 420 499 L 397 493 L 377 506 L 357 490 Q 313 496 282 497 L 247 484 L 220 492 L 219 474 L 226 460 L 233 452 Z';
const OPEN='M 182 70 H 455 V 424 L 414 412 L 423 393 L 414 341 L 374 324 L 345 347 L 347 389 L 360 394 L 350 417 L 196 412 L 196 364 L 191 353 Z';
function cell(ctx,art,outline,source) {
  ctx.save();
  ctx.translate(-320,-435);
  ctx.clip(new Path2D(outline));
  const [x,y,w,h]=source;
  ctx.drawImage(art,x,y,w,h,x,y,w,h);
  ctx.restore();
}
function scarf(ctx,art,m) {
  withFrame(ctx,[0,0],m.tie,()=>{

    // Shadow where two turns of wool meet the brooch.
    shape(ctx,'#493838','M-96 32 L-57 9 L69 13 L103 35 L83 57 L48 46 L-32 66 L-96 48 Z');
    cell(ctx,art,BAND,[213,411,226,102]);
    stroke(ctx,'#cf9e726e',1.5,[[35,43],[56,19],[75,43]]);
    poly(ctx,'#f8f4d8af',[50,43],[56,34],[57,39]);
    ellipse(ctx,'#cefbff',56,41,2.8,3);
  });
}
function crown(ctx,art,p,empty=false) {
  const pivot=[p.lean*.14,-12+p.breath];
  const angle=empty?0:p.nod;
  if(!empty) ellipse(ctx,'#141215',0,-13,80,33);
  withFrame(ctx,pivot,angle,()=>{
    ctx.translate(0,12);
    if(!empty) {
      ellipse(ctx,'#131215',-2,-43,88,54,4);
      cell(ctx,art,SHELL,[183,83,271,382]);
      // Rebuild the brow in three-quarter view. The narrow return plane on
      // the right carries the second eye behind the central nasal guard.
      const visor="M -3 -92 L 46 -124 L 89 -113 L 106 -123 L 121 -107 L 121 -37 L 102 -19 L 39 -9 L -1 -28 Z";
      shape(ctx,gradient(ctx,0,-118,18,-4,"#040811","#060917","#07070d"),visor);
      for (const [x,y,r] of [[53,-65,10],[107,-67,6.9]]) {
        const halo=ctx.createRadialGradient(x,y,1,x,y,34);
        halo.addColorStop(0,'#4ec9ffeb');
        halo.addColorStop(.49,'#007cf5a2');
        halo.addColorStop(1,'#0363db00');
        ellipse(ctx,halo,x,y,36,36);
        ellipse(ctx,'#70eaff',x,y,r,16.2,-3);
        ellipse(ctx,'#c9fcff',x-.2,y-1,r*.75,14.6,-3);
      }
      const frame="M -16 -111 L 42 -147 L 86 -136 L 107 -144 L 128 -113 L 128 -37 L 119 -32 L 117 -102 L 105 -117 L 95 -110 L 95 -24 L 85 -21 L 78 -25 L 78 -106 L 43 -119 L 2 -93 L 3 -48 L 17 -42 L 11 -23 L -14 -29 Z";
      shape(ctx,gradient(ctx,-14,-117,120,-8,"#8493a7","#687b91","#344058","#535e77"),frame);
      texture(ctx,frame);
      stroke(ctx,"#d7b88f",2.4,[[-7,-104],[43,-132],[85,-119],[108,-131],[123,-111]]);
      stroke(ctx,"#b4bfc9",3.4,[[85,-119],[85,-24]]);
      stroke(ctx,"#ffe0ac",2.1,[[95,-105],[95,-25],[85,-22]]);
      poly(ctx,"#43516c",[41,-148],[85,-136],[61,-195]);
      poly(ctx,"#78859a",[85,-136],[61,-195],[96,-155]);
      stroke(ctx,"#e4e7da",1.6,[[62,-192],[86,-139],[45,-146]]);
    } else {
      shape(ctx,'#1f1e29','M 11 -95 L 104 -108 L 110 -34 L 70 -47 L 20 -31 Z');
      cell(ctx,art,OPEN,[183,83,271,367]);
    }
    // Thin warm wear on the upper edges is kept legible at the map's scale.
    poly(ctx,'#ffcf917a',[-125,-124],[-101,-158],[-94,-163],[-114,-137]);
    poly(ctx,'#d6dff1aa',[3,-109],[37,-138],[15,-117],[9,-110],[20,-100]);
    stroke(ctx,'#ffd39791',1.3,[[-112,-201],[-91,-265],[-86,-278]]);
    stroke(ctx,'#f6dcac75',1.4,[[31,-285],[60,-243],[65,-232]]);
    for(const [x,y] of [[-94,-75],[-94,-35]]) {
      ellipse(ctx,'#362d30',x,y,4.8,5.3);
      ellipse(ctx,'#94745a',x-.3,y-.7,3.5,3.5);
      ellipse(ctx,'#dab995',x-1,y-2.2,1.65,1.35);
    }
    stroke(ctx,'#362f38aa',2,[[-123,-118],[-80,-94],[-78,-24]]);
    stroke(ctx,'#c7a17a9c',1.6,[[-122,-120],[-79,-95],[-77,-25]]);
  });
  return {
    eye:add(pivot,turn([53,-53],angle)),
    helmet:add(pivot,turn([0,-168],angle))
  };
}

// The two stitches are material points on the outside of the painted near
// leaf. Both the point and the tangent change with the cloth, not the torso.
function fastening(ctx,m,p,equipped) {
  const a=m.near(.093,.225);
  const b=m.near(.238,.39);
  const center=lerp(a,b,.36);
  const heading=Math.atan2(a[0]-b[0],b[1]-a[1])*180/Math.PI;
  const angle=clamp(-23-m.flow*42 + heading*.18 + p.twist*5,-82,-18);
  if(!equipped) return {mount:center,grip:center,angle};
  withFrame(ctx,center,angle,()=>{
    shape(ctx,'#38262766','M-24 -30 L 25 -21 L 21 48 L 8 78 L -11 68 L-20 43 Z');
    const boot='M-24 -49 L 21 -46 L 18 41 L 6 62 L -10 61 L-20 37 Z';
    shape(ctx,gradient(ctx,-24,0,24,0,'#3f3132','#655051','#302932'),boot);
    texture(ctx,boot,.82);
    poly(ctx,'#a58363',[-19,35],[-14,38],[-14,-46],[-22,-45]);
    if(p.sheath>.56) withFrame(ctx,[0,-(1-p.sheath)*42],0,()=>{
      // The grip stays opaque until it clears the tie.
      // A small exterior hilt on the costume. The attack is a painted stroke.
      const grip='M -14 -171 L 13 -171 L 15 -63 L 20 -57 L 18 -24 L -18 -24 L -20 -65 Z';
      shape(ctx,gradient(ctx,-16,0,17,0,'#34292b','#645052','#372d34'),grip);
      for(let i=0;i<7;i++) {
        const y=-151+i*12.6;
        poly(ctx,'#21191edb',[-15,y+2],[14,y-3],[13,y+5],[-15,y+10]);
        poly(ctx,i%2?'#655558':'#59494a',[-15,y-1],[14,y-7],[15,y+2],[-14,y+7]);
        poly(ctx,'#947867a0',[-15,y-1],[-7,y-3],[2,y+2],[-15,y+6]);
      }
      texture(ctx,grip,.81);
      const end='M-26 -178 L-17 -192 L7 -196 L24 -183 L28 -170 L16 -156 L-14 -154 L-28 -165 Z';
      shape(ctx,'#52454a',end);
      poly(ctx,'#837573',[-26,-178],[-17,-192],[7,-196],[24,-183],[8,-171],[-12,-171]);
      poly(ctx,'#726262',[24,-183],[8,-171],[5,-159],[20,-161],[28,-170]);
      poly(ctx,'#b49d89',[-26,-178],[-18,-191],[1,-195],[11,-192],[-11,-187]);
      texture(ctx,end);
      const guard='M -42 -71 L 39 -71 L 46 -62 L 42 -49 L -41 -50 L -46 -58 Z';
      shape(ctx,'#4c444c',guard);
      poly(ctx,'#857980',[-42,-71],[39,-71],[46,-62],[-37,-61],[-46,-58]);
      poly(ctx,'#c09266',[-42,-71],[11,-71],[-33,-68],[-45,-60]);
      poly(ctx,'#352b34',[-41,-50],[42,-49],[43,-56],[-41,-53]);
      texture(ctx,guard,.88);
    });
    for(const h of [-21,20]) {
      const left=h<0?-30:-31;
      poly(ctx,'#342629',[left,h-8],[-12,h-12],[30,h-7],[35,h+6],[17,h+12],[left,h+7]);
      poly(ctx,'#785341',[left,h-7],[-9,h-9],[33,h-5],[32,h+6],[19,h+7],[left+2,h+4]);
      poly(ctx,'#977252',[-20,h-7],[-10,h-9],[17,h-7],[18,h+4],[-14,h+3]);
      stroke(ctx,'#cf9767',1.1,[[-24,h-6],[-10,h-8],[30,h-4]]);
      for(const x of [-22,24]) {
        ellipse(ctx,'#422c25',x,h,4.5,4.7);
        ellipse(ctx,'#cca36c',x,h-1,3.3,3.1);
        ellipse(ctx,'#ffdf9a',x-1,h-2,1.7,1.6);
      }
    }
  });
  return {mount:center,grip:p.sheath>.56?add(center,turn([0,-170-(1-p.sheath)*42],angle)):center,angle};
}
module.exports={scarf,crown,fastening};
