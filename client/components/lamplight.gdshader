shader_type canvas_item;
render_mode unshaded;
uniform float age=0.;
uniform int scene=0;
uniform float motion=1.;
uniform vec2 flame;
uniform float pulse=0.;

float hash(vec2 v){
	v=fract(v*vec2(.1031,.1137));
	v+=dot(v,v.yx+19.19);
	return fract(v.x*v.y*21.);
}
float noise(vec2 p){
	vec2 cell=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(cell),hash(cell+vec2(1.,0.)),f.x),mix(hash(cell+vec2(0.,1.)),hash(cell+vec2(1.)),f.x),f.y);
}

void fragment(){
	vec2 p=UV;
	vec4 base=COLOR;
	float t=age*motion;
	vec2 d=(p-flame)*vec2(1.778,1.);
	float fire=.55+.30*noise(vec2(t*10.,45.))+.25*sin(5.7*t)+.12*sin(t*14.1);
	float sensor=length(d);
	float center=exp(-sensor*72.);
	float halo=exp(-sensor*14.);
	float flicker=fire*(.34+center*1.06);
	float lift=dot(base.rgb,vec3(.24,.62,.14));
	vec3 light=vec3(1.,.51,.14)*(center*.51+halo*.28+lift*halo*.77)*(flicker+.19);
	if(scene==0){
		float shaft=p.x+.42*p.y;
		float ray=noise(vec2(shaft*28.+sin(t*.27)*.68,t*.19));
		float volume=noise(vec2(shaft*13.+t*.081,t*.26));
		float falloff=1.-smoothstep(.01,.188,abs(shaft-.703));
		float mist=noise(vec2(p.x*6.-t*.09,p.y*19.+t*.11))+noise(vec2(p.x*12.-t*.063,p.y*14.));
		float low=(1.-smoothstep(.02,.28,abs(p.y-.684-.052*sin(p.x*11.+.5))))*(1.-smoothstep(.55,.721,p.x))*smoothstep(.21,.49,p.x);
		light+=vec3(.48,.8,.77)*low*max(mist-.79,0.)*.125;
		light+=vec3(.78,1.,.92)*falloff*max(ray+volume-.49,0.)*(.08+lift*.33)*(1.-p.y);
		light+=vec3(.96,.65,.26)*exp(-length(d*vec2(1.,.32))*35.)*smoothstep(.73,.79,p.y)*noise(p*vec2(39.,213.)+t*.9)*fire*.86;
		vec2 eye=(p-vec2(.74,.54))*vec2(1.6,1.);
		light+=vec3(.09,.54,.99)*exp(-length(eye)*67.)*(.38+.19*sin(t*1.5));
		base.rgb*=1.-.084*cos(t*.91)*smoothstep(.3,.8,p.x);
	} else if(scene==1){
		float haze=noise(vec2(.78+d.x*39.+sin(t*2.)*.33,28.*p.y+t*1.21));
		light+=vec3(.92,.58,.31)*(1.-smoothstep(.02,.13,abs(d.x+.031*sin(d.y*39.+t*1.8))))*max(haze-.41,0.)*smoothstep(-.4,-.18,d.y)*(1.-smoothstep(-.08,.01,d.y))*.26;
		light+=vec3(1.,.48,.17)*.34*max(0.,fire+.4)*exp(-sensor*6.)*(.6+lift);
		base.rgb*=1.+(.23*fire-.14)*smoothstep(.4,.78,p.x);
	} else {
		float side=smoothstep(.39,.59,p.x);
		float favored=mix(-pulse,pulse,side);
		base.rgb*=1.+.22*favored;
		light+=mix(vec3(.13,.8,.98),vec3(1.,.46,.08),side)*max(favored,0.)*exp(-length((p-vec2(mix(.29,.74,side),.4))*vec2(1.5,1.))*6.)*.081;
	}
	COLOR=vec4(base.rgb+light,base.a);
}
