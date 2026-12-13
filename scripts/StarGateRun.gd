extends RefCounted

const Moves = preload("res://scripts/Moves.gd")
const ART := "res://assets/generated/star_gate/"
const CHAPTER_STORY := [
	"星星回来了，第一扇门却没有声音。",
	"工厂灯带的尽头，传来沙漠的回声。",
	"遗迹里的四段声纹，指向海上的泵城。",
	"跟着水轮的节拍，去找高空的索桥。",
	"风把断断续续的钟声送过桥来。",
	"两口钟找回了节拍，该决定哪一招觉醒了。",
	"温室顶棚的冰花，把回声传向铸场。",
	"最后一段声纹，指向没有声音的天文台。",
	"指挥家把所有声音都藏进了胸口。",
]
const HEROES := [
	{"name": "赛罗", "trait": "交叉充能", "detail": "双刃终结命中时额外回复 10 能量。", "lesser": "V", "ultimate": "M", "image": ART + "portrait0.png"},
	{"name": "甲团", "trait": "带壳出发", "detail": "每章开场有一片背甲，可挡住一次伤害。", "lesser": "S", "ultimate": "O", "image": ART + "portrait1.png"},
	{"name": "燕梭", "trait": "再踏一步", "detail": "起跳后再次按跳跃可二段跳。", "lesser": "D", "ultimate": "B", "image": ART + "portrait2.png"},
	{"name": "芽铃", "trait": "第二颗开花", "detail": "每章第二颗星入槽时回复 15 生命。", "lesser": "F", "ultimate": "O", "image": ART + "portrait3.png"},
	{"name": "咚鼓", "trait": "第三拍", "detail": "每第三次有效普攻向外震出一圈 12 伤害。", "lesser": "V", "ultimate": "B", "image": ART + "portrait4.png"},
]
const LESSER := ["V", "D", "S", "F"]
const ULTIMATE := ["M", "O", "B"]
const SKILLS := {
	"V": {"name": "引力星爆", "color": Color("d1a1ff"), "cooldown": Moves.SKILL_COOLDOWN, "detail": "吸附两侧敌人，再以星爆击退。"},
	"D": {"name": "彗光穿行", "color": Color("61e5ff"), "cooldown": 7.0, "detail": "穿越前方 300，沿路每敌 42 伤害。"},
	"S": {"name": "蜜晶护罩", "color": Color("ffd277"), "cooldown": 9.0, "detail": "4 秒内挡伤一次，成功后向外反震。"},
	"M": {"name": "天穹星陨", "color": Color("ffdd70"), "detail": "锁定屏内敌人，三轮陨星共 136 伤害。", "cooldown": 0.0},
	"O": {"name": "双星巡航", "color": Color("b7f779"), "detail": "两枚卫星各有 3 发，施放后仍能自由行动。", "cooldown": 0.0},
	"F": {"name": "霜牙地刺", "color": Color("8edcff"), "cooldown": 9.0, "detail": "前方地面连续长出冰刺，冻结敌人。"},
	"B": {"name": "虹光贯流", "color": Color("ff83cc"), "detail": "角色留在原地，平直光束连续贯穿前方。", "cooldown": 0.0},
	"J": {"name": "普攻通用", "color": Color("ffab86"), "detail": ""},
}
const UPGRADES := {
	"V": ["V1", "V2", "V3"],
	"D": ["D1", "D2", "D3"],
	"S": ["S1", "S2", "S3"],
	"M": ["M1", "M2", "M3"],
	"O": ["O1", "O2", "O3"],
	"F": ["F1", "F2", "F3"],
	"B": ["B1", "B2", "B3"],
	"J": ["J1", "J2", "J3", "J4", "J5", "J6"],
}
const CARDS := {
	"V1": ["远吸", "吸附范围 360 → 460"],
	"V2": ["追星", "爆开后向两侧追击，各敌至多再受 16 伤害"],
	"V3": ["星壳", "星爆命中后获得一层 3 秒护盾"],
	"D1": ["长彗", "穿行距离 300 → 450"],
	"D2": ["着陆爆", "终点半径 120 内造成 20 伤害"],
	"D3": ["冰辙", "路径留冰 2 秒，踩到的敌人减速 50%"],
	"S1": ["双层", "盾层 1 → 2，每次格挡各反震一次"],
	"S2": ["棘面", "反震另对来袭者造成 24 伤害"],
	"S3": ["蜜心", "末层破裂或超时，回复 10 生命"],
	"M1": ["落地环", "终星落点半径 140 内，各敌至多再受 18 伤害"],
	"M2": ["星烬", "终星留下 2 秒余火，每 0.5 秒造成 6 伤害"],
	"M3": ["回辉", "陨星命中后返还 20 能量，每次必杀一次"],
	"O1": ["三星", "卫星 2 → 3，增加 3 发"],
	"O2": ["跳光", "每发可折向 180 内另一只敌人，造成 10 伤害"],
	"O3": ["霜尾", "每星末发冻结 0.6 秒，重型敌人减半"],
	"F1": ["冰川", "冰刺 3 → 5，前方范围延伸到 500"],
	"F2": ["背霜", "背后同步长出一排冰刺"],
	"F3": ["碎冰", "冻结目标解冻时额外受到 18 伤害"],
	"B1": ["宽瀑", "贯流光带厚度 100 → 200"],
	"B2": ["背光", "同时向身后发出一束 300 距离的短光"],
	"B3": ["焦点", "正面首个目标留下棱镜，末段引爆造成 25 伤害"],
	"J1": ["拳风", "直拳与疾光突进发出 180 范围的 10 伤害拳风"],
	"J2": ["背后交叉", "双刃终结向身后 140 补一记 18 伤害交叉斩"],
	"J3": ["落地震", "空中斩击后落地，半径 140 内造成 16 伤害"],
	"J4": ["水晶心", "拾取普通蓝水晶时另回复 3 生命"],
	"J5": ["连击甲", "每段连击首达 6 连，获得一层 3 秒护盾"],
	"J6": ["挑星", "上挑斩命中后追加一颗 14 伤害小星"],
	"VX": ["二重塌缩", "星爆前先收紧一次，造成 24 伤害后再爆开"],
	"DX": ["燕返", "抵达后自动沿原路返回，再造成 32 伤害"],
	"SX": ["行走蜂巢", "施放时放出 3 只小蜂，各造成 18 伤害"],
	"FX": ["冰山复起", "首排消退后原地重长，每敌额外受到 24 伤害"],
	"MX": ["四重前奏", "终星前增加两轮斜落陨星"],
	"BX": ["伴星束", "肩上棱镜平行补射，五段各造成 10 伤害"],
	"OX": ["合星", "卫星弹尽后合成大菱星，命中造成 60 伤害"],
	"JX": ["星影搭档", "普攻命中后延迟复现一次，造成该段 40% 伤害"],
}

