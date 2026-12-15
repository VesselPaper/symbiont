shader_type canvas_item;
render_mode unshaded;

// 背景画留作墙内的光色，近处岩层跟随镜头缓慢掠过。
uniform sampler2D rock : source_color, repeat_enable, filter_linear;
uniform vec4 tint : source_color = vec4(0.2,0.36,0.34,1.0);
uniform vec2 travel;
uniform float seed;
uniform float vault = 0.18;

varying vec4 wash;

void vertex() {
	wash = COLOR;
}

float broken(float x) {
	float k = floor(x);
	return mix(fract(sin(k * 73.081 + seed) * 142.163),
			fract(sin((k+1.) * 73.081 + seed) * 142.163),fract(x));
}

void fragment() {
	vec2 q = SCREEN_UV;
	vec2 p = q + travel;
	vec2 dl = TEXTURE_PIXEL_SIZE * 1.45;
	vec3 paint = texture(TEXTURE,UV).rgb * 0.40;
	paint += (texture(TEXTURE,UV+dl).rgb + texture(TEXTURE,UV-dl).rgb
		+ texture(TEXTURE,UV+vec2(dl.x,-dl.y)).rgb + texture(TEXTURE,UV+vec2(-dl.x,dl.y)).rgb)*0.15;
	paint *= wash.rgb;
	float luma = dot(paint,vec3(0.27,0.6,0.13));
	vec3 shade = vec3(0.028,0.043,0.073);
	vec3 wall = texture(rock,p*vec2(1.25,0.77)+seed*0.036).rgb;
	vec3 hue = mix(tint.rgb,vec3(0.65,0.75,0.89),0.24);
	vec3 ground = mix(paint,vec3(luma)*hue,0.29);
	ground = ground*(0.78 - smoothstep(0.25,0.95,luma)*0.24) + shade*0.41 + hue*0.047;
	float flank = abs(q.x-0.5)*2.;
	float low = smoothstep(0.55,1.0,q.y);
	float ceiling = vault + 0.20*flank*flank + 0.054*sin(10.0*p.x+seed)
		+ 0.058*(broken(13.0*p.x)-0.5) + 0.039*(broken(35.0*p.x)-0.5)
		+ 0.058*pow(broken(73.0*p.x),5.) + (wall.g-0.15)*0.4;
	float ledge = q.y-ceiling;
	vec3 stone = shade*0.68 + wall * (hue+0.13)*0.72;
	float arch = smoothstep(-0.18,0.32,ledge);
	ground = mix(stone*1.18,ground,0.34+arch*0.66);
	ground = mix(ground,stone*1.27+ground*0.18,1.0-smoothstep(-0.045,0.02,ledge));
	ground = mix(ground,stone*0.81,1.0-smoothstep(-0.098,-0.091,ledge));
	ground *= 1.0-0.38*pow(flank,3.0)-0.34*low;
	ground = mix(ground,shade,0.21*(1.-smoothstep(0.0,0.5,q.y)));
	COLOR = vec4(ground,1.0);
}