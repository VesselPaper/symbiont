'use strict';
// Every entry is one whole-body cel. No joints or clothing are interpolated in game.
// Torso: x, compression, tilt, head pitch. Legs: two x offsets and heights above
// the ground. Sleeves: two angles. Cloth: trailing edge, opening, ripple, twist.
const TAU=Math.PI*2;
const sin=a=>Math.sin(a), cos=a=>Math.cos(a);
function pose(torso,feet,sleeves,cloth,sheath=1) {
  const [shift,drop,lean,nod]=torso;
  const [left,upL,right,upR]=feet;
  const [arm,far]=sleeves;
  const [wind,open,wave=0,twist=0]=cloth;
  return {shift,drop,lean,nod,left,upL,right,upR,arm,far,wind,open,wave,twist,sheath,breath:0};
}
const stand=pose([0,0,0,0],[-30,0,38,0],[24,-24],[0,0]);
const cycle=(n,fn)=>Array.from({length:n},(_,i)=>fn(i*TAU/n,i));
const idle=cycle(16,(a,k)=>{
  // Slow inhale. Pause at the top, exhale past neutral and ease back to rest.
  const breath=[0,-2,-4.5,-6.8,-8.5,-9,-8.3,-6.3,-3,.5,3,5.4,6.5,6,4.5,2.3][k];
  return {...stand,shift:.8*sin(a),drop:breath,lean:sin(a)*.52,nod:breath*.117,
    wind:.024*sin(a)+.009*sin(2*a),wave:.56*sin(a)+.19*sin(2*a),
    twist:.09*sin(a),breath:.21*breath};
});

// Footfalls are half a cycle apart. The hand is mostly covered and counter-swings
// only a few degrees. The near hem lifts a beat after the weight transfer.
function gait(running) {
  const sole=running?[
    [63,0],[39,0],[11,0],[-22,0],[-50,0],[-65,0],
    [-65,13],[-55,31],[-35,43],[9,40],[42,26],[62,10]
  ]:[
    [49,0],[36,0],[18,0],[-5,0],[-25,0],[-42,0],
    [-48,0],[-41,9],[-28,22],[-3,24],[22,17],[43,6]
  ];
  return cycle(12,(a,k)=>{
    const [lx,ly]=sole[k], [rx,ry]=sole[(k+6)%12];
    const bounce=cos(a*2-1.04);
    const counter=cos(a-.27);
    return pose(
      running?[3+2*sin(a),12+10*bounce,10.5+1.3*cos(a*2-.3),6.3+2*cos(2*a-1.6)]:
        [1+2*sin(a),5+5*bounce,4+.8*cos(a*2-.1),2+1.1*cos(2*a-1.65)],
      [lx+3,ly,rx+3,ry],
      running?[17+13*counter,-13-11*counter]:[14+7*counter,-10-7*counter],
      running?[.69+.056*sin(a*2-.83),.24+.092*sin(a-.42),.82*sin(a*2+.4),.45*cos(a)]:
        [.244+.052*sin(a*2-.71),.089+.05*sin(a-.2),.52*sin(2*a+.67),.29*cos(a)]);
  });
}
const walk=gait(false);
const run=gait(true);
const jump_start=[
  stand,
  pose([-4,20,4,6],[-34,0,41,0],[7,-13],[.07,.06,-.26]),
  pose([-4,32,8,10],[-44,0,49,0],[19,-24],[.19,.15,-.34]),
  pose([0,5,2,0],[-35,3,39,4],[32,-29],[.23,.22,-.51]),
  pose([2,-7,-3,-5],[-31,8,39,12],[43,-39],[.25,.31,-.66])
];
const jump_rise=[
  pose([2,-8,-4,-6],[-32,9,39,16],[48,-42],[.28,.38,-.65]),
  pose([3,-7,-4,-7],[-32,11,46,25],[55,-48],[.38,.51,-.66]),
  pose([4,-3,-1,-5],[-35,15,52,38],[58,-53],[.53,.68,-.34]),
  pose([4,1,1,-3],[-39,20,58,48],[58,-59],[.67,.82,-.08]),
  pose([5,6,3,-1],[-45,25,62,59],[56,-63],[.73,.9,.17])
];
const jump_apex=[
  pose([6,8,4,1],[-47,28,65,62],[55,-67],[.80,.93,.29]),
  pose([6,9,6,2],[-48,30,66,63],[54,-69],[.84,.98,.4]),
  pose([7,9,7,4],[-47,30,66,58],[52,-70],[.93,1,.43]),
  pose([6,8,9,6],[-43,26,62,51],[53,-54],[1.01,.99,.52]),
  pose([5,6,11,8],[-40,19,58,44],[58,-47],[1.14,.97,.43])
];
const jump_fall=cycle(8,a=>pose(
  [4+2*sin(a),3+3*cos(a),12+1.6*sin(a),10+1.5*sin(a-.7)],
  [-38+3*sin(a),11+4*cos(a),57+4*cos(a),35+6*cos(a)],
  [65+5*sin(a),-35-7*cos(a)],
  [1.17+.074*sin(a),1+.06*cos(a),.75*sin(a+.33),.29*cos(a)]));
