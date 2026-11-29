## 代码生成的绘图零件，供各场景脚本共用。
##
## 原来每个脚本都自带一份同样的圆纹理、椭圆点集、软圆点，十四个文件重复。
## 统一收到这里之后，改一处等于改全部，也避免各份写法慢慢走样。

## 白色到透明的径向渐变纹理，用来做光晕、雾、影。
## size 是边长，调用方按自己的显示尺寸挑：小粒子 64，中型光 96 到 128，场景雾 256。
static func radial_texture(size: int = 128) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = size
	tex.height = size
	return tex


## 反过来的径向渐变，中心透明、边缘白。序章的暗角用这种。
static func radial_texture_inverted(size: int = 256) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 0))
	gradient.set_color(1, Color(1, 1, 1, 1))
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = size
	tex.height = size
	return tex


## 4x4 软圆点，代码生成，省掉为粒子单独存图。粒子节点和投影都用它。
static func dot_texture() -> ImageTexture:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	for y in range(4):
		for x in range(4):
			var d := Vector2(x - 1.5, y - 1.5).length() / 2.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


## 以原点为中心的椭圆点集，tells 是分段数。
static func ellipse_points(rx: float, ry: float, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps):
		var a := TAU * float(i) / float(steps)
		pts.append(Vector2(cos(a) * rx, sin(a) * ry))
	return pts


## 带圆心的椭圆点集。
static func ellipse_at(center: Vector2, radii: Vector2, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps):
		var a := TAU * float(i) / float(steps)
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	return pts


## 正圆点集，等价于两轴相等的椭圆。
static func ring_points(radius: float, steps: int) -> PackedVector2Array:
	return ellipse_points(radius, radius, steps)
