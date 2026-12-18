'use strict';
// Hand-drawn jump and attack frames. The source PNGs live in art/player.
// Each frame is scaled to the standing cel height and anchored by the feet line.
const fs=require('node:fs');
const path=require('node:path');
const {createCanvas}=require('@napi-rs/canvas');
const {loadImage}=require('@napi-rs/canvas');

const baseDir=path.resolve(__dirname,'../../..');
const SOURCE=path.join(baseDir,'art/player');
const GROUND=13; // world units from the body origin to the feet
// Offsets from the standing cel. Helmet, grip and hand are measured from the eye;
// neck and the cloak markers hang off the neck.
const NECK=[-4.226,3.691]; // neck - eye
const EYE_MARKERS={helmet:[-4.226,-7.023],grip:[-14.197,0.470],hand:[2.430,11.605]};
const NECK_MARKERS={charm:[-10.404,12.976],mount:[-5.808,6.003],pin:[3.333,2.559]};
const DRAWN_CLIPS=['idle','walk','run','jump_start','jump_rise','jump_apex','jump_fall','jump_land',
  'attack_side','attack_rise','attack_thrust','attack_down','attack_air'];
const round=n=>Math.round(n*1000)/1000;

function measure(img) {
  const w=img.width,h=img.height;
  const canvas=createCanvas(w,h);
  const ctx=canvas.getContext('2d');
  ctx.drawImage(img,0,0);
  const d=ctx.getImageData(0,0,w,h).data;
  let l=w,t=h,r=-1,b=-1,dark=-1,solid=-1,sx=0,sy=0,n=0;
  for(let y=0;y<h;y++) for(let x=0;x<w;x++) {
    const i=(y*w+x)*4, a=d[i+3];
    if(a>1) { if(x<l)l=x; if(x>r)r=x; if(y<t)t=y; if(y>b)b=y; }
    if(a>=128) solid=y;
    if(a>200 && d[i]<40 && d[i+1]<40 && d[i+2]<50) dark=y;
    if(a>128 && d[i+2]>200 && d[i+1]>150 && d[i+2]>d[i]+70) { sx+=x; sy+=y; n++; }
  }
  const eye=n?[sx/n,sy/n]:null;
  // 脚底一圈（实心内容最低 12 行）的横向中点，作为整组共用的水平锚点
  let fx0=w,fx1=-1;
  for(let y=Math.max(t,b-11);y<=b;y++) for(let x=0;x<w;x++) if(d[(y*w+x)*4+3]>1) { if(x<fx0)fx0=x; if(x>fx1)fx1=x; }
  const foot=(fx0+fx1)/2;
  return {w,h,l,t,r,b,dark,solid,eye,foot};
}

function boundsOf(canvas) {
  const {width:w,height:h}=canvas;
  const d=canvas.getContext('2d').getImageData(0,0,w,h).data;
  let l=w,t=h,r=-1,b=-1;
  for(let y=0;y<h;y++) for(let x=0;x<w;x++) if(d[(y*w+x)*4+3]>1) {
    if(x<l)l=x; if(x>r)r=x; if(y<t)t=y; if(y>b)b=y;
  }
  if(r<l||b<t) throw Error('Empty drawn frame');
  return {l,t,r,b};
}

async function loadSet(folder,prefix,count) {
  const dir=path.join(SOURCE,folder);
  const frames=[];
  for(let i=1;i<=count;i++) {
    const file=path.join(dir,prefix+String(i).padStart(2,'0')+'.png');
    const img=await loadImage(file);
    frames.push({img,...measure(img)});
  }
  return frames;
}

