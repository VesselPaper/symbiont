shader_type canvas_item;
render_mode unshaded;
uniform sampler2D rock : source_color, repeat_enable, filter_linear;
uniform vec4 tint : source_color;
uniform vec2 travel;
uniform vec2 span;
uniform float seed;
uniform float vault;

float broken(float x){
	float k = floor(x);
	return mix(fract(sin(k * 73.081 + seed) * 142.163),
			fract(sin((k+1.) * 73.081 + seed) * 142.163),fract(x));
}

void fragment() {
	vec2 screen = UV - .5;
	vec2 w = travel * .68 + screen * span + vec2(131.,49.) * seed;
	vec2 p = w / vec2(241.,198.);
	vec3 stone = texture(rock,p).rgb;
	vec3 slate = texture(TEXTURE,w/vec2(394.,315.)).rgb;
	float grain = dot(slate,vec3(.23,.65,.12));
	float vein = dot(stone,vec3(.27,.6,.13));
	float band = w.x + w.y*.26 + 23.*broken(w.y/117.) + grain*14.;
	float ridge = broken(band/84.)*.56 + broken(band/24.)*.16;
	float opening = smoothstep(.13,.94, .53 + .19*cos(w.x*.028 + seed) + .21*sin(w.y*.026 + w.x*.014)+ridge*.35);
	vec3 sky = mix(vec3(.062,.081,.115), tint.rgb, .55);
	vec3 base = vec3(.028,.038,.062)+sky*(.20+grain*.95+vein*.60+ridge*.28) * (.53+opening*.67);
	// 近一层的倒悬岩脊截断光线，裂缝固定在世界空间，不随镜头伸缩。
	vec2 q = (travel*.85+screen*span)/vec2(196.,187.);
	float facet = broken(q.x*2.48+.3*q.y)*.35 + broken(q.x*7.3+.2*q.y)*.13;
	float lip = UV.y-vault-facet*.58 + .115 - abs(screen.x)*.13 + .076*sin(q.x*3.1+seed);
	base = mix(base*.37,base,.12+.88*smoothstep(-.095,.18,lip));
	float fracture = broken((w.x + 0.28*w.y + 3.0*grain)/37.0) - 0.55*grain;
	base *= .70 + .44*smoothstep(.14,.59,fracture) + .14*vein;
	base *= .64+.36*smoothstep(-.01,.004,lip+vein*.16);
	base *= 1.0-.65*dot(screen,screen)-.29*smoothstep(.64,1.,UV.y);
	COLOR = vec4(base,1.);
}
