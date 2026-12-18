'use strict';
// The near and far leaves share the same pin and tattered hem on every drawing.
// A drawn seam is a cubic between shoulder and hem. The two leaves have their
// own arcs and retain their cut even when they overlap or fly behind the actor.
const {Path2D,shape,poly,texture,gradient,stroke,polar,turn,add,sub,lerp,clamp,mix,rad,seed}=require('./ink.cjs');

function bezier(a,b,c,d,t) {
  return lerp(lerp(lerp(a,b,t),lerp(b,c,t),t),lerp(lerp(b,c,t),lerp(c,d,t),t),t);
}
function mantle(p) {
  const flow=clamp(p.wind,-.09,1.38);
  const spread=clamp(p.open,-.1,1.15);
  const swell=p.wave;
  const tie=p.lean*.43+p.twist*5;
  const collar=(x,y)=>turn([x,y],tie);
  const pin=collar(56,43);

  function seam(a,deg,len,curve,lag=0) {
    const axis=polar(deg,len);
    const n=turn(axis,-90);
    const b=add(a,add(polar(deg-.59*lag,len*.35),n.map(x=>x*curve*.72)));
    const c=add(a,add(polar(deg-.31*lag,len*.70),n.map(x=>x*(curve+lag*.0018))));
    const d=add(a,axis);
    return v=>bezier(a,b,c,d,v);
  }
  const reach=(angle,l,y)=>{
    const down=Math.cos(rad(angle));
    return down<.12?l:Math.min(l,(310-p.neck[1]-y)/down);
  };
  const rearA=collar(-86,26), farA=collar(93,28);
  const wr=-23-42*flow-5.8*swell+5*p.twist;
  const wf=-18-31*flow-10*spread+3.3*swell+6*p.twist;
  const l=seam(rearA,wr,reach(wr,269,rearA[1]),-.03+.096*flow,.9+27*flow+9*swell);
  const r=seam(pin,wf,reach(wf,243,pin[1]),.04-.016*flow,-9+5*flow+5*swell);
  const rightDeg=16+69*spread-60*flow-5*p.twist;
  const innerDeg=6+53*spread-67*flow+3*swell;
  const arc=clamp(.53*spread+.34*flow,0,.78);
  const fi=seam(pin,innerDeg,reach(innerDeg,221-119*arc,pin[1]),.032,-18*spread);
  const fo=seam(farA,rightDeg,reach(rightDeg,245-132*arc,farA[1]),.052+.07*spread,-6-23*spread);

  // The near opening trails the shoulders. Wave is delayed at the tips.
  function cloth(a,b,u,v,bias) {
    const l=a(v),r=b(v);
    const bend=4.4*Math.sin(u*7.3-1.6*v)+bias*Math.sin(u*3.4+.3*swell);
    const billow=Math.sin(Math.PI*u)*v*(8*flow+4*spread);
    return add(lerp(l,r,u),[v*bend,billow+v*(3*Math.sin(u*9+v)+5*swell*Math.sin(6*u+4*v))]);
  }
  const near=(u,v)=>cloth(l,r,u,v,-7.8);
  const far=(u,v)=>cloth(fi,fo,u,v,3);
  return {tie,collar,pin,near,far,flow,spread};
}
function path(P,cut) {
  const q=new Path2D();
  q.moveTo(...P(0,0));
  for(let i=1;i<=18;i++) q.lineTo(...P(0,cut[0][1]*i/18));
  for(const pt of cut.slice(1)) q.lineTo(...P(...pt));
  for(let i=17;i>=0;i--) q.lineTo(...P(1,cut[cut.length-1][1]*i/18));
  q.closePath();
  return q;
}
const FRONT=[[0,.958],[.136,.881],[.21,.816],[.175,.992],[.306,.951],[.341,.973],[.48,1.026],
  [.527,.969],[.602,.857],[.619,.892],[.666,.797],[.729,.964],[.757,.999],
  [.886,.734],[.928,.808],[.949,.74],[1,.561]];
const BACK=[[0,.878],[.183,.95],[.226,.858],[.27,.89],[.38,.988],[.453,.933],
  [.504,.968],[.631,.837],[.73,.915],[.777,.842],[.885,.957],[1,.863]];
const EDGE=[[0,.92],[.219,.977],[.245,.825],[.324,.939],[.466,.898],[.622,1.008],
  [.72,.899],[.738,.81],[.81,.873],[1,.886]];

function lining(ctx,m) {
  const {near,far}=m;
  const at=(u,v)=>lerp(near(.052,v),far(.91,v),u);
  const q=path(at,BACK);
  const shadow=gradient(ctx,...at(.55,.04),...at(.5,.94),'#2a2327','#312a2e','#4a3c3b');
  shape(ctx,shadow,q);
  ctx.save();
  ctx.clip(q);
  poly(ctx,'#594845',at(0,.18),at(.19,1),at(-.19,1));
  poly(ctx,'#443537',at(.86,0),at(.70,.95),at(1.15,1));
  poly(ctx,'#796157',at(.92,.53),at(.89,1),at(1.2,.96));
  ctx.restore();
  texture(ctx,q,.67);
}

