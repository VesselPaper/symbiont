'use strict';
// Source space is the size of the standing model sheet. The cowl is at (0,0).
const { createCanvas, Path2D } = require('@napi-rs/canvas');
const rad = deg => deg * Math.PI / 180;
const mix = (a,b,u) => a + (b-a)*u;
const clamp = (v,a=0,b=1) => Math.min(b, Math.max(a,v));
const turn = ([x,y],deg) => {
  const c = Math.cos(rad(deg)), s = Math.sin(rad(deg));
  return [x*c-y*s,x*s+y*c];
};
const add = ([a,b],[x,y]) => [a+x,b+y];
const sub = ([a,b],[x,y]) => [a-x,b-y];
const lerp = ([a,b],[x,y],t) => [mix(a,x,t),mix(b,y,t)];
const polar = (a,r) => [Math.sin(rad(a))*r,Math.cos(rad(a))*r];

function shape(ctx, color, path) {
  ctx.fillStyle = color;
  ctx.fill(typeof path==='string' ? new Path2D(path) : path);
}
function poly(ctx,color,...points) {
  const p=new Path2D();
  p.moveTo(...points[0]);
  for(const q of points.slice(1)) p.lineTo(...q);
  p.closePath();
  shape(ctx,color,p);
}
function ellipse(ctx,c,x,y,a,b,angle=0) {
  ctx.beginPath();
  ctx.ellipse(x,y,a,b,rad(angle),0,Math.PI*2);
  ctx.fillStyle=c;
  ctx.fill();
}
function gradient(ctx,x,y,u,v,...colors) {
  const g=ctx.createLinearGradient(x,y,u,v);
  colors.forEach((c,i)=>g.addColorStop(i/(colors.length-1),c));
  return g;
}
function stroke(ctx,c,width,pts) {
  ctx.beginPath();
  ctx.moveTo(...pts[0]);
  for(const q of pts.slice(1)) ctx.lineTo(...q);
  ctx.lineWidth=width;
  ctx.strokeStyle=c;
  ctx.stroke();
}
function withFrame(ctx,offset,deg,draw) {
  ctx.save();
  ctx.translate(...offset);
  ctx.rotate(rad(deg));
  draw();
  ctx.restore();
}
function seed(v) {
  let x = v|0;
  return () => {
    x ^= x << 13;
    x ^= x >>> 17;
    x ^= x << 5;
    return (x>>>0)/4294967296;
  };
}

// Multi-scale spots, paper tooth, and warm dry brush. The pattern is deterministic
// in the local plane of a drawing, so holding a cel never causes grain flicker.
function paper(width,height) {
  const rand=seed(0x502fb);
  const canvas=createCanvas(width,height);
  const ctx=canvas.getContext('2d');
  const data=ctx.createImageData(width,height);
  const px=data.data;
  const field=Float32Array.from({length:65536},()=>rand()-.5);
  function noise(x,y) {
    const i=Math.floor(x),j=Math.floor(y);
    const a=x-i, b=y-j;
    const k=(j*256+i)&65535;
    return mix(mix(field[k],field[(k+1)&65535],a),
      mix(field[(k+256)&65535],field[(k+257)&65535],a),b);
  }
  for(let y=0,n=0;y<height;y++) for(let x=0;x<width;x++,n+=4) {
    const f=x+.43*y, g=y-.29*x;
    const z=noise(f/46,g/23)*.049+noise(f/13,g/8)*.092+noise(g/6,f/4)*.105+
      noise(g/1.8,f/1.4)*.102+noise(f/17,g/2)*.033+(rand()-.49)*.066;
    const light=z>0;
    px[n]=light?239:31;
    px[n+1]=light?216:20;
    px[n+2]=light?198:32;
    px[n+3]=Math.abs(z)*(light?360:460);
  }
  ctx.putImageData(data,0,0);
  for(let n=0;n<3100;n++) {
    const x=rand()*width, y=rand()*height;
    const length=1+rand()**6*13;
    poly(ctx,rand()<.48?'#fde4be21':'#2b202621',[x,y],[x+length,y-length*.63],
      [x+rand()*4,y+1+rand()*2]);
  }
  return canvas;
}
const stock=paper(1056,880);
function texture(ctx,clip,alpha=1) {
  ctx.save();
  ctx.clip(typeof clip==='string'?new Path2D(clip):clip);
  ctx.globalAlpha=alpha;
  ctx.drawImage(stock,-570,-470);
  ctx.restore();
}
module.exports={createCanvas,Path2D,rad,mix,clamp,turn,add,sub,lerp,polar,shape,
  poly,ellipse,gradient,stroke,withFrame,seed,texture};
