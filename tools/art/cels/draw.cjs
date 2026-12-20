'use strict';
const {createCanvas,add,withFrame,ellipse}=require('./ink.cjs');
const {layout,arm,shadow,FLOOR}=require('./silhouette.cjs');
const {mantle,lining,wing,drape}=require('./mantle.cjs');
const {fastening,crown,scarf}=require('./details.cjs');
const {loadImage}=require('@napi-rs/canvas');
const path=require('node:path');
const point=[544,432];
const size=[1024,832];
const baseDir=path.resolve(__dirname,'../../..');
function loadArt() {
  return loadImage(path.join(baseDir,'art/cels/traveller.png'));
}
function draw(ctx,art,pose,armed=true,naked=false) {
  const p=layout(pose);
  const m=mantle(p);
  let mark={};
  if(!naked) withFrame(ctx,p.neck,0,()=>{
    lining(ctx,m);
    ellipse(ctx,'#141217',0,18,70,43);
  });
  shadow(ctx,p);
  if(naked) {
    arm(ctx,p);
    return p;
  }
  withFrame(ctx,p.neck,0,()=>wing(ctx,m));
  arm(ctx,p);
  // The front lip covers the upper arm and rolls back as the arm lifts.
  withFrame(ctx,p.neck,0,()=>{
    const cover=Math.min(1,1.12-p.open*.66-p.wind*1.28-Math.max(0,p.arm-17)/42);
    if(cover>0) {
      ctx.save();
      ctx.beginPath();
      ctx.moveTo(...m.far(0,0));
      for(let j=0;j<=16;j++) ctx.lineTo(...m.far(j/16,cover*(1-.22*Math.sin(Math.PI*j/16))));
      ctx.lineTo(...m.far(1,0));
      ctx.closePath();
      ctx.clip();
      wing(ctx,m);
      ctx.restore();
    }
  });
  withFrame(ctx,p.neck,0,()=>{
    drape(ctx,m);
    const f=fastening(ctx,m,p,armed);
    if(p.bare) {
      ellipse(ctx,"#0b0c13",4,-78,99,93);
      ellipse(ctx,"#253542",58,-77,8,Math.max(1,12-p.drop*.12));
    }
    const head=p.bare ? {helmet:[0,-168],eye:[0,0]}:crown(ctx,art,p);
    scarf(ctx,art,m);
    for(const [name,local] of Object.entries({eye:head.eye,helmet:head.helmet,
      mount:f.mount,grip:f.grip,pin:m.pin,charm:m.near(0,.76)})) mark[name]=add(p.neck,local);
  });
  return {...mark,hand:p.hand.end,neck:p.neck};
}
function sheet(art,cels,columns,w,h,k,options={}) {
  const canvas=createCanvas(w*columns,h*Math.ceil(cels.length/columns));
  const ctx=canvas.getContext('2d');
  cels.forEach((cel,i)=>{
    ctx.save();
    ctx.translate(w*(i%columns),h*Math.floor(i/columns));
    ctx.fillStyle=options.bg||(i%2?'#536170':'#465769');
    ctx.fillRect(0,0,w,h);
    ctx.beginPath();
    ctx.rect(0,0,w,h);
    ctx.clip();
    ctx.translate(w*.538,h*.5);
    ctx.scale(k,k);
    ctx.fillStyle='#c1c7c957';
    ctx.fillRect(-w*.43/k,FLOOR,w*.78/k,1/k);
    draw(ctx,art,cel,options.armed??true,!!options.naked);
    ctx.restore();
  });
  return canvas.toBuffer('image/png');
}
module.exports={loadArt,baseDir,draw,sheet,point,size};
