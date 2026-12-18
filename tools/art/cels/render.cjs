'use strict';
// Build-time only. The live game draws one complete painted cel per pose.
// npm ci && npm run build
const fs=require('node:fs');
const path=require('node:path');
const {createCanvas}=require('./ink.cjs');
const {loadArt,baseDir,draw,point,size}=require('./draw.cjs');
const {crown}=require('./details.cjs');
const {FLOOR}=require('./silhouette.cjs');
const {stand}=require('./pose.cjs');
const {clips,ground,air,variations}=require('./strikes.cjs');
const {applyDrawn,DRAWN_CLIPS}=require('./drawn.cjs');

const target=path.join(baseDir,'client/assets/art/player/folio');
const pxPerWorld=16.8;
const pad=8; // transparent gutters keep each frame isolated in the mipmaps
const pageWidth=2048;
const pageHeight=2048;
const round=n=>Math.round(n*1000)/1000;
const toWorld=([x,y])=>[round(x/pxPerWorld),round(13+(y-FLOOR)/pxPerWorld)];
const write=(file,data)=>fs.writeFileSync(path.join(target,file),data);

function bounds(ctx) {
  const {width,height}=ctx.canvas;
  const data=ctx.getImageData(0,0,width,height).data;
  let l=width,r=-1,t=height,b=-1;
  for(let y=0,n=3;y<height;y++) for(let x=0;x<width;x++,n+=4) {
    if(data[n]>1) {
      if(x<l)l=x;
      if(x>r)r=x;
      if(y<t)t=y;
      if(y>b)b=y;
    }
  }
  if(l<2||t<2||r>=width-2||b>=height-2||r<l) throw Error('Empty or clipped frame '+[l,t,r,b]);
  return [l-1,t-1,r-l+3,b-t+3];
}

function drawSource(ctx,art,pose,armed) {
  ctx.clearRect(0,0,...size);
  ctx.save();
  ctx.translate(...point);
  const anchors=draw(ctx,art,pose,armed);
  ctx.restore();
  return anchors;
}

function paint(art,largeDir) {
  const full=createCanvas(...size);
  const ctx=full.getContext('2d');
  const library=[],rows={},cache=new Map();
  function sprite(pose,armed,high) {
    const key=JSON.stringify([pose,armed,high]);
    if(cache.has(key)) return cache.get(key);
    const anchors=drawSource(ctx,art,pose,armed);
    const k=high?.5:.25;
    const surface=createCanvas(size[0]*k,size[1]*k);
    const small=surface.getContext('2d');
    small.imageSmoothingQuality='high';
    small.drawImage(full,0,0,surface.width,surface.height);
    const [x,y,w,h]=bounds(small);
    const scale=1/(k*pxPerWorld);
    const record={
      page:-1,rect:[0,0,w,h],offset:toWorld([x/k-point[0],y/k-point[1]]),
      units:round(scale*100000)/100000,
    };
    for(const [name,pos] of Object.entries(anchors)) record[name]=toWorld(pos);
    const index=library.length;
    cache.set(key,index);
    library.push({surface,x,y,w,h,record});
    return index;
  }
  function sequence(name,poses,folder=name) {
    const attack=name.startsWith('attack_');
    const row={unarmed:[],equipped:[]};
    if(attack) row.phase=name==='attack_air'?air:ground;
    for(const [n,pose] of poses.entries()) {
      // Combat requires a collected sword. The opening has a close shot of
      // the unarmed plunge, so it keeps a separate double-resolution plate.
      const plain=attack?-1:sprite(pose,false,name==='jump_fall');
      const equipped=sprite(pose,true,false);
      row.unarmed.push(attack?equipped:plain);
      row.equipped.push(equipped);
      if(largeDir) {
        for(const armed of (attack?[true]:[false,true])) {
          const dir=path.join(largeDir,armed?'equipped':'unarmed',folder);
          fs.mkdirSync(dir,{recursive:true});
          drawSource(ctx,art,pose,armed);
          fs.writeFileSync(path.join(dir,String(n).padStart(2,'0')+'.png'),full.toBuffer('image/png'));
        }
      }
    }
    return row;
  }
  for(const [name,poses] of Object.entries(clips)) {
    if(DRAWN_CLIPS.includes(name)) { rows[name]={}; continue; }
    const clip=rows[name]=sequence(name,poses);
    const options=variations[name];
    if(!options) continue;
    clip.variants={};
    for(const [key,extra] of Object.entries(options)) {
      if(extra.length!==poses.length) throw Error('Duration mismatch in '+name);
      clip.variants[key]=sequence(name,extra,name+'_'+key);
    }
  }
  return {library,rows};
}