// Builds the drawings for one source set. `used` lists the zero-based frames to pack.
// geometry overrides the scale height and the foot line for sets that have no standing first frame.
function buildSet(frames,used,units,target,library,geometry={}) {
  const stand=frames[0];
  const height=geometry.height ?? (stand.b-stand.t+1);
  const f=target/height;         // surface px per source px
  const pad=3;
  // 整组共用一个脚底线：有站立首帧的组取首帧 alpha 过半的最低行；
  // 奔跑这种没有站立帧的组直接给地面行的源图行号。
  let refSolid;
  if(geometry.ground!==undefined) {
    refSolid=(geometry.ground+1)*f+pad;
  } else {
    const sw=Math.max(1,Math.round(stand.w*f)), sh=Math.max(1,Math.round(stand.h*f));
    const probe=createCanvas(sw+pad*2,sh+pad*2);
    const pctx=probe.getContext('2d');
    pctx.drawImage(stand.img,pad,pad,sw,sh);
    const pd=pctx.getImageData(0,0,probe.width,probe.height).data;
    refSolid=0;
    for(let y=probe.height-1;y>=0;y--) {
      let hit=false;
      for(let x=0;x<probe.width;x++) if(pd[(y*probe.width+x)*4+3]>=128) { hit=true; break; }
      if(hit) { refSolid=y+1; break; }
    }
  }
  const us=units*f;              // world units per source px
  const ids=new Array(frames.length).fill(-1);
  const eyes=new Array(frames.length).fill(null);
  // 默认水平锚点是画布中线；给了 anchorX 就用这组站立帧的脚底中心列
  const anchorX = geometry.anchorX!==undefined ? geometry.anchorX : null;
  for(const i of used) {
    const fr=frames[i];
    const sw=Math.max(1,Math.round(fr.w*f)), sh=Math.max(1,Math.round(fr.h*f));
    // 画布自带透明留白，缩小后边缘仍留出一圈空像素，裁切不会切到内容
    const surface=createCanvas(sw+pad*2,sh+pad*2);
    const ctx=surface.getContext('2d');
    ctx.imageSmoothingEnabled=true;
    ctx.imageSmoothingQuality='high';
    ctx.drawImage(fr.img,pad,pad,sw,sh);
    const b=boundsOf(surface);
    const cx=(anchorX===null ? fr.w/2 : anchorX)*f+pad;
    // 脚底线用边界坐标（某行的下沿）：anchorBoundary 是脚底对齐到 13 的那条边界。
    // feet:'solid' 逐帧取 alpha 过半的最低行，feet:'dark' 逐帧取暗色脚掌的最低行，
    // 其余情况整组共用首帧的边界。这样图片自带的腾空位移被拿掉，姿势差别保留。
    let anchorBoundary=refSolid;
    if(geometry.feet==='solid') {
      const data=ctx.getImageData(0,0,surface.width,surface.height).data;
      for(let y=surface.height-1;y>=0;y--) {
        let hit=false;
        for(let x=0;x<surface.width;x++) if(data[(y*surface.width+x)*4+3]>=128) { hit=true; break; }
        if(hit) { anchorBoundary=y+1; break; }
      }
    } else if(geometry.feet==='dark' && fr.dark>=0) {
      anchorBoundary=(fr.dark+1)*f+pad;
    }
    // 贴图偏移对应到带 1px 边矩形的左上角
    const offset=[round((b.l-1-cx)*units),round(GROUND+(b.t-anchorBoundary-1)*units)];
    const x=Math.max(0,b.l-1), y=Math.max(0,b.t-1);
    const w=b.r-b.l+1+2, h=b.b-b.t+1+2;
    const record={page:-1,rect:[0,0,w,h],offset,units:round(units)};
    if(fr.eye) eyes[i]=[(fr.eye[0]-(anchorX===null ? fr.w/2 : anchorX))*us,GROUND+(fr.eye[1]*f+pad-anchorBoundary+0.5)*units];
    ids[i]=library.length;
    library.push({surface,x,y,w,h,record});
  }
  // Fill missing eye detections from the surrounding frames.
  for(let i=0;i<eyes.length;i++) {
    if(eyes[i]) continue;
    let a=i-1,b=i+1;
    while(a>=0&&!eyes[a]) a--;
    while(b<eyes.length&&!eyes[b]) b++;
    if(a>=0&&b<eyes.length) eyes[i]=[(eyes[a][0]+eyes[b][0])/2,(eyes[a][1]+eyes[b][1])/2];
    else if(a>=0) eyes[i]=eyes[a];
    else if(b<eyes.length) eyes[i]=eyes[b];
    else throw Error('No eye marker for frame '+i);
  }
  for(const i of used) {
    const rec=library[ids[i]].record;
    const eye=eyes[i];
    const neck=[eye[0]+NECK[0],eye[1]+NECK[1]];
    rec.eye=[round(eye[0]),round(eye[1])];
    rec.neck=[round(neck[0]),round(neck[1])];
    for(const [name,off] of Object.entries(EYE_MARKERS)) {
      rec[name]=[round(eye[0]+off[0]),round(eye[1]+off[1])];
    }
    for(const [name,off] of Object.entries(NECK_MARKERS)) {
      rec[name]=[round(neck[0]+off[0]),round(neck[1]+off[1])];
    }
  }
  return ids;
}

