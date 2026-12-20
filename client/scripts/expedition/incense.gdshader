shader_type canvas_item;
render_mode unshaded;
uniform float age=0.;
uniform float phase=0.;
uniform float force=0.;
uniform float quiet=1.;
uniform vec4 tint:source_color=vec4(.2,.7,.8,1.);
uniform vec2 hearth=vec2(.65,.47);

float n(vec2 p){
	vec3 c=fract(vec3(p.xyx)*vec3(.1031,.103,.097));
	c+=dot(c,c.yzx+33.33);
	return fract((c.x+c.y)*c.z);
}
float dust(vec2 p){
	vec2 b=floor(p);
	vec2 f=fract(p);
	vec2 s=f*f*(3.-2.*f);
	return mix(mix(n(b),n(b+vec2(1,0)),s.x),mix(n(b+vec2(0,1)),n(b+1.0),s.x),s.y);
}
float field(vec2 p){
	float value=0.;
	float w=.54;
	for(int i=0;i<4;i++){
		value+=dust(p)*w;
		w*=.49;
		p=mat2(vec2(1.29,1.59),vec2(-1.59,1.29))*p+vec2(2.31,2.19);
	}
	return value;
}
void fragment(){
	vec2 k=(UV-hearth)*vec2(1.7778,1.);
	vec2 uv=(UV-.5)*vec2(1.7778,1.);
	float t=age*quiet;
	vec2 w=vec2(t*.14,t*.117);
	float a=field(vec2(uv.x*2.7,uv.y*5.)+w);
	float b=field(k*6.+vec2(1.7*a,.95*a)-w);
	float fog=smoothstep(.17,.81,b);
	float y=uv.y+.18*uv.x+.29*(a-.5);
	float light=exp(-12.*abs(y+.078))*smoothstep(-.85,.17,uv.x);
	float vignette=(1.-smoothstep(.1,.64,length(uv*vec2(.78,1.24))));
	float burn=exp(-length(k)*4.6);
	float backlight=exp(-length((UV-vec2(.35,.575))*vec2(1.778,1.))*7.);
	float thread=1.-smoothstep(.0,.03,abs(.59-b));
	float ripple=length(k)+.066*(a-.5);
	float wave=1.-smoothstep(.0,.029,abs(ripple-max(.0,phase-.46)*2.6));
	vec3 c=vec3(.004,.008,.014)+vec3(.009,.019,.023)*a;
	vec3 dye=mix(vec3(.25,.29,.36),tint.rgb,.67);
	c+=dye*fog*(.21*light+.12*burn+.11*backlight+.09*thread+.06)*vignette;
	c+=tint.rgb*(burn*.2+backlight*.16)*vignette;
	c+=tint.rgb*(.071+.23*burn+.23*wave)*force;
	c+=vec3(.018)*(n(floor(FRAGCOORD.xy*.79))-.5);
	COLOR=vec4(c,1.);
}
