shader_type canvas_item;
render_mode unshaded;

// The eye, old footfalls, masonry, water and fire share the map's coordinate system.
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D rock_range : repeat_enable, filter_linear;
uniform vec2 world_origin;
uniform vec2 world_span;
uniform vec2 eye;
uniform vec2 memory;
uniform vec2 attention;
uniform vec4 steps[4];
uniform vec4 sources[3];
uniform float strength = 1.0;
uniform float pulse = 0.0;
uniform float drift = 0.0;
uniform float near_lens = 0.0;
uniform float echo_gain = 1.0;
uniform float awakening = 0.0;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float ink(vec2 st) {
	vec2 g = floor(st);
	vec2 f = fract(st);
	f = f*f*(3. - 2.*f);
	return mix(mix(hash(g), hash(g+vec2(1,0)), f.x),
		mix(hash(g+vec2(0,1)), hash(g+1.), f.x), f.y);
}

float luma(vec2 p) {
	return dot(textureLod(scene, p, 0.).rgb, vec3(.25, .65, .10));
}

float glow(vec2 diff, vec2 scale) {
	vec2 p = diff / scale;
	return exp2(-dot(p,p));
}

void fragment() {
	vec2 w = world_origin + UV * world_span;
	vec2 ray = w - eye;
	float r = length(ray);
	float angle = atan(ray.y, ray.x+.0001)/TAU + .5;
	float rock = texture(rock_range, vec2(angle, .5)).r;
	vec2 wind = vec2(.045*drift, -.067*drift);
	vec2 pores = w * vec2(.017, .031);
	float haze = ink(pores + wind)*.60 + ink(pores.yx*2.8 - wind)*.27 + ink(pores*9.)*.13 - .5;
	float grain = hash(floor(w * 1.8)) - .5;
	vec3 base = textureLod(scene, SCREEN_UV, 0.).rgb;
	float light = dot(base, vec3(.25, .65, .10));
	// Let the lip of a shelf catch a small amount of grazing light.
	float open = 1. - smoothstep(3., 27., r - rock + haze*8.);
	float reach = 1.0 + .054*pulse + .19*awakening;
	float core = glow(ray, vec2(37,32)*reach);
	float ahead = glow(w - attention + vec2(0,4), vec2(68,45))* .69;
	float behind = glow(w - memory, vec2(67,53)) * .40;
	float sight = .73*core + ahead + behind;
	float wet = 0.;
	float glint = 0.;
	// Sound spreads from each contact along the ledges. No indicator rings.
	for (int i=0; i<4; i++) {
		vec4 foot = steps[i];
		if (foot.w > 0.) {
			vec2 d = w - foot.xy;
			float age = foot.z;
			float amp = foot.w * (1. - smoothstep(.01,.84,age));
			wet += amp * glow(d + vec2(0.,6.),vec2(28.+age*90.,22.+28.*age));
			float travel = length(d * vec2(.83,1.08));
			glint += amp * (1.-smoothstep(0.,35.,abs(travel - age*288.))) * echo_gain;
		}
	}
	float ambient = 0.;
	float water = 0.;
	for (int i=0; i<3; i++) {
		vec4 src = sources[i];
		if (src.w > 0.) {
			vec2 d = w-src.xy;
			float nearness = 1. - smoothstep(54.,176.,distance(eye,src.xy));
			float flicker = .96+.04*sin(drift*5.+d.y*.082);
			float spill = src.w*nearness*glow(d, i==0 ? vec2(31,72) : vec2(46,50))*flicker;
			ambient += spill;
			if (i == 0) {
				water = spill;
			}
		}
	}
	float room = (sight + ambient + min(.63,wet*.32)) * open;
	room *= 1.+haze*.74+grain*.033+clamp(light-.15,-.16,.45)*1.14;
	float clear = max(smoothstep(.035,1.03,room), smoothstep(.32,.93,core));
	float edge = 0.;
	float rim = smoothstep(.035,.40,room)*(1. - clear);
	if (glint + rim + water > .003) {
		float v = luma(SCREEN_UV - vec2(0.,2.4)*SCREEN_PIXEL_SIZE);
		float u = luma(SCREEN_UV + vec2(1.6,-.4)*SCREEN_PIXEL_SIZE);
		edge = clamp((abs(v-light)*4.1 + abs(u-light)*1.6),0.,1.);
	}
	// At the edge of perception only the cold relief of the stone stays visible.
	vec3 night = vec3(.003,.006,.012) + grain*.005;
	vec3 relief = vec3(.105,.240,.266) * (light*.78 + edge*.22);
	night += vec3(.014,.033,.046)*clamp(room*.95,0.,1.)*(.91+haze);
	night += relief * min(1.,.92*rim+max(.0,wet)*.44);
	night += vec3(.25,.48,.52) * edge * clamp(glint,0.,1.) * (.54 + .46*open);
	night += vec3(.054,.120,.14)*water*(.18+edge);
	vec3 washed = mix(vec3(.69,.88,.96) * light, base, .33+.67*clear);
	COLOR = vec4(mix(night,washed,clear),strength);
}