var hero := 0
var lesser := "V"
var ultimate := "M"
var cards: Array[String] = []
var first_claimed := false
var awakened := false
var rng := RandomNumberGenerator.new()
var skill_icons: Dictionary = {}

func icon(id: String) -> Texture2D:
	if not skill_icons.has(id):
		skill_icons[id] = load(ART + id + ".png")
	return skill_icons[id]

func select_hero(index: int) -> void:
	hero = index
	lesser = HEROES[hero].lesser
	ultimate = HEROES[hero].ultimate

func reset_progress() -> void:
	cards.clear()
	first_claimed = false
	awakened = false
	rng.randomize()

func has(id: String) -> bool:
	return id in cards

func first_offers() -> Array[String]:
	var offers: Array[String] = []
	offers.assign(UPGRADES[lesser])
	return offers

func gate_offers() -> Array[String]:
	var offers: Array[String] = []
	var remaining: Array[String] = []
	for category in [lesser, ultimate, "J"]:
		var available: Array[String] = []
		available.assign(UPGRADES[category].filter(func(id): return not has(id)))
		if available.is_empty():
			continue
		offers.append(available.pop_at(rng.randi_range(0, available.size() - 1)))
		remaining.append_array(available)
	while offers.size() < 3 and not remaining.is_empty():
		offers.append(remaining.pop_at(rng.randi_range(0, remaining.size() - 1)))
	return offers

func awakening_offers() -> Array[String]:
	return [lesser + "X", ultimate + "X", "JX"]

func vortex_radius() -> float:
	return 460.0 if has("V1") else Moves.VORTEX_RANGE

func dash_distance() -> float:
	return 450.0 if has("D1") else 300.0

func shield_layers() -> int:
	return 2 if has("S1") else 1

func satellite_count() -> int:
	return 3 if has("O1") else 2
