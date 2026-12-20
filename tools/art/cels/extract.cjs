'use strict';
// Source art is a set of independent complete paintings. Extract connected
// silhouettes, including antialiasing, without a fixed cell grid or a rig.
const fs = require('node:fs'), path = require('node:path');
const {loadImage, createCanvas} = require('@napi-rs/canvas');
const source = path.resolve(__dirname,'../../../art/player/painted');
function islands(data,w,h,cut=72) {
  const label=new Int32Array(w*h),queue=new Int32Array(w*h);
  const parts=[];
  for(let j=0;j<w*h;j++) {
    if(label[j] || data[j*4+3]<cut) continue;
    let count=1,x0=w,y0=h,x1=0,y1=0;
    const id=parts.length+1;
    queue[0]=j;label[j]=id;
    for(let k=0;k<count;k++) {
      let i=queue[k], x=i%w, y=(i/w)|0;
      x0=Math.min(x0,x);x1=Math.max(x1,x);y0=Math.min(y0,y);y1=Math.max(y1,y);
      for(let t=Math.max(0,y-1);t<=Math.min(y+1,h-1);t++)
        for(let u=Math.max(0,x-1);u<=Math.min(x+1,w-1);u++){
          const n=t*w+u;
          if(!label[n] && data[4*n+3]>=cut){label[n]=id;queue[count++]=n;}
        }
    }
    parts.push({id,x:x0,y:y0,w:x1-x0+1,h:y1-y0+1,count,cx:(x0+x1)/2,cy:(y0+y1)/2});
  }
  return {parts,label};
}
function eyeCenter(pic) {
  const w=pic.width,h=pic.height;
  const data=pic.getContext('2d').getImageData(0,0,w,h).data;
  let a=0,dx=0,dy=0;
  for(let i=0;i<w*h;i++){
    const k=4*i;
    if(data[k+3]<175 || data[k+1]<164 || data[k+2]<196 || data[k+2]-data[k]<25)continue;
    const u=Math.pow((data[k+1]-155)/100,2);
    a+=u;dx+=u*(i%w);dy+=u*Math.floor(i/w);
  }
  return a>4?[Math.round(dx/a),Math.round(dy/a)]:null;
}
async function extract(name,ncols,cut=72){
  const image=await loadImage(path.join(source,name+'.png'));
  const {width:w,height:h}=image;
  const ctx=createCanvas(w,h).getContext('2d');
  ctx.drawImage(image,0,0);
  const data=ctx.getImageData(0,0,w,h).data;
  const {parts,label}=islands(data,w,h,cut);
  const figures=parts.filter(p=>p.count>2300).sort((a,b)=>a.cy-b.cy);
  const ordered=[];
  for(let r=0;r<figures.length;r+=ncols)
    ordered.push(...figures.slice(r,r+ncols).sort((a,b)=>a.cx-b.cx));
  const spread=4;
  for(const p of ordered) {
    p.x-=spread;p.y-=spread;p.w+=spread*2;p.h+=spread*2;
    const canvas=createCanvas(p.w,p.h),q=canvas.getContext('2d');
    const pixels=q.createImageData(p.w,p.h),out=pixels.data;
    const mask=new Uint8Array(p.w*p.h);
    for(let j=0;j<mask.length;j++) {
      const x=j%p.w+p.x,y=((j/p.w)|0)+p.y;
      if(label[x+y*w]===p.id) mask[j]=1;
    }
    for(let n=1;n<spread-1;n++)for(let j=p.w;j<mask.length-p.w;j++) {
      if(mask[j])continue;
      const x=j%p.w+p.x,y=((j/p.w)|0)+p.y;
      if(data[4*(y*w+x)+3]<11)continue;
      if([1,-1,p.w,-p.w].some(d=>mask[j+d]===n))mask[j]=n+1;
    }
    for(let j=0;j<mask.length;j++) if(mask[j]) {
      const k=4*((j%p.w+p.x)+(((j/p.w)|0)+p.y)*w);
      for(let c=0;c<4;c++)out[4*j+c]=data[k+c];
    }
    q.putImageData(pixels,0,0);
    p.canvas=canvas;p.eye=eyeCenter(canvas);
  }
  return ordered;
}
module.exports={islands,extract,source,eyeCenter};
if(require.main===module)(async()=>{
 for(const arg of process.argv.slice(2)){
   const [name,n,cut]=arg.split(':');
   const rows=await extract(name,+n||4,+cut||72);
   console.log(name,rows.length);
   rows.forEach((p,i)=>console.log(i+1,p.x,p.y,p.w,p.h,'eye',p.eye||'-'));
 }
})()
