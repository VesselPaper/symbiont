'use strict';
// Build with npm ci && npm run build. Each index names one complete painting.
// There are no bones, runtime joints, separate heads, cloth or transformed limbs.
const fs=require('node:fs');
const path=require('node:path');
const {createCanvas}=require('@napi-rs/canvas');
const {extract}=require('./extract.cjs');
const target=path.resolve(__dirname,'../../../client/assets/art/player/folio');
const pad=8, pageWidth=2048, pageHeight=1080;
const density=6.3;
const round=n=>Math.round(n*1000)/1000;
const write=(file,data)=>fs.writeFileSync(path.join(target,file),data);
const plates={W:['wind',4,16],D:['mood',4,16],M:['motion',4,16],S:['strikes',5,15],P:['plunge',4,16],A:['awakening',4,16],O:['offering',4,16],L:['loft',4,16],C:['crown',4,8]};
// Uniform scan-to-paper registration. X is the eye's forward travel relative
// to the pelvis, in game units. It is NOT the pivot. Feet own Y on the ground.
const scale={
  C:Array(8).fill(.638),
  L:[.85,.84,.84,.84,.84,.84,.84,.85,.84,.84,.84,.84,.84,.84,.84,.84],
  W:Array(16).fill(.82),
  O:[.94,.92,.82,.82,.82,.82,.82,.82,.82,.82,.82,.82,.81,.81,.81,.81],
  D:[.82,.82,.82,.82,.81,.81,.82,.82,.83,.83,.83,.83,.83,.83,.83,.83],
  M:[.81,.81,.81,.81,.82,.82,.82,.82,.865,.86,.86,.86,.86,.86,.86,.865],
  S:[.778,.778,.778,.778,.778,.79,.79,.79,.79,.79,.78,.78,.78,.78,.78],
  P:[.79,.79,.79,.79,.82,.82,.82,.82,.82,.82,.82,.82,.82,.82,.82,.82],
  A:[.97,.97,.97,.97,.97,.97,.97,.97,.97,.97,.97,.97,.97,.97,.97,.97],
};
const reach={
 C:[5.83,5.55,5.73,6.37,5.28,4.05,4.35,5.11],
 L:[5.1,6.1,6.6,5.4,3.5,2.8,3.25,4.51,4.2,6.3,8.1,5.9,-2.8,-5.8,-10.45,-11.55],
 W:[4.55,4.65,4.74,4.8,4.73,4.7,4.6,4.54,6,8.2,9.1,6.44,4.12,4.5,4.86,4.16],
 O:[7,-1.6,3.2,4.1,4.4,4.6,6,6.8,5.8,1,-1.4,4.1,-1,-5.1,-6,-13],
 D:[3.95,4.02,4.17,4.23,4.1,4.2,4.4,4.2,4.2,4.3,4.4,4.25,-.5,-2.55,1.6,3.8],
 M:[5.4,5.55,5.88,5.74,5.47,5.59,5.92,5.81,4.1,5.5,5,4.4,4.38,4.65,5.65,4.3],
 S:[2.5,1.5,7.8,6.85,4.7,4.6,6.0,6.4,5.6,4.7,2,3.25,9.1,8,5],
 P:[1.2,5.8,7.5,4.6,4.8,6,2.5,1.6,4.1,4.7,4.85,5.5,6,8,8.3,5.8],
 A:[-11,-11,-11,-11,-11,-11,-11,-11,-11,-11,-10,-9.4,-7,-2.3,4.35,4]
};
// The item sits on the OUTSIDE of the cloak. This trim polygon excludes
// the protruding hilt from the inventory-empty crop of the SAME drawing.
const trims={
 D:[[63,143],[83,143],[99,142],[116,140],[122,142],[120,142],[123,141],[122,140],[123,141],[122,141],[113,141],[125,142],[61,126],[62,129],[67,140],[111,142]],
 M:[[132,151],[133,150],[143,143],[135,137],[140,141],[144,148],[139,142],[142,136],[90,143],[130,133],[108,128],[103,120],[115,123],[117,125],[118,135],[104,142]]
};
const palms={
 C:[[260,287],[141,251],[295,262],[304,182],[306,118],[305,112],[319,163],[259,279]],
 L:[[115,143],[172,194],[207,117],[198,98],[166,78],[116,67],[209,104],[159,158],[170,151],[242,147],[262,144],[206,176],[193,93],[196,104],[131,103],[130,92]],
 S:[[211,226],[236,211],[286,195],[230,183],[204,223],[209,241],[229,231],[263,139],[271,111],[210,207],[207,224],[258,191],[336,182],[312,182],[202,221]],
 P:[[192,96],[235,222],[186,222],[203,221],[215,126],[229,150],[107,293],[92,308],[241,150],[239,159],[203,192],[205,224],[216,181],[278,150],[275,174],[216,196]]
};
const contact={C4:[223,184],C5:[262,155],C6:[243,139],C7:[263,186],L4:[135,119],L5:[128,106],L6:[157,97],L10:[177,154],L11:[178,153],S3:[219,189],S8:[195,141],S13:[266,181],P3:[170,165],P7:[110,245],P8:[90,268]};
// Small hang just before a transfer of weight. Fall height belongs to physics.
const lifts={L1:1.52,L2:1.75,L3:2.19,L4:1.64,L5:1.07,L6:1.75,L7:1.32,L8:1.8,L9:1.49,L10:1.91,L11:2.26,L12:1.57,W1:2.4,W2:1.54,W3:1.02,W4:.74,W5:.62,W6:.72,W7:1,W8:1.18,W10:1.85,W11:2.32,M4:1.8,M8:1.75,M11:.55,M12:.77,M13:2.55,M14:.55,P5:1.6,P6:1.8,P7:1.4,P8:1.3,P9:2.3,P10:1.5,P11:.64,P14:1.5,O11:2.3};
function lastInk(context,w,h){
 const rgba=context.getImageData(0,0,w,h).data;
 for(let i=w*h-1;i>=0;i--) if(rgba[4*i+3]>=128)return Math.floor(i/w)+1;
 throw Error('Empty cel');
}
function crop(p,id,plain) {
 const code=id[0], n=+id.slice(1)-1;
 const factor=scale[code][n];
 const k=density/factor,w=Math.ceil(p.w*factor)+4,h=Math.ceil(p.h*factor)+4;
 const surface=createCanvas(w,h),c=surface.getContext('2d');
 c.save(); c.translate(2,2);c.scale(factor,factor);
 if(plain && trims[code]){
   const [x,y]=trims[code][n];
   c.beginPath();c.rect(0,0,p.w,p.h);
   c.moveTo(x-65,y-51);c.lineTo(x-14,y-51);c.lineTo(x-10,y-14);c.lineTo(x+1,y-4);
   c.lineTo(x-17,y+11);c.lineTo(x-52,y-15);c.closePath();c.clip('evenodd');
 }
 c.imageSmoothingQuality='high';
 c.drawImage(p.canvas,0,0);c.restore();
 const bottom=lastInk(c,w,h);
 const eye=p.eye||(id==="L16"?[117,78]:null)||[p.w*.195,p.h-55], advance=reach[code][n];
 const left=advance-(2+eye[0]*factor)/density,top=13-(lifts[id]||0)-bottom/density;
 const pt=([x,y])=>[round(left+2/density+x/k),round(top+2/density+y/k)];
 const neck=contact[id]||[eye[0]-13,eye[1]+39];
 const hand=palms[code]?.[n]||[neck[0]+18,neck[1]+53];
 const record={
   page:-1,rect:[0,0,w,h],offset:[round(left),round(top)],units:0.15873016,
   ink:id,eye:pt(eye),neck:pt(neck),hand:pt(hand),charm:pt([neck[0]-3,neck[1]+4]),
   mount:pt([neck[0]-59,neck[1]-14])
 };
 return {surface,x:0,y:0,w,h,record};
}
async function paint() {
 const library=[],rows={},cache=new Map(),source={};
 for(const [code,[name,columns,count]] of Object.entries(plates)) {
   const strip=await extract(name,columns);
   if(strip.length!==count)throw Error(name+' expected '+count+' got '+strip.length);
   strip.forEach((p,i)=>source[code+(i+1)]=p);
 }
 function sprite(id,plain) {
   const trimmed=plain&&!!trims[id[0]], key=id+(trimmed?'-bare':'');
   if(!cache.has(key)){
     if(!source[id])throw Error('Unknown painting '+id);
     cache.set(key,library.length);library.push(crop(source[id],id,trimmed));
   }
   return cache.get(key);
 }
 function seq(list,cues=null) {
   const ids=list.split(' ');
   if(cues&&cues.length!==ids.length)throw Error('Missing timing for '+list);
   const row={unarmed:[],equipped:[]};
   if(cues)row.phase=cues;
   for(const id of ids){
     const frame=sprite(id,false);
     row.equipped.push(frame);row.unarmed.push(cues?frame:sprite(id,true));
   }
   return row;
 }
 // Backlit falls and dashes use separate painted silhouettes for the
 // unarmed actor. No handle is painted over the blowing cloak in those cels.
 function costumes(equipped,bare) {
   const armed=equipped.split(' '),unarmed=bare.split(' ');
   if(armed.length!==unarmed.length)throw Error('Outfit timings');
   return {equipped:armed.map(id=>sprite(id,false)),unarmed:unarmed.map(id=>sprite(id,true))};
 }
 const swing=[0,.60,1.62,2.96,3.7,4.65,5.65];
 rows.idle=seq('D1 D2 D3 D4 D3 D2');
 rows.idle.beats=[0,.20,.32,.43,.58,.78];
 rows.walk=seq('D5 D6 D7 D8 D9 D10 D11 D12');
 rows.run=seq('M1 M2 M3 M4 M5 M6 M7 M8');
 rows.jump_start=seq('D1 M9 M10');
 rows.jump_start.variants={running:seq('M2 M3 M10')};
 rows.jump_rise=seq('M11 M12 M13');
 rows.jump_rise.variants={running:seq('M4 M11 M12')};
 rows.jump_apex=costumes('W1 W2','M13 P9');
 rows.jump_fall=costumes('M14 W3 W4 W5 W6 W7 W8 W7 W6','M14 P9 P10 P11 P10 P11 P10 P11 P10');
 rows.jump_land=seq('M15 M10 M16 D1');
 rows.jump_land.variants={plunge:seq('P12 P3 P4 D1')};
 rows.dash=costumes('W9 W10 W11 W12','P13 P14 P15 P16');
 rows.attack_side=seq('D1 S1 S2 S3 S4 S5 D1',swing);
 rows.attack_side.variants={running:seq('M1 P13 S2 S3 S4 P16 M2',swing)};
 rows.attack_rise=seq('D1 S6 S7 S8 S9 S10 D1',swing);
 rows.attack_thrust=seq('D1 S11 S12 S13 S14 S15 D1',swing);
 rows.attack_down=seq('D1 P1 P2 P3 P4 D1',[0,.43,1.6,2.96,4.1,5.62]);
 rows.attack_air=seq('M14 P6 P7 P8 P7 P6 P5 M14',[0,.37,1.05,1.96,2.65,3.14,3.82,4.71]);
 rows.attack_crown=seq('D1 C1 C2 C3 C4 C5 C6 C7 C8 D1',[0,.42,1.12,1.71,2.95,3.18,3.56,4.05,4.94,5.74]);
 rows.attack_high=seq('M14 L1 L2 L3 L4 L5 L6 L7 L8 M14',[0,.42,1.02,1.80,2.95,3.26,3.72,4.35,5.12,5.71]);
 rows.attack_glide=seq('M14 L9 L10 L11 L12 M14',[0,.56,1.78,2.96,3.94,5.46]);
 rows.hurt=seq('D13 D14 D15 D16 D1');
 rows.rest=costumes('W13 W14 W15 W16','D1 O5 O8 O9');
 rows.collapse=seq('D13 O13 L13 O14 L14 O15 L15 L16');
 rows.collapse.beats=[0,.075,.173,.277,.394,.49,.565,.73];
 rows.well_fall=seq('A1 A2 A3 A4 A3 A2');
 rows.well_impact=seq('A5 A6 A7 A8');
 rows.well_breath=seq('A8 A9 A10 A9');
 rows.well_wake=seq('A9 A11 A12 A13 A14 A15 A16 O1 O2 O3 O4 D1');
 rows.well_wake.beats=[0,.08,.16,.27,.38,.48,.57,.65,.745,.81,.87,.96];
 rows.offer=seq('D1 O5 O6 O7 O8 O9 O10 O11 O12 P4 D1');
 rows.offer.beats=[0,.07,.14,.21,.31,.42,.57,.67,.78,.88,.95];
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

async function main(){
 fs.mkdirSync(target,{recursive:true});
 const {library,rows}=await paint();
 const pages=pack(library);
 catalog(library,rows,pages);
 console.log(Object.keys(rows).length,'clips,',new Set(library.map(f=>f.record.ink)).size,'full drawings,',library.length,'packed cels');
}
if(require.main===module)main().catch(e=>{console.error(e);process.exitCode=1;});
module.exports={target,pad,paint};