// Paint broad triangular gouache masses, then break up the painted edges with
// narrow lost-and-found highlights. The pigment sits inside the original cut.
function wash(ctx,P,shade,pts) {
  const v=pts.map(q=>P(...q));
  poly(ctx,shade,...v);
}
function wing(ctx,m) {
  const P=m.far;
  const cut=path(P,EDGE);
  shape(ctx,gradient(ctx,...P(.3,.25),...P(.3,1),'#785f56','#9f8272','#68504a'),cut);
  ctx.save();
  ctx.clip(cut);
  wash(ctx,P,'#52403d',[[.06,.0],[-.22,1.02],[.38,1],[.16,.55],[.54,.87]]);
  wash(ctx,P,'#b28f79',[[.18,.06],[.65,.51],[1.04,.77],[.88,.42]]);
  wash(ctx,P,'#c9a38888',[[.08,.06],[.73,.53],[1.04,.63],[.85,.57]]);
  wash(ctx,P,'#644e4c',[[.48,.36],[.63,.6],[1,.83],[1,.69],[.79,.61]]);
  wash(ctx,P,'#594447',[[.18,.06],[1.08,.26],[1,.04]]);
  wash(ctx,P,'#dcb5937d',[[.98,.24],[.97,.31],[1.03,.84]]);
  ctx.restore();
  texture(ctx,cut,.96);
}
function drape(ctx,m) {
  const {near:P,flow}=m;
  const cut=path(P,FRONT);
  shape(ctx,gradient(ctx,...P(.5,.1),...P(.5,1),'#644e4b','#927569','#957769'),cut);
  ctx.save();
  ctx.clip(cut);
  const fold=(c,...pts)=>wash(ctx,P,c,pts);
  fold('#62504e',[-.08,-.02],[.33,.02],[.216,.54],[.052,.833],[-.04,1.03]);
  fold('#9b7d6c',[-.08,.12],[.28,.11],[.16,.37],[.09,.533],[.07,.693],[-.06,.9]);
  fold('#514043',[-.055,.71],[.035,.686],[.11,.61],[.195,.539],[.031,.85],[-.075,.99]);
  fold('#a58470',[-.06,.868],[.206,.645],[.16,.746],[.06,.85],[-.087,.97]);
  fold('#725956',[.1,.985],[.281,.19],[.301,.14],[.343,.39],[.67,.106],[.535,.47]);
  fold('#846762',[.17,.915],[.296,.614],[.535,.33],[.822,.099],[.622,.467],[.413,.81]);
  fold('#aa8977',[.063,.863],[.228,.516],[.34,.426],[.452,.30],[.742,.14],[.96,.039],
        [.828,.16],[.577,.342],[.448,.466],[.251,.678]);
  fold('#caa4896c',[.073,.785],[.183,.61],[.283,.52],[.46,.317],[.734,.163],[.28,.559],[.22,.661]);
  fold('#634d4b68',[.146,1.06],[.408,.537],[.68,.284],[.391,.68],[.32,.98]);
  fold('#9d7f6f',[.25,.952],[.532,.565],[.93,.08],[.744,.474],[.552,.961]);
  fold('#ae8f7c',[.329,.826],[.636,.397],[.958,.031],[.804,.297],[.622,.55],[.6,.521]);
  fold('#cba68750',[.473,.739],[.856,.162],[.905,.143],[.68,.414]);
  fold('#82675d',[.543,1.07],[.896,.218],[.787,.586],[.645,.96]);
  fold('#604b47',[.555,1.12],[.762,.563],[.855,.375],[.715,.956]);
  fold('#a68673',[.717,1.06],[.828,.416],[.969,.102],[1.03,.591],[.884,.98]);
  fold('#ac8b76',[.718,1.06],[.805,.729],[.931,.215],[.864,.601],[.81,.813]);
  fold('#edcfa266',[.727,.985],[.796,.762],[.803,.785]);
  fold('#735959',[.961,.061],[.957,.408],[1.04,.653]);
  fold('#4c3a3bba',[-.1,-.1],[.27,.222],[.52,.174],[.987,.043],[.98,-.1]);
  fold('#5b4642',[.114,.66],[.199,.505],[.222,.481],[.19,.569]);
  fold('#a68577',[.005,.049],[.215,.12],[.143,.223],[-.03,.413]);
  fold('#bfa792',[.002,.09],[.064,.207],[.003,.362]);
  // Wind turns the left edge over, revealing a cool side of the same cloth.
  if(flow>.1) {
    ctx.save();
    ctx.globalAlpha=clamp(flow*.76);
    fold('#4f4244',[-.07,.17],[.076,.354],[.118,.544],[.113,.689],[.028,.614],[-.054,.737]);
    fold('#bc9883',[-.088,-.08],[.028,.178],[.06,.411],[.092,.519],[.058,.481],[-.052,.67]);
    ctx.restore();
  }
  const rnd=seed(5532);
  for(let i=0;i<235;i++) {
    const x=rnd(),y=.07+rnd()*.93, dx=.003+.016*rnd();
    const length=.012+rnd()**4*.093;
    const across=x+.05*(1-x)*rnd();
    fold(rnd()<.62?'#f0cda51b':'#4c394124',[x,y],[across,y-length],[x+dx,y-.012]);
  }
  ctx.restore();
  texture(ctx,cut);
  const rnd2=seed(3081);
  for(let i=0;i<FRONT.length-1;i++) {
    const a=P(...FRONT[i]),b=P(...FRONT[i+1]);
    stroke(ctx,i%3===1?'#5b48488a':'#bd957877',1.25,[lerp(a,b,.03),lerp(a,b,.68)]);
    for(let j=0;j<4;j++) {
      const t=rnd2();
      poly(ctx,j%2?'#614744ac':'#ab8670b0',lerp(a,b,t),lerp(a,b,t+.063),
        add(lerp(a,b,t+.04),polar(-26-48*flow,1.3+2*rnd2())));
    }
  }
}
module.exports={mantle,lining,wing,drape};