const jump_land=[
  pose([4,17,13,13],[-40,0,55,7],[57,-36],[1.14,.88,.6]),
  pose([4,41,17,18],[-54,0,60,0],[41,-41],[.92,.72,.86]),
  pose([4,52,19,19],[-58,0,65,0],[23,-29],[.57,.54,.57]),
  pose([2,39,14,14],[-52,0,58,0],[13,-18],[.28,.34,-.15]),
  pose([1,20,6,6],[-41,0,48,0],[9,-13],[.12,.13,-.51]),
  pose([0,7,2,2],[-34,0,40,0],[11,-15],[.03,.05,-.32]),
  stand
];
const dash=[
  pose([-12,15,6,2],[-38,0,44,0],[8,-23],[.24,.15]),
  pose([8,22,19,9],[-56,0,63,0],[-11,-44],[.72,.3,.12]),
  pose([22,26,31,15],[-82,0,73,9],[-34,-61],[1.14,.53,.45]),
  pose([25,29,33,17],[-90,5,66,22],[-41,-65],[1.23,.48,.25]),
  pose([25,27,31,16],[-82,3,69,19],[-36,-62],[1.27,.47,-.26]),
  pose([19,22,22,11],[-73,0,66,11],[-12,-47],[1.1,.4,-.4]),
  pose([8,13,12,7],[-64,0,56,0],[9,-30],[.86,.28,.35])
];
const hurt=[
  stand,
  pose([-9,5,-7,-13],[-32,0,39,6],[28,-19],[.11,.24]),
  pose([-20,10,-21,-26],[-35,0,62,31],[53,-31],[.11,.81,.52,-.91]),
  pose([-23,19,-21,-29],[-41,0,67,32],[62,-36],[.19,.93,.48,-1]),
  pose([-16,26,-14,-18],[-47,0,64,22],[54,-31],[.27,.8,.25,-.62]),
  pose([-8,30,-5,-5],[-48,0,58,6],[32,-22],[.34,.58,-.1,-.17]),
  pose([-1,23,4,6],[-43,0,53,0],[18,-16],[.24,.28,-.35]),
  pose([1,12,4,5],[-37,0,46,0],[13,-16],[.1,.12,-.51]),
  pose([0,4,1,2],[-32,0,40,0],[12,-16],[.03,.04,-.23]),
  stand
];
const rest=[pose([0,54,13,17],[-52,0,58,0],[8,-13],[.17,.12,-.25])];
const collapse=[stand,...jump_land.slice(0,3),rest[0]].map((item,i)=>({
  ...item,bare:true,sheath:0,arm:[13,16,12,7,2][i]
}));
const motions={idle,walk,run,jump_start,jump_rise,jump_apex,jump_fall,jump_land,dash,hurt,rest,collapse};
module.exports={pose,stand,motions};
