shader_type canvas_item;
render_mode unshaded;
varying vec2 paper;
uniform float ash=0.0;
uniform float flame=1.;
float grain(vec2 p) {
	vec3 seed=fract(vec3(p.xyx)*vec3(.1031,.1137,.1371));
	seed+=dot(seed,seed.yzx+19.19);
	return fract((seed.x+seed.y)*seed.z);
}
float noise(vec2 p){
	vec2 k=floor(p);
	vec2 f=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(grain(k),grain(k+vec2(1.,0.)),f.x),mix(grain(k+vec2(0.,1.)),grain(k+1.),f.x),f.y);
}
void vertex(){paper=VERTEX;}
void fragment(){
	vec4 ink=COLOR;
	float eyes=smoothstep(.08,.21,ink.b-ink.r)*smoothstep(.22,.55,ink.g);
	ink.rgb=mix(ink.rgb,mix(vec3(.019,.029,.049),vec3(.38,1.,1.34),flame),eyes);
	float decay=1.32*ash-.22;
	float threshold=.48*noise(paper*vec2(.24,.14))+.21*noise(paper*.69)+.31*(1.-smoothstep(-12.,14.,paper.y));
	float edge=smoothstep(decay,decay+.055,threshold);
	ink.rgb=mix(ink.rgb,vec3(.012,.017,.042),smoothstep(0.,.38,ash));
	ink.rgb+=vec3(.17,.33,.4)*(1.-smoothstep(.0,.074,abs(threshold-decay)));
	COLOR=vec4(ink.rgb,ink.a*edge);
}
