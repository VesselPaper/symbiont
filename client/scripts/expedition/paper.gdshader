shader_type canvas_item;
render_mode unshaded;

// 纸纹固定在画布上，随远景移动，静止时保持稳定。
float grain(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z) - 0.5;
}

varying vec4 modulate_color;
void vertex() {
	modulate_color = COLOR;
}

void fragment() {
	vec2 paper = UV / TEXTURE_PIXEL_SIZE;
	float tooth = grain(floor(paper));
	float fiber = grain(floor(paper * vec2(0.24, 0.7)));
	vec2 edge = vec2(tooth, fiber) * TEXTURE_PIXEL_SIZE * 0.8;
	vec4 base = texture(TEXTURE, UV + edge);
	COLOR = vec4(base.rgb + vec3(0.036 * tooth + 0.017 * fiber), base.a) * modulate_color;
}