// Pack in descending height. Names keep their logical order in the catalog.
function pack(library) {
  const pages=[];
  const sorted=[...library].sort((a,b)=>b.h-a.h||b.w-a.w);
  for(const item of sorted) {
    const {w,h,record}=item;
    const [width,height]=[w,h].map(n=>Math.ceil((n+2*pad)/4)*4);
    let shelf;
    for(const page of pages) {
      shelf=page.shelves.find(s=>s.height>=height && s.x+width<=pageWidth);
      if(shelf) break;
      if(page.height+height<=pageHeight) {
        shelf={page:page.id,x:0,y:page.height,height};
        page.shelves.push(shelf);
        page.height+=height;
        break;
      }
    }
    if(!shelf) {
      shelf={page:pages.length,x:0,y:0,height};
      pages.push({id:pages.length,shelves:[shelf],height});
    }
    record.page=shelf.page;
    record.rect=[shelf.x+pad,shelf.y+pad,w,h];
    shelf.x+=width;
  }
  for(const page of pages) {
    const atlas=createCanvas(pageWidth,page.height);
    const ctx=atlas.getContext('2d');
    for(const {surface,x,y,w,h,record} of library) {
      if(record.page!==page.id) continue;
      ctx.drawImage(surface,x,y,w,h,...record.rect);
    }
    page.name='traveller_'+page.id+'.png';
    write(page.name,atlas.toBuffer('image/png'));
    console.log(page.name,pageWidth,page.height);
  }
  return pages;
}
function catalog(frames,rows,pages) {
  // A native Resource keeps texture dependencies available to desktop and web
  // exports. No directory enumeration or path guessing at runtime.
  const lines=['[gd_resource type="Resource" format=3]',''];
  for(const page of pages) {
    lines.push('[ext_resource type="Texture2D" path="res://assets/art/player/folio/'+page.name+'" id="p'+page.id+'"]');
  }
  lines.push('','[resource]',
    'metadata/pages = ['+pages.map(p=>'ExtResource("p'+p.id+'")').join(', ')+']',
    'metadata/clips = {');
  const entries=Object.entries(rows);
  entries.forEach(([name,clip],i)=>lines.push(JSON.stringify(name)+': '+JSON.stringify(clip)+(i+1===entries.length?'':',')));
  lines.push('}','metadata/frames = [');
  frames.forEach(({record},i)=>lines.push(JSON.stringify(record)+(i+1===frames.length?'':',')));
  lines.push(']','');
  write('catalog.tres',lines.join('\n'));
}

function emptyHelmet(art) {
  const helmet=createCanvas(292,360);
  const ctx=helmet.getContext('2d');
  ctx.translate(146,355);
  crown(ctx,art,stand,true);
  bounds(ctx);
  write('hollow_helm.png',helmet.toBuffer('image/png'));
}
async function main() {
  const art=await loadArt();
  if(art.width!==1774||art.height!==887) throw Error('Use the original 1774 × 887 model sheet.');
  fs.mkdirSync(target,{recursive:true});
  const {library,rows}=paint(art,process.argv[2]);
  await applyDrawn(library,rows);
  const pages=pack(library);
  emptyHelmet(art);
  catalog(library,rows,pages);
  const count=Object.values(rows).flatMap(c=>[c,...Object.values(c.variants||{})]).reduce((n,c)=>n+c.equipped.length,0);
  console.log(Object.keys(rows).length,'clips,',count,'poses,',library.length,'unique cels.');
}
if(require.main===module) main().catch(e=>{console.error(e);process.exitCode=1;});
module.exports={target,drawSource,pxPerWorld,toWorld,pad};
