shader_type canvas_item;
render_mode unshaded;
uniform sampler2D traced : filter_linear, repeat_disable;
uniform vec2 extent;
varying vec2 sheet_point;
void vertex(){
	sheet_point=VERTEX;
}
void fragment(){
	vec2 uv = sheet_point / extent;
	float paper = texture(traced,uv).r;
	float dust = fract(sin(dot(floor(sheet_point*3.6),vec2(53.81,7.578)))*2536.9);
	float k = smoothstep(.12,.74,paper+(dust-.5)*.15);
	// Dry warm chalk at the end of the explored trail.
	COLOR.rgb = mix(COLOR.rgb,vec3(.85,.65,.39),.28*(1.-k));
	COLOR.a *= k;
}
