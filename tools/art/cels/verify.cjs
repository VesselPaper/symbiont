'use strict';
// Verify the game-facing atlas itself, rather than the input paintings.
const {target,pad}=require('./render.cjs');
const {loadImage,createCanvas}=require('@napi-rs/canvas');
const path=require('node:path'),fs=require('node:fs'),assert=require('node:assert/strict');
const book=fs.readFileSync(path.join(target,'catalog.tres'),'utf8');
const frames=JSON.parse(book.split('metadata/frames = ')[1]);
const clips=JSON.parse(book.split('metadata/clips = ')[1].split('metadata/frames')[0]);
const pages=[...book.matchAll(/\/folio\/(traveller_\d+\.png)"/g)].map(hit=>hit[1]);
(async()=>{
  const surfaces=[];
  for(const file of pages){
    const image=await loadImage(path.join(target,file));
    const c=createCanvas(image.width,image.height).getContext('2d');
    c.drawImage(image,0,0);surfaces.push(c);
  }
  const used=new Set();
  const ink=new Set();
  for(const [name,row] of Object.entries(clips)) {
    for(const part of [row,...Object.values(row.variants||{})]){
      const seq=part.equipped, times=part.beats||part.phase;
      assert(seq.length && seq.length===part.unarmed.length,name);
      if(times)assert(times[0]===0&&times.length===seq.length&&times.every((t,i)=>!i||t>times[i-1]),name);
      for(let i=0;i<seq.length;i++){
        const id=seq[i],alt=part.unarmed[i],a=frames[id],b=frames[alt];
        assert(a && b,name);
        used.add(id);used.add(alt);ink.add(a.ink);ink.add(b.ink);
        for(const mark of ['eye','neck','mount','hand','charm']){
          if(a.ink===b.ink)assert.deepEqual(a[mark],b[mark],name);
          assert(a[mark].every(Number.isFinite),a.ink);
        }
        if(part.phase)assert.equal(id,alt);
        if(i>0)assert.notEqual(id,seq[i-1],name+' uses consecutive duplicate exposures');
      }
      if(part===row&&part.phase) {
        const home=['attack_air','attack_glide','attack_high'].includes(name)?clips.jump_fall:clips.idle;
        assert.equal(seq[0],home.equipped[0]);assert.equal(seq.at(-1),seq[0]);
      }
    }
  }
  assert.equal(used.size,frames.length);
  assert(ink.size>=110);
  for(const [index,f] of frames.entries()){
    const ctx=surfaces[f.page], [x,y,w,h]=f.rect;
    assert(x>=pad&&y>=pad&&x+w+pad<=ctx.canvas.width&&y+h+pad<=ctx.canvas.height,f.ink);
    const pixels=ctx.getImageData(x-2,y-2,w+4,h+4).data;
    let count=0,edge=0,bottom=0;
    for(let i=3;i<pixels.length;i+=4){
      const u=(i>>2)%(w+4)-2,v=Math.floor((i>>2)/(w+4))-2;
      if(u<1||v<1||u>=w-1||v>=h-1)edge+=pixels[i];
      if(pixels[i]>=128){count++;bottom=v+1;}
    }
    assert(edge===0&&count>1300,f.ink+' gutter');
    const foot=f.offset[1]+bottom*f.units;
    assert(foot<=13.02&&foot>9.9,f.ink+' foot placement '+foot);
    for(const prev of frames.slice(0,index).filter(a=>a.page===f.page)){
      const [px,py,pw,ph]=prev.rect;
      assert(x+w+pad<=px||px+pw+pad<=x||y+h+pad<=py||py+ph+pad<=y,'overlap '+f.ink);
    }
  }
  console.log('PASS',ink.size,'distinct paintings',used.size,'cells',Object.keys(clips).length,'sequences');
})().catch(e=>{console.error(e);process.exitCode=1;});