function phaseCues(n,contact,peak,last) {
  const out=[];
  for(let i=0;i<n;i++) {
    const v=i<=contact ? peak*i/contact : peak+(last-peak)*(i-contact)/(n-1-contact);
    out.push(Math.round(v*100)/100);
  }
  for(let i=1;i<n;i++) if(out[i]<=out[i-1]) out[i]=round(out[i-1]+0.01);
  return out;
}

function row(seq,cues=null,variants=null) {
  const out={equipped:seq,unarmed:seq};
  if(cues) out.phase=cues;
  if(variants) {
    out.variants={};
    for(const [name,extra] of Object.entries(variants)) out.variants[name]={equipped:extra,unarmed:extra};
  }
  return out;
}

function drawnRows(library,rows) {
  // 待机改用五帧手绘斗篷图，原来的图集关键帧只留受击等动作还在用，这里借它当比例基准
  const ref=library[rows.hurt.equipped[0]];
  const units=ref.record.units;
  const target=ref.h-2;
  const usedJ=[],usedA=[];
  for(let i=1;i<=19;i++) usedJ.push(i-1);            // jump_01..jump_19
  for(let i=2;i<=26;i++) usedA.push(i-1);            // attack_02..attack_26
  for(let i=28;i<=40;i++) usedA.push(i-1);           // attack_28..attack_40
  for(let i=41;i<=62;i++) usedA.push(i-1);           // attack_41..attack_62
  return loadSet('idle','idle_',5).then(idle=>loadSet('jump','jump_',19).then(jump=>loadSet('attack','attack_',62).then(attack=>loadSet('run','run_',16).then(run=>{
    const I=buildSet(idle,idle.map((_,i)=>i),units,target,library,{feet:'solid'});
    const idleId=I[0];
    // 跳跃原图把整段腾空画在了画布高度里：逐帧把暗色脚掌的下沿对回同一个脚底线，
    // 水平方向用首帧脚底正中那一列当整组的锚点，跳多高交给节点速度。
    const J=buildSet(jump,usedJ,units,target,library,{feet:'dark',anchorX:jump[0].foot});
    const A=buildSet(attack,usedA,units,target,library);
    // 奔跑帧和攻击帧是同一套渲染比例，用攻击的站立高度作缩放基准；落地线取整组最低的一帧
    const attackHeight=attack[0].b-attack[0].t+1;
    const runGround=Math.max(...run.map(frame=>frame.dark));
    const R=buildSet(run,run.map((_,i)=>i),units,target,library,{height:attackHeight,ground:runGround});
    const side=[idleId,...A.slice(1,26),idleId];
    const rise=[idleId,...A.slice(27,40),idleId];
    const down=[idleId,...A.slice(40,62),idleId];
    const air=[J[11],...A.slice(40,62),J[11]];
    // 跳跃五段：起跳 1-5；上升 6-9 往返；最高点 10-11；下落 12-13 交替；落地 14-19。
    const riseLoop=[J[5],J[6],J[7],J[8],J[7],J[6]];
    const apex=[J[9],J[10]];
    const fall=[J[11],J[12]];
    const land=J.slice(13,19);
    return {
      idle: row(I),
      walk: row(R),
      run: row(R),
      jump_start: row(J.slice(0,5),null,{running:J.slice(0,5)}),
      jump_rise: row(riseLoop,null,{running:riseLoop}),
      jump_apex: row(apex),
      jump_fall: row(fall),
      jump_land: row(land,null,{plunge:land}),
      attack_side: row(side,phaseCues(side.length,12,2.96,5.93),{running:side}),
      attack_rise: row(rise,phaseCues(rise.length,5,2.96,5.93)),
      attack_thrust: row(side,phaseCues(side.length,12,2.96,5.93)),
      attack_down: row(down,phaseCues(down.length,6,2.96,5.93)),
      attack_air: row(air,phaseCues(air.length,6,1.96,4.87)),
    };
  }))));
}

async function applyDrawn(library,rows) {
  const drawn=await drawnRows(library,rows);
  for(const [key,value] of Object.entries(drawn)) rows[key]=value;
  return drawn;
}

module.exports={DRAWN_CLIPS,applyDrawn};
