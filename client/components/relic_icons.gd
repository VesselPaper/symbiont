extends RefCounted
## 遗物图集的分格遵循画稿留白，收紧空边后在背包和角标中共用。
const ATLAS = preload("res://assets/art/hollows/votive.png")
const FIRE = preload("res://assets/art/hollows/cinders.png")
const FINDS:={"ore":Rect2(16,629,282,300),"wick":Rect2(330,627,283,301),"clapper":Rect2(961,627,278,302)}
const KEYS:=["life","spent","coins","tonic","regulator","graft","limb","ore","valve","part","tag","letter","vision","lamp","sword","guard"]
const EDGES:=[
	Rect2(80,36,184,273),Rect2(379,36,184,273),Rect2(650,60,242,242),Rect2(963,30,245,279),
	Rect2(38,331,273,269),Rect2(338,334,269,280),Rect2(650,337,257,275),Rect2(953,341,272,268),
	Rect2(38,639,265,270),Rect2(340,627,257,291),Rect2(623,660,294,229),Rect2(932,630,306,266),
	Rect2(39,926,261,310),Rect2(391,925,179,305),Rect2(644,924,270,307),Rect2(958,921,269,318)]
static var icons:Dictionary={}

static func get_icon(id:String)->Texture2D:
	if not icons.has(id):
		var region:=AtlasTexture.new()
		if FINDS.has(id):
			region.atlas=FIRE
			region.region=FINDS[id]
		else:
			var index:=KEYS.find(id)
			if index<0:return null
			region.atlas=ATLAS
			region.region=EDGES[index]
		region.filter_clip=true
		icons[id]=region
	return icons[id]
