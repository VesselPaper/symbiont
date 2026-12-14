extends RefCounted
## 每个关键帧以躯干为原点，坐标沿用手绘稿的 270 像素身高。手臂末端和道具共用同一锚点。
const STRIKES := {
	"attack_side": [[41,15,-56],[57,-12,-50],[79,-9,-6],[65,12,16],[41,18,12]],
	"attack_rise": [[31,26,20],[54,29,15],[69,-28,-49],[48,-46,-73],[37,-5,-39]],
	"attack_thrust": [[32,11,-19],[28,8,-4],[99,1,-3],[87,4,0],[47,8,9]],
	"attack_down": [[46,1,-64],[65,-34,-86],[64,26,19],[55,30,18],[38,22,9]],
	"attack_air": [[40,-1,-20],[42,43,81],[37,32,68],[32,29,32]]
}
const REACH := 284.0
const ORIGIN := Vector2(275,292)

static func grip(key: String, index: int) -> Vector3:
	if not STRIKES.has(key) or index < 1 or index > STRIKES[key].size():
		return Vector3.ZERO
	var p: Array = STRIKES[key][index-1]
	return Vector3(p[0],p[1],deg_to_rad(p[2]))
