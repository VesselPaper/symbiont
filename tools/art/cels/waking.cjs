'use strict';
// Opening cut, held to the same 323 baseline as the traveller. The fall is
// drawn supine and unarmed. There is no rotated standing cutout in this scene.
const {createCanvas,Path2D,shape,poly,texture,ellipse,gradient,stroke,add,turn,lerp,mix,clamp,withFrame}=require('./ink.cjs');
const {crown}=require('./details.cjs');
const {pose}=require('./pose.cjs');
const {draw}=require('./draw.cjs');
const {layout}=require('./silhouette.cjs');
const {mantle,drape,wing,lining}=require('./mantle.cjs');
const {scarf}=require('./details.cjs');
const tau=Math.PI*2;
const paper=[1032,904];
const origin=[534,504];
// head pitch, pelvis height, collar point, leading foot, off hand, cloth lift, gust
function supine(ctx,art,[pitch,hipY,cx,cy,fx,fy,hx,hy,loft,gust,eyes=0,mask=0]) {
  const collar=[cx,cy], hip=[cx+196*Math.cos((pitch+90)*Math.PI/180),hipY];
  const end=[fx,fy];
  const face=add(collar,turn([0,-91],pitch));
  const hand=[hx,hy];
  const tip=[cx-123+gust*33,cy-26-loft];
  const sail=new Path2D();
  // The worn wrap gathers around the shoulder before it becomes a mantle.
  if (pitch>=-47) {
    const p=pose([hip[0],hipY-196,pitch,pitch],[-53,0,63,0],[21,-23],[.27,.09,.5]);
    const m=mantle(layout(p));
    withFrame(ctx,collar,0,()=>{lining(ctx,m);wing(ctx,m)});
  }
  sail.moveTo(cx-11,cy+20);
  sail.bezierCurveTo(cx-4,cy-57,cx-98,cy-102-loft*.4,...tip);
  sail.lineTo(tip[0]+13,tip[1]+28);
  sail.lineTo(tip[0]+18,tip[1]+7);
  sail.lineTo(tip[0]+42,tip[1]+32);
  sail.lineTo(tip[0]+47,tip[1]+17);
  sail.lineTo(tip[0]+51,tip[1]-19);
  sail.lineTo(tip[0]+70,tip[1]+9);
  sail.lineTo(tip[0]+121,tip[1]-13);
  sail.quadraticCurveTo(cx+112,cy-113-loft*.6,hip[0]+84,hipY-32);
  sail.lineTo(hip[0]+37,hipY+19);
  sail.closePath();
  if(loft>45) {
    shape(ctx,gradient(ctx,cx,tip[1],cx,cy,"#9b795f","#423337","#32282b"),sail);
    texture(ctx,sail);
    ctx.save();ctx.clip(sail);
    for(let j=0;j<6;j++){
      const sx=tip[0]+j*42;
      poly(ctx,j%2?'#31212a64':'#efac6a47',[sx,tip[1]-37],[sx+22,tip[1]-48],[cx+j*24,cy-44]);
    }
    ctx.restore();
    poly(ctx,'#d0996377',tip,[cx-49+gust*27,tip[1]+36],[cx+10,cy]);
  }
  function limb(start,knee,toe,thick,col) {
    const [x,y]=start,[m,n]=knee,[u,v]=toe;
    const l=new Path2D();
    l.moveTo(x-6,y-thick);
    l.bezierCurveTo(x+41,y-thick-8,m-6,n-thick*.87,m+10,n-thick*.63);
    l.quadraticCurveTo(m+32,n-thick*.49,u+6,v-12);
    l.bezierCurveTo(u+19,v-7,u+17,v+12,u+1,v+12);
    l.quadraticCurveTo(m+10,n+thick*.54,x-5,y+thick*.9);
    l.closePath();shape(ctx,col,l);
  }
  const kneeH=mix(hipY,fy,.42)-Math.min(62,Math.max(0,hip[0]+117-fx)*.72);
  limb(hip,[hip[0]+47,kneeH-19],[fx-23,fy-24-gust*9],39,'#08080f');
  const far=pitch>=-47?[cx+94,cy+137]:[cx+73+gust*21,cy-64-loft*.3];
  limb(collar,[cx+40,cy-29],far,20,'#090910');
  const trunk=new Path2D();
  trunk.moveTo(cx-29,cy-53);
  trunk.bezierCurveTo(cx+6,cy-96,hip[0]+41,hipY-67,hip[0]+44,hipY-14);
  trunk.bezierCurveTo(hip[0]+41,hipY+65,cx+54,Math.min(cy+100,320),cx-13,Math.min(cy+79,321));
  shape(ctx,'#09090e',trunk);
  limb(hip,[hip[0]+49,kneeH],end,48,'#0e0e14');
  // Both eyes are ink until consent. The borrowed blue light opens in two beats.
  withFrame(ctx,face,pitch,()=>{
    const head='M -109 -18 Q -108 -103 -13 -108 Q 94 -115 109 -34 Q 125 78 47 90 Q -83 111 -101 57 Z';
    shape(ctx,gradient(ctx,-101,0,83,30,'#242932','#07090e','#030509'),head);
    stroke(ctx,'#84959f',2,[[-107,-17],[-99,-54],[-86,-75],[-68,-88]]);
    for(const x of [4,77]) {
      if(eyes>0){
        const flash=ctx.createRadialGradient(x,14,2,x,14,45);
        flash.addColorStop(0,'#39c9ffe0');flash.addColorStop(1,'#166cff00');
        ellipse(ctx,flash,x,14,36,37*eyes);
        ellipse(ctx,'#98ffff',x,14,x==4?10:8,19*eyes);
      } else stroke(ctx,'#20212a',3,[[x-10,13],[x,15],[x+10,13]]);
    }
  });
  if(mask>0) withFrame(ctx,collar,0,()=>{
    ctx.save();
    ctx.beginPath();
    ctx.arc(0,-44,mask*356,0,tau);
    ctx.clip();
    crown(ctx,art,{lean:pitch,nod:pitch,breath:0});
    ctx.restore();
  });
  // The sleeve passes below the edge of the fabric. Every seam is repainted
  // from the changing hem, including the pinned folds at ground impact.
  if(pitch>=-47){hx=cx+107;hy=cy+139;hand[0]=hx;hand[1]=hy;}
  limb([cx+53,cy+20],[(cx+hx)*.5+19,(cy+hy)*.5+16],hand,25,'#111016');
  if(pitch>=-47) {
    const p=pose([hip[0],hipY-196,pitch,pitch],[-53,0,63,0],[21,-23],[.23,.11,.22]);
    const m=mantle(layout(p));
    withFrame(ctx,collar,0,()=>{drape(ctx,m);scarf(ctx,art,m);});
    return {neck:collar,helmet:face,eye:add(face,turn([4,14],pitch)),pin:collar,mount:collar,grip:collar,charm:collar,hand};
  }
  const hemY=Math.min(319,hipY+73-loft*.16);
  const tailX=mix(hip[0]+121,cx-153,clamp((pitch+76)/82));
  const a=[cx-40,cy+15], b=[cx+85,cy-46], c=[tailX,hemY-22-gust*6];
  const robe=new Path2D();
  robe.moveTo(...a);
  robe.quadraticCurveTo(cx-6,cy-72,...b);
  robe.bezierCurveTo(cx+95,cy+14,c[0]-31,c[1]-78,...c);
  robe.lineTo(c[0]-37,c[1]-3);
  robe.lineTo(c[0]-29,hemY);
  robe.lineTo(c[0]-85,hemY-2);
  robe.lineTo(c[0]-83,hemY-17);
  robe.lineTo(c[0]-101,hemY-4);
  robe.quadraticCurveTo(cx+42,Math.min(321,hemY+5),...a);
  robe.closePath();
  shape(ctx,gradient(ctx,cx,cy-38,cx,hemY,'#604536','#876954','#3c2f30'),robe);
  ctx.save();ctx.clip(robe);
  for(let k=0;k<5;k++) {
    const z=lerp(a,b,k*.16);
    poly(ctx,k%2?'#c29b706a':'#291f2563',z,[c[0]-36*k,c[1]+35],[c[0]-36*k-24,c[1]+37]);
  }
  texture(ctx,robe);ctx.restore();
  withFrame(ctx,collar,pitch,()=>{
    const roll="M -87 -12 Q -46 10 82 -22 L 93 4 Q 70 54 -73 42 L -99 13 Z";
    shape(ctx,gradient(ctx,-70,-15,6,51,'#907056','#483638','#997961'),roll);
    texture(ctx,roll);
    stroke(ctx,"#d1a47f",3,[[-83,-6],[-44,2],[11,-1],[67,-15]]);
  });
  return {neck:collar,helmet:face,eye:add(face,turn([4,14],pitch)),pin:collar,mount:collar,grip:collar,charm:c,hand};
}
function prologue(lib,rows,art,bounds,toWorld){
  const n=12;
  const rest=[-87,254,-104,210,213,309,34,306,16,0];
  const sheets={
    well_fall:Array.from({length:n},(_,i)=>{
      const a=i*tau/n,s=Math.sin(a),c=Math.cos(a);
      return [-92+s*5,150+c*9,-106,131+s*14,207+c*11,115+31*s,12-s*23,207+17*c,236+36*c,s];
    }),
    well_impact:[
      [-90,204,-105,174,216,156,33,265,219,0],
      [-86,243,-108,209,220,246,48,307,143,.3],
      [-83,259,-106,214,224,309,50,309,86,.5],
      [-89,219,-101,187,213,255,46,298,61,.7],
      [-91,230,-102,186,207,263,44,293,44,.4],
      [-89,249,-102,203,213,292,35,307,29,.3],
      rest,rest],
    well_breath:[0,1,4,7,8,7,5,1,0,0,0,0].map(h=>[-87+h*.19,254-h*.27,-104,210-h,213,309,34-h,306-h*.38,16+h,h*.04]),
    well_wake:[
      [...rest,.16],[...rest,.6],[...rest,1],[...rest,.13],[...rest,.67],
      [-82,247,-100,197,197,307,22,306,27,.7,1],
      [-74,250,-92,168,185,307,1,307,44,.9,1],
      [-62,254,-79,128,169,308,-12,307,27,.8,1],
      [-47,247,-62,93,150,308,-32,307,13,.4,1],
      [-30,242,-44,74,118,308,-54,308,15,.2,1,.34],
      [-14,238,-16,59,93,308,-71,309,14,0,1,.69],
      [1,241,8,54,76,308,-77,308,15,0,1,.94],
      [12,247,34,57,62,309,-79,308,19,0,1,1],
      ...[[16,48],[14,44],[11,34],[7,21],[4,11],[1,4],[0,0]].map(([q,d])=>pose([0,d,q,q],[-31-d*.5,0,38+d*.5,0],[23,-19],[d*.006,.13*d/48,-.3]))]
  };
  for(const [name,poses] of Object.entries(sheets)){
    const ids=[];
    for(const p of poses) {
      const k=.375, full=createCanvas(...paper), ctx=full.getContext('2d');
      ctx.translate(...origin);
      const anchors=Array.isArray(p)?supine(ctx,art,p):draw(ctx,art,p,false);
      const surface=createCanvas(paper[0]*k,paper[1]*k), small=surface.getContext('2d');
      small.imageSmoothingQuality='high';
      small.drawImage(full,0,0,surface.width,surface.height);
      const [x,y,w,h]=bounds(small);
      const record={page:-1,rect:[0,0,w,h],offset:toWorld([x/k-origin[0],y/k-origin[1]]),units:1/(k*16.8)};
      for(const [id,pt] of Object.entries(anchors))record[id]=toWorld(pt);
      ids.push(lib.length);lib.push({surface,x,y,w,h,record});
    }
    rows[name]={unarmed:ids,equipped:ids};
  }
}
module.exports={prologue};
