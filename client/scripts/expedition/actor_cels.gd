extends RefCounted
## 每行用相同的像素比例和足底线，单独校正每格的胸口横坐标。
const TOWN = preload("res://assets/art/hollows/villagers_cels.png")
const WILD = preload("res://assets/art/hollows/wildlife_cels.png")
const IRON = preload("res://assets/art/hollows/bell_guard_cels.png")
const HORN = preload("res://assets/art/hollows/horn_shell_cels.png")
# 图集、每行分界、底部、体轴、标尺、行内分界
const DATA := {
	"keeper":[TOWN,[0,319],[300],[211,524,826,1144,1467],277,[0,331,641,963,1281,1619]],
	"engineer":[TOWN,[319,635],[618],[162,478,805,1126,1444],276,[0,334,655,963,1281,1619]],
	"priest":[TOWN,[635,971],[949],[172,490,804,1119,1441],302,[0,331,641,963,1281,1619]],
	"sprout":[WILD,[0,243],[220],[128,366,624,858,1125],172,[0,249,502,749,1001,1254]],
	"moth":[WILD,[243,490],[465],[119,369,620,864,1114],211,[0,248,499,750,1002,1254]],
	"skeleton":[WILD,[490,744],[724],[149,392,639,868,1149],194,[0,261,500,749,991,1254]],
	"crab":[WILD,[744,979],[951],[128,384,615,863,1129],182,[0,248,498,728,1005,1254]],
	"spitter":[WILD,[979,1254],[1216],[131,376,620,871,1144],196,[0,258,503,744,987,1254]],
	"ram":[HORN,[0,365,793],[299,725],[206,608,1000,1385,1799,191,598,993,1392,1787],284,[0,411,794,1200,1581,1983]],
	"warden":[IRON,[0,380,793],[349,744],[217,617,1013,1384,1754,214,611,992,1394,1786],309,[0,399,801,1187,1578,1983]]
}
static var cache: Dictionary = {}

static func set_pose(sprite: Sprite2D, kind: String, frame: int, height: float, flip: bool) -> void:
	var d: Array = DATA[kind]
	var col := frame % 5
	var row := floori(frame / 5.0)
	var key := kind+str(frame)
	var x: int = d[5][col]
	var y: int = d[1][row]
	# 守卫举拳帧和撞角的后足需要单独分界。
	var right: int = d[5][col+1]
	if kind=="warden" and row==1:
		var cuts := [0,398,801,1177,1580,1983]
		x = cuts[col]
		right = cuts[col+1]
	var foot: float = d[2][row]
	if kind=="ram" and row==0:
		foot = [299,286,317,308,312][col]
	if kind=="moth":
		foot = [470,470,481,482,494][col]
	if not cache.has(key):
		var cel := AtlasTexture.new()
		cel.atlas = d[0]
		cel.region = Rect2(x,y,right-x,d[1][row+1]-y)
		cel.filter_clip = true
		cache[key] = cel
	sprite.texture = cache[key]
	sprite.centered = true
	sprite.flip_h = flip
	sprite.scale = Vector2.ONE * height / float(d[4])
	sprite.offset = Vector2(((right+x)*0.5-d[3][frame])*(-1 if flip else 1),
		(y+d[1][row+1])*0.5-foot)

static func motion(kind: String, state: String, t: float, u: float, speed: Vector2) -> int:
	if state=="high_ready": state="counterwind" if kind in ["warden","ram"] else "aim"
	if state=="high_cut": state="counter" if kind in ["warden","ram"] else "strike" if kind=="skeleton" else "rush"
	var walk := int(t*8.5)
	var ready := mini(2,int(u*3.0))
	match kind:
		"sprout":
			if state=="aim": return 2
			if speed.y < -38: return 3
			if speed.y < 0 or speed.y>2: return 4
			return [0,0,1,2,1,0][walk%6]
		"moth":
			return 4 if state=="dive" else [0,1,2,3,4,3,2,1][int(t*21)%8]
		"skeleton":
			if state in ["aim","follow"]: return 2 if u<0.5 else 3
			if state=="strike": return 4
			if state=="recover": return 4 if u<0.36 else 2 if u<0.58 else 0
			return [0,1,2,1][walk%4]
		"crab":
			if state=="aim": return 2
			if state=="rush": return 3
			if state=="recover": return 4
			return walk%2
		"spitter":
			if state=="aim": return 1+ready
			if state=="cast": return 4
			return int(t*2.7)%2
		"ram":
			if state in ["aim","leap_ready","counterwind"]: return 6 if u<0.34 else 7
			if state=="vault": return 1 if u<.65 else 4
			if state=="counter": return 8 if u<.51 else 3
			if state=="rush": return int(t*17)%5
			if state in ["wake","roar"]: return 8
			if state=="stun": return 8 if u<0.08 else 9 if u<0.83 else 6
			if state=="track" and absf(speed.x)>3.0: return [5,1,4,3][walk%4]
			return 5
		"warden":
			if state in ["wind","lift","brand","salvo","counterwind"]: return 5+ready
			if state in ["drop","roar"]: return 7
			if state in ["slam","rush","counter"]: return 8
			if state=="recover": return 9 if u<0.76 else 8
			if state=="aim": return 5
			if state=="track" and absf(speed.x)>3: return [0,1,2,1,0,3,4,3][walk%8]
	return 0
