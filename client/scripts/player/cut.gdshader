shader_type canvas_item;
render_mode blend_add, unshaded;

uniform float phase = 0.0;
uniform int kind = 0;
void fragment() {
	vec2 p = fract(UV * 2.0);
	float sweep = p.y;
	if (kind == 1) sweep = .5 * (p.x+1.-p.y);
	if (kind == 2) sweep = p.x;
	if (kind == 3) sweep = .5 * (p.x+p.y);
	float head = smoothstep(-1., -.02, phase);
	float tail = smoothstep(.28, 1.03, phase);
	float edge = smoothstep(.0, .055, min(min(p.x,1.-p.x),min(p.y,1.-p.y)));
	float cut = 1. - smoothstep(head,head+.29,sweep);
	cut *= smoothstep(tail-.32,tail,sweep);
	COLOR.a *= cut * edge * smoothstep(.03,.64,COLOR.a);
}
