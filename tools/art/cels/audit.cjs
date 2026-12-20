'use strict';
// Render packed frames, respecting game pivots, for timing and silhouette review.
const {createCanvas,loadImage}=require('@napi-rs/canvas');
const {target}=require('./render.cjs');
const fs=require('node:fs'),path=require('node:path');
const book=fs.readFileSync(path.join(target,'catalog.tres'),'utf8');
const frames=JSON.parse(book.split('metadata/frames = ')[1]);
const rows=JSON.parse(book.split('metadata/clips = ')[1].split('metadata/frames')[0]);
const pages=[...book.matchAll(/\/folio\/(traveller_\d+\.png)"/g)].map(hit=>hit[1]);
const names=['well_fall','well_impact','well_breath','well_wake','idle','walk','run','jump_rise','jump_apex','jump_fall','jump_land','attack_side','attack_rise','attack_thrust','attack_down','attack_air','hurt','collapse'];
(async()=>{
  const images=await Promise.all(pages.map(name=>loadImage(path.join(target,name))));
  let w=218,h=182,cols=6, k=3.85;
  for(const [start,end] of [[0,6],[6,12],[12,18]]){
    const c=createCanvas(w*cols,h*(end-start)),ctx=c.getContext('2d');
    for(let m=start;m<end;m++){
      const key=names[m], ids=rows[key][process.argv[3]||'equipped'];
      for(let n=0;n<cols;n++){
        const f=frames[ids[Math.round(n*(ids.length-1)/(cols-1))]];
        const dx=n*w,dy=(m-start)*h;
        ctx.fillStyle=(n+m)%2?'#425462':'#344755';ctx.fillRect(dx,dy,w,h);
        ctx.fillStyle='#98a5a855';ctx.fillRect(dx+8,dy+h-12,w-16,1);
        const [x,y]=f.offset;
        ctx.drawImage(images[f.page],...f.rect,dx+w*.52+x*k,dy+h-12+(y-13)*k,f.rect[2]*f.units*k,f.rect[3]*f.units*k);
      }
    }
    fs.writeFileSync(path.join(process.argv[2],'hero'+start+'.png'),c.toBuffer('image/png'));
  }
})();
