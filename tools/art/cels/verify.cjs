'use strict';
// The game consumes the packed atlas. Check the actual PNGs and their offsets
// rather than just counting the pose entries in the source.
const fs=require('node:fs');
const path=require('node:path');
const assert=require('node:assert/strict');
const {loadImage}=require('@napi-rs/canvas');
const {createCanvas,lerp,add}=require('./ink.cjs');
const {draw,point,size}=require('./draw.cjs');
const {clips,variations}=require('./strikes.cjs');
const {DRAWN_CLIPS}=require('./drawn.cjs');
const {FLOOR,layout,FLIPPER}=require('./silhouette.cjs');
const {mantle}=require('./mantle.cjs');
const {target,pad,toWorld}=require('./render.cjs');
const book=fs.readFileSync(path.join(target,'catalog.tres'),'utf8');
const frames=JSON.parse(book.split('metadata/frames = ')[1]);
const rows=JSON.parse(book.split('metadata/clips = ')[1].split('metadata/frames')[0]);
const pages=[...book.matchAll(/\/folio\/(traveller_\d+\.png)"/g)].map(hit=>hit[1]);
const distance=(a,b)=>Math.hypot(a[0]-b[0],a[1]-b[1]);
const close=(actual,expected,label)=>assert(distance(actual,expected)<.002,label);
const seen=new Set();
let samples=0;
let maxError=0;
function silhouette() {
  const ctx=createCanvas(...size).getContext('2d');
  ctx.translate(...point);
  draw(ctx,null,clips.idle[0],false,true);
  function spans(y) {
    const row=ctx.getImageData(0,point[1]+y,size[0],1).data;
    const runs=[];
    let start=-1;
    for(let x=0;x<size[0];x++) {
      const i=4*x;
      if(row[i+3]>=128) {
        assert(Math.max(row[i],row[i+1],row[i+2])<42,'body must remain dark');
        if(start<0) start=x;
      } else if(start>=0) {
        runs.push(x-start);
        start=-1;
      }
    }
    return runs;
  }
  const tips=spans(FLOOR-4), legs=spans(FLOOR-20), arms=spans(125);
  assert.deepEqual([arms.length,spans(200).length,legs.length,tips.length],[3,1,2,2]);
  assert(arms[0]<35 && arms[2]<35,'no hand plate');
  for(let i=0;i<2;i++) assert(tips[i]>15 && tips[i]<legs[i] && legs[i]<39,'round leg tip');
  assert.equal(spans(FLOOR+1).length,0);
}
async function readPage(file) {
  const pic=await loadImage(path.join(target,file));
  const {width:w,height:h}=pic;
  assert(w<=2048 && h<=2048);
  const ctx=createCanvas(w,h).getContext('2d');
  ctx.drawImage(pic,0,0);
  const data=ctx.getImageData(0,0,w,h).data;
  return {w,h,alpha:(x,y)=>data[4*(y*w+x)+3]};
}
function checkPage(images) {
  frames.forEach(({page,rect,units,offset},i)=>{
    const [x,y,w,h]=rect;
    const image=images[page];
    assert(x>=pad && y>=pad && x+w+pad<=image.w && y+h+pad<=image.h);
    assert(w>8 && h>8 && units>0 && units<.25 && offset.every(Number.isFinite));
    for(let k=0;k<i;k++) {
      if(frames[k].page!==page) continue;
      const [a,b,c,d]=frames[k].rect;
      assert(x>=a+c+2*pad || a>=x+w+2*pad || y>=b+d+2*pad || b>=y+h+2*pad,'gutter '+i);
    }
    for(let u=x;u<x+w;u++)
      assert(image.alpha(u,y)<=1 && image.alpha(u,y+h-1)<=1,'vertical crop '+i);
    for(let v=y;v<y+h;v++)
      assert(image.alpha(x,v)<=1 && image.alpha(x+w-1,v)<=1,'horizontal crop '+i);
  });
}
function bottom(frame,image) {
  const [x,y,w,h]=frame.rect;
  for(let v=h-1;v>=0;v--) for(let u=0;u<w;u++) {
    if(image.alpha(x+u,y+v)>=128) return frame.offset[1]+(v+1)*frame.units;
  }
  throw Error('empty drawing');
}
function sequence(images,key,poses,row) {
  assert.equal(row.equipped.length,poses.length);
  assert.equal(row.unarmed.length,poses.length);
  if(key.startsWith('attack_')) {
    assert.equal(row.phase.length,poses.length);
    assert(row.phase.every((v,i)=>!i || v>row.phase[i-1]));
  }
  poses.forEach((pose,i)=>{
    samples++;
    const p=layout(pose), m=mantle(p);
    const mount=toWorld(add(p.neck,lerp(m.near(.093,.225),m.near(.238,.39),.36)));
    for(const limb of [p.hand,p.rear])
      assert(Math.abs(distance(limb.root,limb.end)-FLIPPER)<.001,'arm changes length');
    for(const id of [row.unarmed[i],row.equipped[i]]) {
      const f=frames[id];
      assert(f,'missing '+key+' #'+i);
      seen.add(id);
      close(f.mount,mount,'cloak mount '+id);
      close(f.neck,toWorld(p.neck),'neck '+id);
      close(f.hand,toWorld(p.hand.end),'rounded arm '+id);
      close(f.charm,toWorld(add(p.neck,m.near(0,.76))),'trailing seam '+id);
      const z=bottom(f,images[f.page]);
      if(['idle','walk','run','jump_land','attack_down','attack_side','attack_rise','attack_thrust','hurt','rest','collapse'].includes(key)) {
        maxError=Math.max(maxError,Math.abs(z-13));
        assert(Math.abs(z-13)<.20,'ground '+key+' ['+i+'] at '+z);
      }
    }
  });
}
function drawn(key,row) {
  assert(row&&row.equipped&&row.unarmed);
  assert(row.equipped.length>0);
  assert.equal(row.unarmed.length,row.equipped.length);
  if(key.startsWith('attack_')) {
    assert.equal(row.phase.length,row.equipped.length);
    assert.equal(row.phase[0],0);
    assert(row.phase.every((v,i)=>!i||v>row.phase[i-1]));
  }
  for(const ids of [row.equipped,...Object.values(row.variants||{}).map(v=>v.equipped)]) {
    for(const id of ids) {
      const f=frames[id];
      assert(f,'missing drawn frame '+id);
      seen.add(id);
      assert(f.units>0&&f.units<.25);
      for(const name of ['eye','helmet','neck','charm','mount','grip','pin','hand'])
        assert(Array.isArray(f[name])&&f[name].every(Number.isFinite),'marker '+name+' '+id);
    }
  }
}
(async()=>{
  silhouette();
  const images=await Promise.all(pages.map(readPage));
  checkPage(images);
  assert.deepEqual(Object.keys(rows),Object.keys(clips));
  for(const [key,poses] of Object.entries(clips)) {
    if(DRAWN_CLIPS.includes(key)) {
      drawn(key,rows[key]);
      for(const [name,value] of Object.entries(rows[key].variants||{}))
        assert.equal(value.equipped.length,rows[key].equipped.length,'variant length '+key+' '+name);
      continue;
    }
    sequence(images,key,poses,rows[key]);
    for(const [name,extra] of Object.entries(variations[key]||{}))
      sequence(images,key,extra,rows[key].variants[name]);
  }
  assert.equal(seen.size,frames.length);
  console.log('PASS',Object.keys(rows).length,'states,',samples,'procedural poses,',seen.size,'unique cels,',images.length,'sheets');
  console.log('Max. ground deviation:',maxError.toFixed(3),'world units');
})().catch(err=>{console.error(err);process.exitCode=1;});
