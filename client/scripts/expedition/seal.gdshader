shader_type canvas_item;
render_mode unshaded,blend_add;
uniform float flare=0.;
void fragment(){
	vec4 sample_color=texture(TEXTURE,UV);
	vec3 ink=max(sample_color.rgb-vec3(.018),vec3(.0));
	COLOR=vec4(ink*(1.04+.58*flare),COLOR.a*sample_color.a);
}
