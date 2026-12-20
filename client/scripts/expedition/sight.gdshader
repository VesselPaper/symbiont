shader_type canvas_item;
render_mode unshaded;
uniform float hurt : hint_range(0.0, 1.0) = 0.0;
uniform float shade : hint_range(0.0, 1.0) = 0.25;

void fragment() {
	vec2 d = (UV - vec2(0.5)) * vec2(1.12, 1.0);
	float vignette = smoothstep(0.23, 0.78, length(d));
	float injury = hurt * (0.1 + vignette * 0.9);
	COLOR = vec4(mix(vec3(0.009, 0.019, 0.042), vec3(0.61, 0.11, 0.09), injury),
		max(vignette * shade, injury * 0.67));
}
