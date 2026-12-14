shader_type canvas_item;
render_mode unshaded;

// 待机和行走原画带有背剑。仅在空手时隐藏剑柄，保留肩线和头盔的轮廓。
void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	float edge = p.y < 264.0 ? 227.5 : min(243.0, 243.0 - (p.y - 274.0) * 0.44);
	if (p.y > 219.0 && p.y < 314.0 && p.x < edge) {
		discard;
	}
}
