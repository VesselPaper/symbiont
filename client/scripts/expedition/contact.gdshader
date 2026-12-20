shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 center = vec2(.5);
uniform float progress = 0.0;
uniform float power = 0.0;
uniform vec4 ink : source_color = vec4(.85, .95, 1.,1.);
void fragment() {
	vec2 d=SCREEN_UV-center;
	float radius=length(d*vec2(1.7778,1.));
	float decay=pow(1.-progress,2.)*power;
	float ring=1.-smoothstep(0.,.065,abs(radius-(.025+.42*progress)));
	vec2 offset=d*(.054*ring+.018)*decay;
	vec3 scene=texture(screen_tex,SCREEN_UV-offset).rgb;
	vec3 blurred=texture(screen_tex,SCREEN_UV-2.1*offset).rgb;
	float rim=smoothstep(.23,.93,radius);
	scene=mix(scene,blurred,.27*decay);
	scene*=1.-rim*decay*.44;
	scene+=ink.rgb*(.062*ring+.085*rim+.16*(1.-smoothstep(0.,.21,radius)))*decay;
	COLOR=vec4(scene,1.);
}
