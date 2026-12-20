shader_type canvas_item;
render_mode unshaded;

// The world is still live behind the veil. A footstep briefly catches the lit edge
// of the next shelf, never the full silhouettes of enemies in the distance.
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 player_uv=vec2(.5);
uniform float strength=1.0;
uniform float pulse=0.0;
uniform float near_lens=0.0;
uniform float drift=0.0;
uniform float heading=1.0;
uniform float knock=0.0;
uniform float awakening=0.0;

float hash(vec2 p){
	vec3 p3=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float ink(vec2 st){
	vec2 g=floor(st);
	vec2 f=fract(st);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(g),hash(g+vec2(1,0)),f.x),
		mix(hash(g+vec2(0,1)),hash(g+1.),f.x),f.y);
}
float value_at(vec2 pos){return dot(textureLod(scene,pos,0.).rgb,vec3(.25,.65,.10));}
void fragment(){
	vec2 coord=(UV-player_uv)*vec2(1.77778,1.);
	vec2 p=coord;
	p.x-=heading*.040*(1.-near_lens);
	p.y+=.024;
	float grain=hash(floor(FRAGCOORD.xy*.63))-.5;
	vec2 wind=vec2(.05*drift,-.079*drift);
	vec2 field=p*vec2(7.5,12.5)+wind;
	float blot=ink(field)*.56+ink(field.yx*2.9-wind*2.)*.25+ink(field*10.)*.14+ink(field*34.)*.05-.5;
	float lid=abs(p.y+.076*p.x*p.x+.015*blot)+p.x*p.x*.36;
	float radius=length(p*vec2(.88,1.19))+.18*blot+.006*grain;
	float open=.158+.019*pulse+.114*near_lens+.058*awakening;
	float edge=radius-open*.4;
	float hollow=smoothstep(open*.42,open*1.52,edge);
	float dark=max(hollow,smoothstep(open*.54,open*1.33,lid+.065*blot));
	float outside=smoothstep(.12,.47,radius);
	float veil=mix(.968,1.,outside);
	float echo=(1.-knock);
	float distance_to_wave=abs(length(coord*vec2(.94,1.08))-.083-.45*echo);
	float wave=(1.-smoothstep(.002,.062,distance_to_wave))*knock;
	float outline=0.;
	if(wave>.01){
		vec2 texel=SCREEN_PIXEL_SIZE;
		outline=clamp((value_at(SCREEN_UV)-value_at(SCREEN_UV-vec2(.0,4.)*texel))*5.,0.,1.);
	}
	float edge_light=(1.-smoothstep(.01,.30,abs(hollow-.63)))*(.44+blot)*(.56+.44*pulse);
	vec3 dye=vec3(.004,.007,.014)+vec3(.008,.018,.027)*(1.-outside)*(.74+blot)+.006*grain;
	dye+=vec3(.018,.035,.044)*edge_light;
	dye+=wave*outline*vec3(.23,.43,.43);
	float cover=clamp((dark*veil+.06*(1.-near_lens)-.14*wave),0.,1.);
	COLOR=vec4(dye,cover*strength);
}
